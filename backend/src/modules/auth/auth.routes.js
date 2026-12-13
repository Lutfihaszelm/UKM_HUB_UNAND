const fs = require('fs');
const path = require('path');
const express = require('express');
const bcrypt = require('bcrypt');
const jwt = require('jsonwebtoken');
const db = require('../../config/db');
const env = require('../../config/env');
const { Errors } = require('../../utils/errors');
const {
  asyncHandler,
  sendData,
  buildPublicUrl,
} = require('../../utils/response');
const { requireAuth } = require('../../middlewares/auth.middleware');
const {
  uploadAvatar,
  cleanupUploadedFiles,
} = require('../../middlewares/upload.middleware');

const router = express.Router();

const EMAIL_REGEX = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
const NIM_REGEX = /^[0-9]{10}$/;
const PHONE_REGEX = /^\+?[0-9]{9,15}$/;

const AVATAR_PUBLIC_PREFIX = '/uploads/public/avatars/';

/**
 * Menyusun Objek User lengkap beserta daftar managed_ukm sesuai kontrak API.
 * `req` dipakai untuk menyusun URL lengkap `avatar_url`.
 */
async function buildUserObject(req, userRow) {
  let managedRes;
  if (userRow.is_superadmin) {
    managedRes = await db.query(
      'SELECT id, name FROM ukm ORDER BY name ASC'
    );
  } else {
    managedRes = await db.query(
      `SELECT u.id, u.name
       FROM ukm_admins ua
       JOIN ukm u ON u.id = ua.ukm_id
       WHERE ua.user_id = $1
       ORDER BY u.name ASC`,
      [userRow.id]
    );
  }

  return {
    id: userRow.id,
    nama: userRow.nama,
    nim: String(userRow.nim).trim(),
    email: userRow.email,
    no_hp: userRow.no_hp,
    avatar_url: buildPublicUrl(req, userRow.avatar_url),
    is_superadmin: Boolean(userRow.is_superadmin),
    managed_ukm: managedRes.rows,
  };
}

function signAuthToken(userId) {
  return jwt.sign({ sub: userId }, env.jwtSecret, {
    expiresIn: env.jwtExpiresInSeconds,
  });
}

/**
 * 1. POST /api/v1/auth/register
 * Buat akun mahasiswa baru (langsung aktif beserta token JWT).
 */
router.post(
  '/auth/register',
  asyncHandler(async (req, res) => {
    const body = req.body || {};
    const nama = typeof body.nama === 'string' ? body.nama.trim() : '';
    const nim = typeof body.nim === 'string' ? body.nim.trim() : '';
    const email =
      typeof body.email === 'string' ? body.email.trim().toLowerCase() : '';
    const rawNoHp =
      typeof body.no_hp === 'string'
        ? body.no_hp.trim().replace(/[\s-]/g, '')
        : '';
    const password = typeof body.password === 'string' ? body.password : '';

    const fields = {};
    if (!nama) {
      fields.nama = 'Nama wajib diisi';
    } else if (nama.length < 3 || nama.length > 100) {
      fields.nama = 'Nama harus 3 sampai 100 karakter';
    }

    if (!nim) {
      fields.nim = 'NIM wajib diisi';
    } else if (!NIM_REGEX.test(nim)) {
      fields.nim = 'NIM harus 10 digit angka';
    }

    if (!email) {
      fields.email = 'Email wajib diisi';
    } else if (email.length > 150 || !EMAIL_REGEX.test(email)) {
      fields.email = 'Format email tidak valid';
    }

    if (!rawNoHp) {
      fields.no_hp = 'Nomor HP wajib diisi';
    } else if (!PHONE_REGEX.test(rawNoHp)) {
      fields.no_hp = 'Nomor HP harus 9 sampai 15 digit angka';
    }

    if (!password) {
      fields.password = 'Kata sandi wajib diisi';
    } else if (password.length < 8) {
      fields.password = 'Kata sandi minimal 8 karakter';
    }

    if (Object.keys(fields).length > 0) {
      throw Errors.validation(fields);
    }

    // Cek keunikan email & NIM sesuai kode error 409 kontrak
    const emailExists = await db.query(
      'SELECT 1 FROM users WHERE lower(email) = lower($1)',
      [email]
    );
    if (emailExists.rowCount > 0) {
      throw Errors.emailTaken();
    }

    const nimExists = await db.query('SELECT 1 FROM users WHERE nim = $1', [
      nim,
    ]);
    if (nimExists.rowCount > 0) {
      throw Errors.nimTaken();
    }

    const passwordHash = await bcrypt.hash(password, 10);

    let inserted;
    try {
      inserted = await db.query(
        `INSERT INTO users (nim, nama, email, no_hp, password_hash)
         VALUES ($1, $2, $3, $4, $5)
         RETURNING id, trim(nim) AS nim, nama, email, no_hp, avatar_url, is_superadmin`,
        [nim, nama, email, rawNoHp, passwordHash]
      );
    } catch (err) {
      if (err && err.code === '23505') {
        if (String(err.constraint).includes('email')) throw Errors.emailTaken();
        if (String(err.constraint).includes('nim')) throw Errors.nimTaken();
      }
      throw err;
    }

    const userObj = await buildUserObject(req, inserted.rows[0]);
    const token = signAuthToken(userObj.id);

    return sendData(
      res,
      {
        token,
        token_type: 'Bearer',
        expires_in: env.jwtExpiresInSeconds,
        user: userObj,
      },
      201
    );
  })
);

/**
 * 2. POST /api/v1/auth/login
 * Masuk menggunakan identifier (Email atau NIM 10 digit) dan password.
 */
router.post(
  '/auth/login',
  asyncHandler(async (req, res) => {
    const body = req.body || {};
    const identifier =
      typeof body.identifier === 'string' ? body.identifier.trim() : '';
    const password = typeof body.password === 'string' ? body.password : '';

    const fields = {};
    if (!identifier) fields.identifier = 'Email atau NIM wajib diisi';
    if (!password) fields.password = 'Kata sandi wajib diisi';
    if (Object.keys(fields).length > 0) {
      throw Errors.validation(fields);
    }

    const userRes = await db.query(
      `SELECT id, trim(nim) AS nim, nama, email, no_hp, avatar_url, password_hash, is_superadmin
       FROM users
       WHERE lower(email) = lower($1) OR nim = $1
       LIMIT 1`,
      [identifier]
    );

    if (userRes.rowCount === 0) {
      throw Errors.invalidCredentials();
    }

    const userRow = userRes.rows[0];
    const match = await bcrypt.compare(password, userRow.password_hash);
    if (!match) {
      throw Errors.invalidCredentials();
    }

    const userObj = await buildUserObject(req, userRow);
    const token = signAuthToken(userObj.id);

    return sendData(res, {
      token,
      token_type: 'Bearer',
      expires_in: env.jwtExpiresInSeconds,
      user: userObj,
    });
  })
);

/**
 * 3. GET /api/v1/me
 * Profil pengguna yang sedang login.
 */
router.get(
  '/me',
  requireAuth,
  asyncHandler(async (req, res) => {
    const userObj = await buildUserObject(req, req.user);
    return sendData(res, userObj);
  })
);

/**
 * 3c. PATCH /api/v1/me
 * Mengubah nama tampilan pengguna (`users.nama`).
 */
router.patch(
  '/me',
  requireAuth,
  asyncHandler(async (req, res) => {
    const body = req.body || {};
    const nama = typeof body.nama === 'string' ? body.nama.trim() : '';
    if (nama.length < 2 || nama.length > 100) {
      throw Errors.validation({
        nama: 'Nama harus antara 2 sampai 100 karakter',
      });
    }

    const updated = await db.query(
      `UPDATE users SET nama = $1, updated_at = now()
       WHERE id = $2
       RETURNING id, trim(nim) AS nim, nama, email, no_hp, avatar_url, is_superadmin`,
      [nama, req.user.id]
    );
    const userObj = await buildUserObject(req, updated.rows[0]);
    return sendData(res, userObj);
  })
);

/**
 * Menghapus berkas foto profil lama dari disk. Hanya berkas di folder
 * avatars yang disentuh; path lain (mis. URL luar) diabaikan.
 */
function removeAvatarFile(storedPath) {
  if (!storedPath || !storedPath.startsWith(AVATAR_PUBLIC_PREFIX)) return;
  const fileName = path.basename(storedPath);
  cleanupUploadedFiles([
    { path: path.join(env.uploadsPublicDir, 'avatars', fileName) },
  ]);
}

/**
 * 3a. PUT /api/v1/me/avatar
 * Mengganti foto profil (multipart, field `avatar`, JPG/PNG/WebP, maks 2 MB).
 */
router.put(
  '/me/avatar',
  requireAuth,
  uploadAvatar,
  asyncHandler(async (req, res) => {
    if (!req.file) {
      throw Errors.validation(
        { avatar: 'Pilih foto profil terlebih dahulu' },
        'Foto profil belum dipilih.'
      );
    }

    const storedPath = `${AVATAR_PUBLIC_PREFIX}${path.basename(req.file.path)}`;
    let updated;
    try {
      updated = await db.query(
        `UPDATE users SET avatar_url = $1, updated_at = now()
         WHERE id = $2
         RETURNING id, trim(nim) AS nim, nama, email, no_hp, avatar_url, is_superadmin`,
        [storedPath, req.user.id]
      );
    } catch (err) {
      cleanupUploadedFiles([req.file]);
      throw err;
    }

    removeAvatarFile(req.user.avatar_url);
    const userObj = await buildUserObject(req, updated.rows[0]);
    return sendData(res, userObj);
  })
);

/**
 * 3b. DELETE /api/v1/me/avatar
 * Menghapus foto profil. Aman dipanggil berulang (tetap 200).
 */
router.delete(
  '/me/avatar',
  requireAuth,
  asyncHandler(async (req, res) => {
    const updated = await db.query(
      `UPDATE users SET avatar_url = NULL, updated_at = now()
       WHERE id = $1
       RETURNING id, trim(nim) AS nim, nama, email, no_hp, avatar_url, is_superadmin`,
      [req.user.id]
    );

    removeAvatarFile(req.user.avatar_url);
    const userObj = await buildUserObject(req, updated.rows[0]);
    return sendData(res, userObj);
  })
);

module.exports = {
  authRouter: router,
  buildUserObject,
};
