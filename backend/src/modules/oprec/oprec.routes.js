const fs = require('fs');
const path = require('path');
const express = require('express');
const db = require('../../config/db');
const env = require('../../config/env');
const { Errors } = require('../../utils/errors');
const {
  asyncHandler,
  sendData,
  sendList,
  parsePagination,
  buildPublicUrl,
  isUuid,
  charLength,
  clampFileName,
  inlineDisposition,
} = require('../../utils/response');
const { requireAuth } = require('../../middlewares/auth.middleware');
const {
  uploadOprecFiles,
  normalizeOprecMime,
  matchesSlotAccept,
  cleanupUploadedFiles,
} = require('../../middlewares/upload.middleware');
const { buildOprecMap } = require('../posts/posts.routes');

const router = express.Router();

const NIM_REGEX = /^[0-9]{10}$/;
const WA_REGEX = /^(\+62|62|0)8[0-9]{8,11}$/;
const VALID_REG_STATUSES = new Set([
  'menunggu',
  'seleksi',
  'wawancara',
  'diterima',
  'ditolak',
  'dibatalkan',
]);

/**
 * Memformat satu baris oprec menjadi Objek Oprec (dipakai GET /oprec & GET /oprec/:post_id).
 */
function formatOprecItem(req, postRow, oprecDetail) {
  return {
    id: postRow.id,
    title: postRow.title,
    description: postRow.content || postRow.description,
    summary: postRow.description,
    ukm: {
      id: postRow.ukm_id,
      name: postRow.ukm_name,
      logo_url: buildPublicUrl(req, postRow.ukm_logo_url),
    },
    open_at: oprecDetail ? oprecDetail.open_at : null,
    close_at: oprecDetail ? oprecDetail.close_at : null,
    poster_url: oprecDetail ? oprecDetail.poster_url : null,
    requirements: oprecDetail ? oprecDetail.requirements : [],
    terms: oprecDetail ? oprecDetail.terms : [],
    required_files: oprecDetail ? oprecDetail.required_files : [],
    is_closed: oprecDetail ? oprecDetail.is_closed : false,
    my_registration: oprecDetail ? oprecDetail.my_registration : null,
  };
}

/**
 * Mengambil Objek Registration lengkap (dipakai endpoint mobile 21–24 & admin A12/A13/A15).
 */
async function fetchRegistrationObject(
  req,
  registrationId,
  { includeHistory = false, includePost = false, includeUser = false, isAdminView = false } = {},
  client = db
) {
  const regRes = await client.query(
    `SELECT
       r.id,
       r.user_id,
       r.post_id,
       r.full_name,
       trim(r.nim) AS nim,
       r.prodi,
       r.whatsapp,
       r.motivation,
       r.status,
       r.submitted_at,
       r.updated_at,
       r.cancelled_at,
       (r.status = 'menunggu' AND now() <= d.close_at) AS can_modify,
       p.title AS post_title,
       p.ukm_id,
       uk.name AS ukm_name,
       uk.logo_url AS ukm_logo_url,
       d.close_at,
       u.nama AS user_nama,
       trim(u.nim) AS user_nim,
       u.email AS user_email,
       u.no_hp AS user_no_hp
     FROM oprec_registrations r
     JOIN posts p ON p.id = r.post_id
     JOIN ukm uk ON uk.id = p.ukm_id
     JOIN oprec_details d ON d.post_id = p.id
     JOIN users u ON u.id = r.user_id
     WHERE r.id = $1`,
    [registrationId]
  );

  if (regRes.rowCount === 0) {
    throw Errors.notFound();
  }

  const row = regRes.rows[0];

  const filesRes = await client.query(
    `SELECT
       rf.id,
       rf.required_file_id,
       s.label,
       rf.file_name,
       rf.file_size_bytes,
       rf.file_mime
     FROM oprec_registration_files rf
     JOIN oprec_required_files s ON s.id = rf.required_file_id
     WHERE rf.registration_id = $1
     ORDER BY s.sort_order ASC, rf.uploaded_at ASC`,
    [registrationId]
  );

  const downloadPrefix = isAdminView
    ? `/api/v1/admin/registrations/${row.id}/files`
    : `/api/v1/registrations/${row.id}/files`;

  const files = filesRes.rows.map((f) => ({
    id: f.id,
    required_file_id: f.required_file_id,
    label: f.label,
    name: f.file_name,
    size_bytes: Number(f.file_size_bytes) || 0,
    mime: f.file_mime,
    download_url: `${downloadPrefix}/${f.id}`,
  }));

  const obj = {
    id: row.id,
    post_id: row.post_id,
    full_name: row.full_name,
    nim: row.nim,
    prodi: row.prodi,
    whatsapp: row.whatsapp,
    motivation: row.motivation,
    status: row.status,
    files,
    can_modify: Boolean(row.can_modify),
    submitted_at: row.submitted_at,
    updated_at: row.updated_at,
    cancelled_at: row.cancelled_at || null,
  };

  if (includePost) {
    obj.post = {
      id: row.post_id,
      title: row.post_title,
      ukm_name: row.ukm_name,
      logo_url: buildPublicUrl(req, row.ukm_logo_url),
      close_at: row.close_at,
    };
  }

  if (includeUser) {
    obj.user = {
      id: row.user_id,
      nama: row.user_nama,
      nim: row.user_nim,
      email: row.user_email,
      no_hp: row.user_no_hp,
    };
  }

  if (includeHistory) {
    const histRes = await client.query(
      `SELECT from_status, to_status, note, changed_by, changed_at
       FROM oprec_status_history
       WHERE registration_id = $1
       ORDER BY changed_at ASC, id ASC`,
      [registrationId]
    );
    obj.history = histRes.rows.map((h) => ({
      from_status: h.from_status || null,
      to_status: h.to_status,
      note: h.note || null,
      changed_by: h.changed_by,
      changed_at: h.changed_at,
    }));
  }

  return obj;
}

/**
 * Mengurai daftar berkas Multer berformat field "files[<required_file_id>]".
 */
function parseSlotUploads(uploadedFiles = [], slotMap) {
  const bySlotId = new Map();
  const invalidFields = {};

  for (const file of uploadedFiles) {
    const match = /^files\[([^\]]+)\]$/.exec(file.fieldname || '');
    if (!match) {
      invalidFields[file.fieldname || 'files'] = 'Nama field berkas tidak dikenal';
      continue;
    }

    const slotId = match[1].trim();
    if (!slotMap.has(slotId)) {
      invalidFields[file.fieldname] = 'Slot berkas tidak ditemukan pada oprec ini';
      continue;
    }

    const slot = slotMap.get(slotId);
    const mime = normalizeOprecMime(file);
    if (!mime || !matchesSlotAccept(mime, slot.accept)) {
      throw Errors.unsupportedFileType();
    }

    bySlotId.set(slotId, { file, mime, slot });
  }

  return { bySlotId, invalidFields };
}

/**
 * Berkas yang terunggah tetapi tidak dipakai (mis. satu slot dikirim dua kali,
 * yang dipakai hanya berkas terakhir). Dihapus setelah transaksi sukses agar
 * tidak menumpuk di folder privat.
 */
function unusedUploads(uploadedFiles, bySlotId) {
  const used = new Set([...bySlotId.values()].map((item) => item.file));
  return uploadedFiles.filter((f) => !used.has(f));
}

/**
 * 19. GET /api/v1/oprec
 * Daftar postingan oprec (?status=open|closed&ukm_id=...&page=1&limit=20).
 */
router.get(
  '/oprec',
  requireAuth,
  asyncHandler(async (req, res) => {
    const { page, limit, offset } = parsePagination(req.query, 20, 50);
    const status =
      typeof req.query.status === 'string' && req.query.status.trim()
        ? req.query.status.trim()
        : null;
    const ukmId =
      typeof req.query.ukm_id === 'string' && req.query.ukm_id.trim()
        ? req.query.ukm_id.trim()
        : null;

    const fields = {};
    if (status && status !== 'open' && status !== 'closed') {
      fields.status = 'Status harus bernilai open atau closed';
    }
    if (ukmId && !isUuid(ukmId)) {
      fields.ukm_id = 'ID UKM tidak valid';
    }
    if (Object.keys(fields).length > 0) {
      throw Errors.validation(fields);
    }

    const whereParams = [];
    const conditions = ["p.category = 'oprec'", 'p.published_at <= now()'];

    if (status === 'open') {
      // Sama dengan has_open_oprec: sudah dibuka (open_at) dan belum ditutup.
      conditions.push('now() BETWEEN d.open_at AND d.close_at');
    } else if (status === 'closed') {
      conditions.push('now() > d.close_at');
    }

    if (ukmId) {
      whereParams.push(ukmId);
      conditions.push(`p.ukm_id = $${whereParams.length}`);
    }

    const whereClause = `WHERE ${conditions.join(' AND ')}`;

    const countRes = await db.query(
      `SELECT count(*)::int AS total
       FROM posts p
       JOIN oprec_details d ON d.post_id = p.id
       ${whereClause}`,
      whereParams
    );
    const total = countRes.rows[0].total;

    const dataParams = [...whereParams, limit, offset];
    const limitIdx = whereParams.length + 1;
    const offsetIdx = whereParams.length + 2;

    const listRes = await db.query(
      `SELECT
         p.id,
         p.ukm_id,
         p.title,
         p.description,
         p.content,
         u.name AS ukm_name,
         u.logo_url AS ukm_logo_url
       FROM posts p
       JOIN oprec_details d ON d.post_id = p.id
       JOIN ukm u ON u.id = p.ukm_id
       ${whereClause}
       ORDER BY d.close_at ASC, p.published_at DESC
       LIMIT $${limitIdx} OFFSET $${offsetIdx}`,
      dataParams
    );

    const postIds = listRes.rows.map((r) => r.id);
    const oprecMap = await buildOprecMap(req, postIds, req.user.id);

    const items = listRes.rows.map((row) =>
      formatOprecItem(req, row, oprecMap.get(row.id))
    );

    return sendList(res, items, { page, limit, total });
  })
);

/**
 * 20. GET /api/v1/oprec/:post_id
 * Detail satu oprec.
 */
router.get(
  '/oprec/:post_id',
  requireAuth,
  asyncHandler(async (req, res) => {
    const postId = req.params.post_id;
    if (!isUuid(postId)) throw Errors.notFound();

    const postRes = await db.query(
      `SELECT
         p.id,
         p.ukm_id,
         p.title,
         p.description,
         p.content,
         u.name AS ukm_name,
         u.logo_url AS ukm_logo_url
       FROM posts p
       JOIN oprec_details d ON d.post_id = p.id
       JOIN ukm u ON u.id = p.ukm_id
       WHERE p.id = $1 AND p.category = 'oprec' AND p.published_at <= now()`,
      [postId]
    );
    if (postRes.rowCount === 0) throw Errors.notFound();

    const oprecMap = await buildOprecMap(req, [postId], req.user.id);
    const item = formatOprecItem(
      req,
      postRes.rows[0],
      oprecMap.get(postId)
    );
    return sendData(res, item);
  })
);

/**
 * 21. POST /api/v1/oprec/:post_id/registrations
 * Mendaftar oprec + unggah berkas per slot (multipart/form-data).
 */
router.post(
  '/oprec/:post_id/registrations',
  requireAuth,
  uploadOprecFiles,
  asyncHandler(async (req, res) => {
    const uploadedFiles = req.files || [];

    try {
      const postId = req.params.post_id;
      if (!isUuid(postId)) throw Errors.notFound();

      const oprecRes = await db.query(
        `SELECT
           p.id,
           (now() > d.close_at) AS is_closed,
           (now() < d.open_at) AS not_open_yet
         FROM posts p
         JOIN oprec_details d ON d.post_id = p.id
         WHERE p.id = $1 AND p.category = 'oprec' AND p.published_at <= now()`,
        [postId]
      );
      if (oprecRes.rowCount === 0) throw Errors.notFound();
      if (oprecRes.rows[0].is_closed) throw Errors.oprecClosed();
      // Kontrak hanya mengatur close_at; keputusan tim (9 Des 2026): pendaftaran
      // sebelum open_at juga ditolak dengan kode yang sama, pesan berbeda.
      if (oprecRes.rows[0].not_open_yet) {
        throw Errors.oprecClosed('Pendaftaran belum dibuka.');
      }

      // Cek pendaftaran aktif milik user pada oprec ini
      const activeReg = await db.query(
        `SELECT 1 FROM oprec_registrations
         WHERE user_id = $1 AND post_id = $2 AND status <> 'dibatalkan'`,
        [req.user.id, postId]
      );
      if (activeReg.rowCount > 0) {
        throw Errors.alreadyRegistered();
      }

      // Ambil daftar slot berkas oprec
      const slotsRes = await db.query(
        `SELECT id, label, accept, is_required
         FROM oprec_required_files
         WHERE post_id = $1
         ORDER BY sort_order ASC`,
        [postId]
      );
      const slotMap = new Map(slotsRes.rows.map((s) => [s.id, s]));

      const body = req.body || {};
      const fullName =
        typeof body.full_name === 'string' ? body.full_name.trim() : '';
      const nim = typeof body.nim === 'string' ? body.nim.trim() : '';
      const prodi = typeof body.prodi === 'string' ? body.prodi.trim() : '';
      const whatsapp =
        typeof body.whatsapp === 'string'
          ? body.whatsapp.trim().replace(/[\s-]/g, '')
          : '';
      const motivation =
        typeof body.motivation === 'string' ? body.motivation.trim() : '';

      const fields = {};
      if (!fullName || charLength(fullName) < 3 || charLength(fullName) > 100) {
        fields.full_name = 'Nama lengkap harus 3 sampai 100 karakter';
      }
      if (!NIM_REGEX.test(nim)) {
        fields.nim = 'NIM harus 10 digit angka';
      }
      if (!prodi || charLength(prodi) < 2 || charLength(prodi) > 100) {
        fields.prodi = 'Program studi harus 2 sampai 100 karakter';
      }
      if (!WA_REGEX.test(whatsapp)) {
        fields.whatsapp = 'Nomor WhatsApp tidak valid';
      }
      if (
        !motivation ||
        charLength(motivation) < 20 ||
        charLength(motivation) > 1000
      ) {
        fields.motivation = 'Motivasi harus 20 sampai 1000 karakter';
      }

      const { bySlotId, invalidFields } = parseSlotUploads(
        uploadedFiles,
        slotMap
      );
      Object.assign(fields, invalidFields);

      for (const slot of slotsRes.rows) {
        if (slot.is_required && !bySlotId.has(slot.id)) {
          fields[`files[${slot.id}]`] = 'Berkas wajib diunggah';
        }
      }

      if (Object.keys(fields).length > 0) {
        throw Errors.validation(fields, 'Data pendaftaran belum valid.');
      }

      const createdReg = await db.withTransaction(async (client) => {
        let regInsert;
        try {
          regInsert = await client.query(
            `INSERT INTO oprec_registrations
               (user_id, post_id, full_name, nim, prodi, whatsapp, motivation, status)
             VALUES ($1, $2, $3, $4, $5, $6, $7, 'menunggu')
             RETURNING id`,
            [req.user.id, postId, fullName, nim, prodi, whatsapp, motivation]
          );
        } catch (err) {
          if (err && err.code === '23505') {
            throw Errors.alreadyRegistered();
          }
          throw err;
        }

        const regId = regInsert.rows[0].id;

        for (const [slotId, item] of bySlotId.entries()) {
          const relativePath = `registrations/${path.basename(item.file.path)}`;
          await client.query(
            `INSERT INTO oprec_registration_files
               (registration_id, required_file_id, file_name, file_path, file_size_bytes, file_mime)
             VALUES ($1, $2, $3, $4, $5, $6)`,
            [
              regId,
              slotId,
              clampFileName(item.file.originalname),
              relativePath,
              item.file.size,
              item.mime,
            ]
          );
        }

        await client.query(
          `INSERT INTO oprec_status_history
             (registration_id, from_status, to_status, note, changed_by)
           VALUES ($1, NULL, 'menunggu', NULL, 'mahasiswa')`,
          [regId]
        );

        return fetchRegistrationObject(
          req,
          regId,
          { includeHistory: true },
          client
        );
      });

      cleanupUploadedFiles(unusedUploads(uploadedFiles, bySlotId));
      res.location(`/api/v1/registrations/${createdReg.id}`);
      return sendData(res, createdReg, 201);
    } catch (err) {
      cleanupUploadedFiles(uploadedFiles);
      throw err;
    }
  })
);

/**
 * 22. GET /api/v1/registrations
 * Daftar pendaftaran oprec milik pengguna yang sedang login.
 */
router.get(
  '/registrations',
  requireAuth,
  asyncHandler(async (req, res) => {
    const { page, limit, offset } = parsePagination(req.query, 20, 50);
    const status =
      typeof req.query.status === 'string' && req.query.status.trim()
        ? req.query.status.trim()
        : null;

    if (status && !VALID_REG_STATUSES.has(status)) {
      throw Errors.validation({ status: 'Status pendaftaran tidak valid' });
    }

    const whereParams = [req.user.id];
    const conditions = ['user_id = $1'];

    if (status) {
      whereParams.push(status);
      conditions.push(`status = $${whereParams.length}`);
    }

    const whereClause = `WHERE ${conditions.join(' AND ')}`;

    const countRes = await db.query(
      `SELECT count(*)::int AS total FROM oprec_registrations ${whereClause}`,
      whereParams
    );
    const total = countRes.rows[0].total;

    const listRes = await db.query(
      `SELECT id
       FROM oprec_registrations
       ${whereClause}
       ORDER BY submitted_at DESC
       LIMIT $${whereParams.length + 1} OFFSET $${whereParams.length + 2}`,
      [...whereParams, limit, offset]
    );

    const items = [];
    for (const r of listRes.rows) {
      const full = await fetchRegistrationObject(req, r.id, {
        includePost: true,
      });
      items.push(full);
    }

    return sendList(res, items, { page, limit, total });
  })
);

/**
 * 23. GET /api/v1/registrations/:id
 * Detail satu pendaftaran oprec beserta riwayat status (history).
 */
router.get(
  '/registrations/:id',
  requireAuth,
  asyncHandler(async (req, res) => {
    const regId = req.params.id;
    if (!isUuid(regId)) throw Errors.notFound();

    const ownerRes = await db.query(
      'SELECT user_id FROM oprec_registrations WHERE id = $1',
      [regId]
    );
    if (ownerRes.rowCount === 0) throw Errors.notFound();
    if (ownerRes.rows[0].user_id !== req.user.id) {
      throw Errors.forbidden();
    }

    const reg = await fetchRegistrationObject(req, regId, {
      includePost: true,
      includeHistory: true,
    });
    return sendData(res, reg);
  })
);

/**
 * 24. PATCH /api/v1/registrations/:id
 * Ubah data pendaftaran atau ganti berkas per slot (hanya saat menunggu & sebelum close_at).
 */
router.patch(
  '/registrations/:id',
  requireAuth,
  uploadOprecFiles,
  asyncHandler(async (req, res) => {
    const uploadedFiles = req.files || [];
    const oldFilePathsToDelete = [];

    try {
      const regId = req.params.id;
      if (!isUuid(regId)) throw Errors.notFound();

      const currentRes = await db.query(
        `SELECT
           r.*,
           trim(r.nim) AS nim_clean,
           (now() > d.close_at) AS is_closed
         FROM oprec_registrations r
         JOIN oprec_details d ON d.post_id = r.post_id
         WHERE r.id = $1`,
        [regId]
      );
      if (currentRes.rowCount === 0) throw Errors.notFound();

      const current = currentRes.rows[0];
      if (current.user_id !== req.user.id) {
        throw Errors.forbidden();
      }
      if (current.status !== 'menunggu') {
        throw Errors.registrationLocked();
      }
      if (current.is_closed) {
        throw Errors.oprecClosed();
      }

      const slotsRes = await db.query(
        'SELECT id, label, accept, is_required FROM oprec_required_files WHERE post_id = $1',
        [current.post_id]
      );
      const slotMap = new Map(slotsRes.rows.map((s) => [s.id, s]));

      const body = req.body || {};
      const fullName =
        body.full_name !== undefined ? String(body.full_name).trim() : current.full_name;
      const nim =
        body.nim !== undefined ? String(body.nim).trim() : current.nim_clean;
      const prodi =
        body.prodi !== undefined ? String(body.prodi).trim() : current.prodi;
      const whatsapp =
        body.whatsapp !== undefined
          ? String(body.whatsapp).trim().replace(/[\s-]/g, '')
          : current.whatsapp;
      const motivation =
        body.motivation !== undefined
          ? String(body.motivation).trim()
          : current.motivation;

      const fields = {};
      if (!fullName || charLength(fullName) < 3 || charLength(fullName) > 100) {
        fields.full_name = 'Nama lengkap harus 3 sampai 100 karakter';
      }
      if (!NIM_REGEX.test(nim)) {
        fields.nim = 'NIM harus 10 digit angka';
      }
      if (!prodi || charLength(prodi) < 2 || charLength(prodi) > 100) {
        fields.prodi = 'Program studi harus 2 sampai 100 karakter';
      }
      if (!WA_REGEX.test(whatsapp)) {
        fields.whatsapp = 'Nomor WhatsApp tidak valid';
      }
      if (
        !motivation ||
        charLength(motivation) < 20 ||
        charLength(motivation) > 1000
      ) {
        fields.motivation = 'Motivasi harus 20 sampai 1000 karakter';
      }

      const { bySlotId, invalidFields } = parseSlotUploads(
        uploadedFiles,
        slotMap
      );
      Object.assign(fields, invalidFields);

      if (Object.keys(fields).length > 0) {
        throw Errors.validation(fields, 'Data pendaftaran belum valid.');
      }

      const updatedReg = await db.withTransaction(async (client) => {
        // Syarat status diulang di UPDATE: bila admin mengubah status di sela
        // pengecekan di atas dan baris ini, tidak ada baris yang berubah.
        const upd = await client.query(
          `UPDATE oprec_registrations
           SET full_name = $1,
               nim = $2,
               prodi = $3,
               whatsapp = $4,
               motivation = $5,
               updated_at = now()
           WHERE id = $6 AND status = 'menunggu'`,
          [fullName, nim, prodi, whatsapp, motivation, regId]
        );
        if (upd.rowCount === 0) {
          throw Errors.registrationLocked();
        }

        for (const [slotId, item] of bySlotId.entries()) {
          const oldFileRes = await client.query(
            `SELECT file_path FROM oprec_registration_files
             WHERE registration_id = $1 AND required_file_id = $2`,
            [regId, slotId]
          );
          if (oldFileRes.rowCount > 0) {
            oldFilePathsToDelete.push(
              path.join(env.uploadsPrivateDir, oldFileRes.rows[0].file_path)
            );
          }

          const relativePath = `registrations/${path.basename(item.file.path)}`;
          await client.query(
            `INSERT INTO oprec_registration_files
               (registration_id, required_file_id, file_name, file_path, file_size_bytes, file_mime, uploaded_at)
             VALUES ($1, $2, $3, $4, $5, $6, now())
             ON CONFLICT (registration_id, required_file_id)
             DO UPDATE SET
               file_name = EXCLUDED.file_name,
               file_path = EXCLUDED.file_path,
               file_size_bytes = EXCLUDED.file_size_bytes,
               file_mime = EXCLUDED.file_mime,
               uploaded_at = now()`,
            [
              regId,
              slotId,
              clampFileName(item.file.originalname),
              relativePath,
              item.file.size,
              item.mime,
            ]
          );
        }

        return fetchRegistrationObject(
          req,
          regId,
          { includeHistory: true },
          client
        );
      });

      // Hapus berkas lama yang sudah digantikan setelah transaksi sukses
      for (const oldPath of oldFilePathsToDelete) {
        if (fs.existsSync(oldPath)) {
          try {
            fs.unlinkSync(oldPath);
          } catch (_e) {
            // Abaikan
          }
        }
      }

      cleanupUploadedFiles(unusedUploads(uploadedFiles, bySlotId));
      return sendData(res, updatedReg);
    } catch (err) {
      cleanupUploadedFiles(uploadedFiles);
      throw err;
    }
  })
);

/**
 * 25. DELETE /api/v1/registrations/:id
 * Batalkan pendaftaran (soft-cancel menjadi 'dibatalkan', riwayat & berkas tetap disimpan).
 */
router.delete(
  '/registrations/:id',
  requireAuth,
  asyncHandler(async (req, res) => {
    const regId = req.params.id;
    if (!isUuid(regId)) throw Errors.notFound();

    const currentRes = await db.query(
      `SELECT
         r.id,
         r.user_id,
         r.status,
         (now() > d.close_at) AS is_closed
       FROM oprec_registrations r
       JOIN oprec_details d ON d.post_id = r.post_id
       WHERE r.id = $1`,
      [regId]
    );
    if (currentRes.rowCount === 0) throw Errors.notFound();

    const current = currentRes.rows[0];
    if (current.user_id !== req.user.id) {
      throw Errors.forbidden();
    }
    // Sesuai kontrak modul3.md: periksa REGISTRATION_LOCKED lebih dulu sebelum OPREC_CLOSED
    if (current.status !== 'menunggu') {
      throw Errors.registrationLocked();
    }
    if (current.is_closed) {
      throw Errors.oprecClosed();
    }

    await db.withTransaction(async (client) => {
      // Syarat status diulang di UPDATE agar tidak menimpa perubahan status
      // oleh admin yang terjadi bersamaan (riwayat tetap konsisten).
      const upd = await client.query(
        `UPDATE oprec_registrations
         SET status = 'dibatalkan', cancelled_at = now(), updated_at = now()
         WHERE id = $1 AND status = 'menunggu'`,
        [regId]
      );
      if (upd.rowCount === 0) {
        throw Errors.registrationLocked();
      }
      await client.query(
        `INSERT INTO oprec_status_history
           (registration_id, from_status, to_status, note, changed_by)
         VALUES ($1, 'menunggu', 'dibatalkan', NULL, 'mahasiswa')`,
        [regId]
      );
    });

    return res.status(204).send();
  })
);

/**
 * 26. GET /api/v1/registrations/:id/files/:file_id
 * Unduh berkas pendaftaran milik sendiri secara privat (NFR-04).
 */
router.get(
  '/registrations/:id/files/:file_id',
  requireAuth,
  asyncHandler(async (req, res) => {
    const { id: regId, file_id: fileId } = req.params;
    if (!isUuid(regId) || !isUuid(fileId)) throw Errors.notFound();

    const regRes = await db.query(
      'SELECT user_id FROM oprec_registrations WHERE id = $1',
      [regId]
    );
    if (regRes.rowCount === 0) throw Errors.notFound();
    if (regRes.rows[0].user_id !== req.user.id) {
      throw Errors.forbidden();
    }

    const fileRes = await db.query(
      `SELECT file_name, file_path, file_mime
       FROM oprec_registration_files
       WHERE id = $1 AND registration_id = $2`,
      [fileId, regId]
    );
    if (fileRes.rowCount === 0) throw Errors.notFound();

    const fileRow = fileRes.rows[0];
    const absPath = path.join(env.uploadsPrivateDir, fileRow.file_path);
    if (!fs.existsSync(absPath)) {
      throw Errors.notFound('Berkas fisik tidak ditemukan di server.');
    }

    res.setHeader('Content-Type', fileRow.file_mime);
    res.setHeader('Content-Disposition', inlineDisposition(fileRow.file_name));
    return res.sendFile(absPath);
  })
);

module.exports = {
  oprecRouter: router,
  fetchRegistrationObject,
};
