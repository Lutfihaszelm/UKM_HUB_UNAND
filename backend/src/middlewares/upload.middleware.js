const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const multer = require('multer');
const env = require('../config/env');
const { Errors } = require('../utils/errors');

function ensureDir(dirPath) {
  fs.mkdirSync(dirPath, { recursive: true });
}

function safeFileName(originalName) {
  const ext = path.extname(originalName || '').toLowerCase();
  const base = path
    .basename(originalName || 'file', ext)
    .replace(/[^a-zA-Z0-9._-]/g, '-')
    .slice(0, 60);
  const rand = crypto.randomBytes(6).toString('hex');
  return `${Date.now()}-${rand}-${base || 'berkas'}${ext}`;
}

/**
 * Menentukan MIME standar berdasarkan MIME header dan ekstensi berkas.
 * Penting karena klien mobile (Dio MultipartFile.fromFile) terkadang mengirim
 * application/octet-stream bila contentType tidak diisi eksplisit.
 */
function normalizeOprecMime(file) {
  const ext = path.extname(file.originalname || '').toLowerCase();
  const rawMime = String(file.mimetype || '').toLowerCase();

  if (rawMime === 'application/pdf' || ext === '.pdf') {
    if (ext && ext !== '.pdf') return null;
    return 'application/pdf';
  }
  if (
    rawMime === 'image/jpeg' ||
    rawMime === 'image/jpg' ||
    ext === '.jpg' ||
    ext === '.jpeg'
  ) {
    if (ext && ext !== '.jpg' && ext !== '.jpeg') return null;
    return 'image/jpeg';
  }
  if (rawMime === 'image/png' || ext === '.png') {
    if (ext && ext !== '.png') return null;
    return 'image/png';
  }
  return null;
}

/**
 * Memeriksa kecocokan MIME berkas pendaftaran dengan kolom accept slot oprec.
 */
function matchesSlotAccept(mime, accept) {
  if (!mime) return false;
  if (accept === 'image') {
    return mime === 'image/jpeg' || mime === 'image/png';
  }
  if (accept === 'pdf') {
    return mime === 'application/pdf';
  }
  if (accept === 'any') {
    return (
      mime === 'application/pdf' ||
      mime === 'image/jpeg' ||
      mime === 'image/png'
    );
  }
  return false;
}

const IMAGE_EXTS = ['.jpg', '.jpeg', '.png', '.webp'];
const ATTACHMENT_IMAGE_EXTS = [...IMAGE_EXTS, '.gif'];
const ATTACHMENT_VIDEO_EXTS = ['.mp4', '.mov', '.mkv', '.webm'];
const ATTACHMENT_DOC_EXTS = [
  '.pdf', '.doc', '.docx', '.xls', '.xlsx', '.ppt', '.pptx', '.txt', '.csv', '.zip',
];

/**
 * Berkas disimpan di folder publik dengan ekstensi aslinya, dan ekstensi itulah
 * yang menentukan Content-Type saat disajikan. Jadi ekstensi WAJIB gambar;
 * MIME dari klien hanya dicek tidak bertentangan (octet-stream masih diterima).
 */
function isImageFile(file) {
  const ext = path.extname(file.originalname || '').toLowerCase();
  const mime = String(file.mimetype || '').toLowerCase();
  return (
    IMAGE_EXTS.includes(ext) &&
    (mime.startsWith('image/') || mime === 'application/octet-stream')
  );
}

/**
 * Lampiran postingan hanya boleh gambar, video, atau dokumen umum (whitelist),
 * agar berkas seperti .html/.svg/.js tidak tersaji dari folder publik.
 */
function isAllowedAttachment(file) {
  const ext = path.extname(file.originalname || '').toLowerCase();
  return [
    ...ATTACHMENT_IMAGE_EXTS,
    ...ATTACHMENT_VIDEO_EXTS,
    ...ATTACHMENT_DOC_EXTS,
  ].includes(ext);
}

function detectAttachmentType(file) {
  const ext = path.extname(file.originalname || '').toLowerCase();
  if (ATTACHMENT_IMAGE_EXTS.includes(ext)) return 'image';
  if (ATTACHMENT_VIDEO_EXTS.includes(ext)) return 'video';
  return 'document';
}

/**
 * Menghapus daftar berkas dari disk dengan aman (dipakai saat rollback / validasi gagal).
 */
function cleanupUploadedFiles(files = []) {
  for (const f of files) {
    if (f && f.path && fs.existsSync(f.path)) {
      try {
        fs.unlinkSync(f.path);
      } catch (_err) {
        // Abaikan kegagalan hapus sementara
      }
    }
  }
}

/**
 * Middleware unggah berkas pendaftaran Oprec (Privat, maks 2 MB per berkas).
 */
const oprecStorage = multer.diskStorage({
  destination: (_req, _file, cb) => {
    const dest = path.join(env.uploadsPrivateDir, 'registrations');
    ensureDir(dest);
    cb(null, dest);
  },
  filename: (_req, file, cb) => {
    cb(null, safeFileName(file.originalname));
  },
});

const oprecMulter = multer({
  storage: oprecStorage,
  limits: { fileSize: 2 * 1024 * 1024, files: 12 },
}).any();

function uploadOprecFiles(req, res, next) {
  req.uploadLimitMb = 2;
  oprecMulter(req, res, next);
}

/**
 * Middleware unggah logo & banner UKM oleh Admin (Publik, maks 5 MB per berkas).
 */
const adminUkmStorage = multer.diskStorage({
  destination: (_req, _file, cb) => {
    const dest = path.join(env.uploadsPublicDir, 'ukm');
    ensureDir(dest);
    cb(null, dest);
  },
  filename: (_req, file, cb) => {
    cb(null, safeFileName(file.originalname));
  },
});

const adminUkmMulter = multer({
  storage: adminUkmStorage,
  limits: { fileSize: 5 * 1024 * 1024, files: 4 },
}).fields([
  { name: 'logo', maxCount: 1 },
  { name: 'banner', maxCount: 1 },
]);

function uploadAdminUkmFiles(req, res, next) {
  req.uploadLimitMb = 5;
  adminUkmMulter(req, res, (err) => {
    if (err) return next(err);
    const allFiles = [
      ...((req.files && req.files.logo) || []),
      ...((req.files && req.files.banner) || []),
    ];
    for (const f of allFiles) {
      if (!isImageFile(f)) {
        cleanupUploadedFiles(allFiles);
        return next(Errors.unsupportedFileType());
      }
    }
    return next();
  });
}

/**
 * Middleware unggah postingan Admin: banner (5 MB), poster oprec (5 MB), attachments (10 MB).
 */
const adminPostStorage = multer.diskStorage({
  destination: (_req, file, cb) => {
    const sub = file.fieldname === 'attachments' ? 'attachments' : 'posts';
    const dest = path.join(env.uploadsPublicDir, sub);
    ensureDir(dest);
    cb(null, dest);
  },
  filename: (_req, file, cb) => {
    cb(null, safeFileName(file.originalname));
  },
});

const adminPostMulter = multer({
  storage: adminPostStorage,
  limits: { fileSize: 10 * 1024 * 1024, files: 15 },
}).fields([
  { name: 'banner', maxCount: 1 },
  { name: 'poster', maxCount: 1 },
  { name: 'attachments', maxCount: 10 },
]);

function uploadAdminPostFiles(req, res, next) {
  req.uploadLimitMb = 10;
  adminPostMulter(req, res, (err) => {
    if (err) return next(err);
    const banners = (req.files && req.files.banner) || [];
    const posters = (req.files && req.files.poster) || [];
    const attachments = (req.files && req.files.attachments) || [];
    const allFiles = [...banners, ...posters, ...attachments];

    for (const img of [...banners, ...posters]) {
      if (!isImageFile(img)) {
        cleanupUploadedFiles(allFiles);
        return next(Errors.unsupportedFileType());
      }
      if (img.size > 5 * 1024 * 1024) {
        cleanupUploadedFiles(allFiles);
        return next(Errors.fileTooLarge(5));
      }
    }

    for (const att of attachments) {
      if (!isAllowedAttachment(att)) {
        cleanupUploadedFiles(allFiles);
        return next(Errors.unsupportedFileType());
      }
    }

    return next();
  });
}

/**
 * Middleware unggah foto profil pengguna (Publik, satu gambar, maks 2 MB).
 * Field multipart: `avatar`.
 */
const AVATAR_MAX_MB = 2;

const avatarStorage = multer.diskStorage({
  destination: (_req, _file, cb) => {
    const dest = path.join(env.uploadsPublicDir, 'avatars');
    ensureDir(dest);
    cb(null, dest);
  },
  filename: (_req, file, cb) => {
    cb(null, safeFileName(file.originalname));
  },
});

const avatarMulter = multer({
  storage: avatarStorage,
  limits: { fileSize: AVATAR_MAX_MB * 1024 * 1024, files: 1 },
}).single('avatar');

function uploadAvatar(req, res, next) {
  req.uploadLimitMb = AVATAR_MAX_MB;
  avatarMulter(req, res, (err) => {
    if (err) return next(err);
    if (req.file && !isImageFile(req.file)) {
      cleanupUploadedFiles([req.file]);
      return next(
        Errors.unsupportedFileType('Foto profil harus JPG, PNG, atau WebP.')
      );
    }
    return next();
  });
}

module.exports = {
  uploadAvatar,
  uploadOprecFiles,
  uploadAdminUkmFiles,
  uploadAdminPostFiles,
  normalizeOprecMime,
  matchesSlotAccept,
  detectAttachmentType,
  cleanupUploadedFiles,
};
