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
const {
  requireAuth,
  requireSuperadmin,
  requireAnyAdmin,
  canManageUkm,
} = require('../../middlewares/auth.middleware');
const {
  uploadAdminUkmFiles,
  uploadAdminPostFiles,
  detectAttachmentType,
  cleanupUploadedFiles,
} = require('../../middlewares/upload.middleware');
const { formatUkmRow, fetchSingleUkm } = require('../ukm/ukm.routes');
const {
  fetchPostDetail,
  buildOprecMap,
  VALID_CATEGORIES,
} = require('../posts/posts.routes');
const { fetchRegistrationObject } = require('../oprec/oprec.routes');

const router = express.Router();

const VALID_ACCEPTS = new Set(['image', 'pdf', 'any']);
const STATUS_LABELS = {
  menunggu: 'Menunggu',
  seleksi: 'Seleksi Berkas',
  wawancara: 'Wawancara',
  diterima: 'Diterima',
  ditolak: 'Ditolak',
  dibatalkan: 'Dibatalkan',
};

const ALLOWED_STATUS_TRANSITIONS = {
  menunggu: new Set(['seleksi']),
  seleksi: new Set(['wawancara', 'ditolak']),
  wawancara: new Set(['diterima', 'ditolak']),
  diterima: new Set(),
  ditolak: new Set(),
  dibatalkan: new Set(),
};

function parseJsonArrayField(rawValue, fieldName, errorsObj) {
  if (rawValue === undefined || rawValue === null || rawValue === '') {
    return [];
  }
  if (Array.isArray(rawValue)) return rawValue;
  if (typeof rawValue === 'string') {
    try {
      const parsed = JSON.parse(rawValue);
      if (Array.isArray(parsed)) return parsed;
    } catch (_e) {
      // Jatuh ke error di bawah
    }
  }
  errorsObj[fieldName] = `${fieldName} harus berupa JSON array yang valid`;
  return [];
}

/**
 * Menghapus berkas publik hasil unggahan admin (logo, banner, poster, lampiran)
 * yang sudah tidak dirujuk baris mana pun, mis. setelah diganti atau dihapus.
 * Hanya folder unggahan admin (ukm/, posts/, attachments/); aset seed di images/
 * tidak disentuh karena bisa dipakai bersama. Dipanggil SETELAH transaksi sukses;
 * kegagalan menghapus tidak menggagalkan respons.
 */
async function removeUnusedPublicFiles(urls) {
  for (const url of new Set(urls.filter(Boolean))) {
    try {
      if (!url.startsWith('/uploads/public/')) continue;
      const [dir, fileName, ...rest] = url
        .slice('/uploads/public/'.length)
        .split('/');
      if (
        rest.length > 0 ||
        !['ukm', 'posts', 'attachments'].includes(dir) ||
        !fileName ||
        fileName !== path.basename(fileName) ||
        fileName === '..'
      ) {
        continue;
      }

      const refs = await db.query(
        `SELECT
           (SELECT count(*) FROM ukm WHERE logo_url = $1 OR banner_url = $1)
         + (SELECT count(*) FROM posts WHERE banner_url = $1)
         + (SELECT count(*) FROM oprec_details WHERE poster_url = $1)
         + (SELECT count(*) FROM post_attachments WHERE url = $1) AS total`,
        [url]
      );
      if (Number(refs.rows[0].total) > 0) continue;

      const absPath = path.join(env.uploadsPublicDir, dir, fileName);
      if (fs.existsSync(absPath)) fs.unlinkSync(absPath);
    } catch (err) {
      console.error('[removeUnusedPublicFiles]', err.message);
    }
  }
}

function collectAdminFiles(req) {
  if (!req.files) return [];
  if (Array.isArray(req.files)) return req.files;
  return Object.values(req.files).flat();
}

/**
 * A1. GET /api/v1/admin/ukm
 * Daftar UKM yang dikelola pengurus (semua UKM bila superadmin).
 */
router.get(
  '/admin/ukm',
  requireAuth,
  requireAnyAdmin,
  asyncHandler(async (req, res) => {
    const { page, limit, offset } = parsePagination(req.query, 20, 50);

    const whereParams = [];
    let whereClause = '';
    if (!req.user.is_superadmin) {
      whereParams.push(req.user.id);
      whereClause = `WHERE EXISTS (
        SELECT 1 FROM ukm_admins ua WHERE ua.ukm_id = u.id AND ua.user_id = $1
      )`;
    }

    const countRes = await db.query(
      `SELECT count(*)::int AS total FROM ukm u ${whereClause}`,
      whereParams
    );
    const total = countRes.rows[0].total;

    const userIdx = whereParams.length + 1;
    const limitIdx = whereParams.length + 2;
    const offsetIdx = whereParams.length + 3;

    const listRes = await db.query(
      `SELECT
         u.id,
         u.name,
         u.description,
         u.contact,
         u.logo_url,
         u.banner_url,
         u.is_verified,
         (SELECT count(*)::int FROM follows f WHERE f.ukm_id = u.id) AS follower_count,
         EXISTS (
           SELECT 1 FROM follows f WHERE f.ukm_id = u.id AND f.user_id = $${userIdx}
         ) AS followed_by_me,
         EXISTS (
           SELECT 1
           FROM posts p
           JOIN oprec_details d ON d.post_id = p.id
           WHERE p.ukm_id = u.id
             AND p.category = 'oprec'
             AND p.published_at <= now()
             AND now() BETWEEN d.open_at AND d.close_at
         ) AS has_open_oprec
       FROM ukm u
       ${whereClause}
       ORDER BY u.name ASC
       LIMIT $${limitIdx} OFFSET $${offsetIdx}`,
      [...whereParams, req.user.id, limit, offset]
    );

    const items = listRes.rows.map((row) => formatUkmRow(req, row));
    return sendList(res, items, { page, limit, total });
  })
);

/**
 * A2. POST /api/v1/admin/ukm
 * Buat UKM baru (khusus superadmin).
 */
router.post(
  '/admin/ukm',
  requireAuth,
  requireSuperadmin,
  uploadAdminUkmFiles,
  asyncHandler(async (req, res) => {
    const uploaded = collectAdminFiles(req);
    try {
      const body = req.body || {};
      const name = typeof body.name === 'string' ? body.name.trim() : '';
      const description =
        typeof body.description === 'string' ? body.description.trim() : '';
      const contact =
        typeof body.contact === 'string' && body.contact.trim()
          ? body.contact.trim()
          : null;
      const isVerified =
        body.is_verified !== undefined
          ? String(body.is_verified) === 'true'
          : true;

      const fields = {};
      if (!name || name.length > 100) {
        fields.name = 'Nama UKM wajib diisi (maksimal 100 karakter)';
      }
      if (!description) {
        fields.description = 'Deskripsi UKM wajib diisi';
      }
      if (contact && charLength(contact) > 255) {
        fields.contact = 'Kontak maksimal 255 karakter';
      }
      if (Object.keys(fields).length > 0) {
        throw Errors.validation(fields);
      }

      const dup = await db.query(
        'SELECT 1 FROM ukm WHERE lower(name) = lower($1)',
        [name]
      );
      if (dup.rowCount > 0) {
        throw Errors.validation({ name: 'Nama UKM sudah terdaftar' });
      }

      const logoFile = req.files && req.files.logo && req.files.logo[0];
      const bannerFile = req.files && req.files.banner && req.files.banner[0];

      const logoUrl = logoFile
        ? `/uploads/public/ukm/${path.basename(logoFile.path)}`
        : null;
      const bannerUrl = bannerFile
        ? `/uploads/public/ukm/${path.basename(bannerFile.path)}`
        : null;

      const ins = await db.query(
        `INSERT INTO ukm (name, description, contact, logo_url, banner_url, is_verified)
         VALUES ($1, $2, $3, $4, $5, $6)
         RETURNING id`,
        [name, description, contact, logoUrl, bannerUrl, isVerified]
      );

      const ukm = await fetchSingleUkm(req, ins.rows[0].id, req.user.id);
      return sendData(res, ukm, 201);
    } catch (err) {
      cleanupUploadedFiles(uploaded);
      throw err;
    }
  })
);

/**
 * A3. PATCH /api/v1/admin/ukm/:id
 * Ubah profil UKM, logo, dan banner (multipart/form-data).
 */
router.patch(
  '/admin/ukm/:id',
  requireAuth,
  requireAnyAdmin,
  uploadAdminUkmFiles,
  asyncHandler(async (req, res) => {
    const uploaded = collectAdminFiles(req);
    try {
      const ukmId = req.params.id;
      if (!isUuid(ukmId)) throw Errors.notFound();

      const curRes = await db.query('SELECT * FROM ukm WHERE id = $1', [ukmId]);
      if (curRes.rowCount === 0) throw Errors.notFound();

      const allowed = await canManageUkm(req.user, ukmId);
      if (!allowed) throw Errors.forbidden();

      const current = curRes.rows[0];
      const body = req.body || {};

      if (body.is_verified !== undefined && !req.user.is_superadmin) {
        throw Errors.forbidden();
      }

      const name =
        body.name !== undefined ? String(body.name).trim() : current.name;
      const description =
        body.description !== undefined
          ? String(body.description).trim()
          : current.description;
      const contact =
        body.contact !== undefined
          ? String(body.contact).trim() || null
          : current.contact;
      const isVerified =
        body.is_verified !== undefined
          ? String(body.is_verified) === 'true'
          : current.is_verified;

      const fields = {};
      if (!name || name.length > 100) {
        fields.name = 'Nama UKM wajib diisi (maksimal 100 karakter)';
      }
      if (!description) {
        fields.description = 'Deskripsi UKM wajib diisi';
      }
      if (contact && charLength(contact) > 255) {
        fields.contact = 'Kontak maksimal 255 karakter';
      }
      if (Object.keys(fields).length > 0) {
        throw Errors.validation(fields);
      }

      if (name.toLowerCase() !== current.name.toLowerCase()) {
        const dup = await db.query(
          'SELECT 1 FROM ukm WHERE lower(name) = lower($1) AND id <> $2',
          [name, ukmId]
        );
        if (dup.rowCount > 0) {
          throw Errors.validation({ name: 'Nama UKM sudah terdaftar' });
        }
      }

      const logoFile = req.files && req.files.logo && req.files.logo[0];
      const bannerFile = req.files && req.files.banner && req.files.banner[0];

      const logoUrl = logoFile
        ? `/uploads/public/ukm/${path.basename(logoFile.path)}`
        : current.logo_url;
      const bannerUrl = bannerFile
        ? `/uploads/public/ukm/${path.basename(bannerFile.path)}`
        : current.banner_url;

      await db.query(
        `UPDATE ukm
         SET name = $1,
             description = $2,
             contact = $3,
             logo_url = $4,
             banner_url = $5,
             is_verified = $6,
             updated_at = now()
         WHERE id = $7`,
        [name, description, contact, logoUrl, bannerUrl, isVerified, ukmId]
      );
      await removeUnusedPublicFiles([
        logoFile ? current.logo_url : null,
        bannerFile ? current.banner_url : null,
      ]);

      const updated = await fetchSingleUkm(req, ukmId, req.user.id);
      return sendData(res, updated);
    } catch (err) {
      cleanupUploadedFiles(uploaded);
      throw err;
    }
  })
);

/**
 * A4. GET /api/v1/admin/posts
 * Daftar postingan milik UKM yang dikelola (?ukm_id=...&category=...&page=1&limit=20).
 */
router.get(
  '/admin/posts',
  requireAuth,
  requireAnyAdmin,
  asyncHandler(async (req, res) => {
    const { page, limit, offset } = parsePagination(req.query, 20, 50);
    const ukmId =
      typeof req.query.ukm_id === 'string' && req.query.ukm_id.trim()
        ? req.query.ukm_id.trim()
        : null;
    const category =
      typeof req.query.category === 'string' && req.query.category.trim()
        ? req.query.category.trim()
        : null;

    if (category && !VALID_CATEGORIES.has(category)) {
      throw Errors.validation({ category: 'Kategori postingan tidak valid' });
    }
    if (ukmId) {
      if (!isUuid(ukmId)) {
        throw Errors.validation({ ukm_id: 'ID UKM tidak valid' });
      }
      const allowed = await canManageUkm(req.user, ukmId);
      if (!allowed) throw Errors.forbidden();
    }

    const whereParams = [];
    const conditions = [];

    if (!req.user.is_superadmin) {
      whereParams.push(req.user.id);
      conditions.push(
        `EXISTS (SELECT 1 FROM ukm_admins ua WHERE ua.ukm_id = p.ukm_id AND ua.user_id = $${whereParams.length})`
      );
    }
    if (ukmId) {
      whereParams.push(ukmId);
      conditions.push(`p.ukm_id = $${whereParams.length}`);
    }
    if (category) {
      whereParams.push(category);
      conditions.push(`p.category = $${whereParams.length}`);
    }

    const whereClause =
      conditions.length > 0 ? `WHERE ${conditions.join(' AND ')}` : '';

    const countRes = await db.query(
      `SELECT count(*)::int AS total FROM posts p ${whereClause}`,
      whereParams
    );
    const total = countRes.rows[0].total;

    const userIdx = whereParams.length + 1;
    const limitIdx = whereParams.length + 2;
    const offsetIdx = whereParams.length + 3;

    const listRes = await db.query(
      `SELECT
         p.id,
         p.ukm_id,
         p.category,
         p.badge,
         p.title,
         p.description,
         p.location,
         p.tags,
         p.banner_url,
         p.published_at,
         u.name AS ukm_name,
         u.logo_url AS ukm_logo_url,
         u.is_verified AS ukm_is_verified,
         (SELECT count(*)::int FROM post_likes pl WHERE pl.post_id = p.id) AS like_count,
         (SELECT count(*)::int FROM comments c WHERE c.post_id = p.id) AS comment_count,
         EXISTS (
           SELECT 1 FROM post_likes pl WHERE pl.post_id = p.id AND pl.user_id = $${userIdx}
         ) AS liked_by_me
       FROM posts p
       JOIN ukm u ON u.id = p.ukm_id
       ${whereClause}
       ORDER BY p.published_at DESC, p.created_at DESC
       LIMIT $${limitIdx} OFFSET $${offsetIdx}`,
      [...whereParams, req.user.id, limit, offset]
    );

    const oprecIds = listRes.rows
      .filter((r) => r.category === 'oprec')
      .map((r) => r.id);
    const oprecMap = await buildOprecMap(req, oprecIds, req.user.id);

    const items = listRes.rows.map((row) => ({
      id: row.id,
      category: row.category,
      badge: row.badge || null,
      ukm: {
        id: row.ukm_id,
        name: row.ukm_name,
        logo_url: buildPublicUrl(req, row.ukm_logo_url),
        is_verified: Boolean(row.ukm_is_verified),
      },
      title: row.title,
      description: row.description,
      location: row.location || null,
      tags: row.tags || [],
      banner_url: buildPublicUrl(req, row.banner_url),
      like_count: Number(row.like_count) || 0,
      comment_count: Number(row.comment_count) || 0,
      liked_by_me: Boolean(row.liked_by_me),
      published_at: row.published_at,
      oprec: row.category === 'oprec' ? oprecMap.get(row.id) || null : null,
    }));

    return sendList(res, items, { page, limit, total });
  })
);

/**
 * A5. POST /api/v1/admin/posts
 * Buat postingan baru (+ oprec_details & oprec_required_files bila oprec,
 * + notifikasi new_post ke seluruh follower UKM dalam 1 transaksi DB).
 */
router.post(
  '/admin/posts',
  requireAuth,
  requireAnyAdmin,
  uploadAdminPostFiles,
  asyncHandler(async (req, res) => {
    const uploaded = collectAdminFiles(req);
    try {
      const body = req.body || {};
      const ukmId = typeof body.ukm_id === 'string' ? body.ukm_id.trim() : '';
      const category =
        typeof body.category === 'string' ? body.category.trim() : '';
      const badge =
        typeof body.badge === 'string' && body.badge.trim()
          ? body.badge.trim()
          : null;
      const title = typeof body.title === 'string' ? body.title.trim() : '';
      const description =
        typeof body.description === 'string' ? body.description.trim() : '';
      const content =
        typeof body.content === 'string' ? body.content.trim() : '';
      const location =
        typeof body.location === 'string' && body.location.trim()
          ? body.location.trim()
          : null;

      if (!isUuid(ukmId)) {
        throw Errors.validation({ ukm_id: 'ID UKM tidak valid' });
      }

      const ukmRes = await db.query('SELECT id, name FROM ukm WHERE id = $1', [
        ukmId,
      ]);
      if (ukmRes.rowCount === 0) {
        throw Errors.notFound('UKM tidak ditemukan.');
      }

      const allowed = await canManageUkm(req.user, ukmId);
      if (!allowed) throw Errors.forbidden();

      const fields = {};
      if (!VALID_CATEGORIES.has(category)) {
        fields.category = 'Kategori postingan tidak valid';
      }
      if (!title || title.length > 200) {
        fields.title = 'Judul wajib diisi (maksimal 200 karakter)';
      }
      if (!description || description.length > 500) {
        fields.description = 'Ringkasan wajib diisi (maksimal 500 karakter)';
      }
      if (!content) {
        fields.content = 'Isi postingan wajib diisi';
      }
      if (badge && charLength(badge) > 50) {
        fields.badge = 'Badge maksimal 50 karakter';
      }
      if (location && charLength(location) > 150) {
        fields.location = 'Lokasi maksimal 150 karakter';
      }

      const tags = parseJsonArrayField(body.tags, 'tags', fields).map((t) =>
        String(t)
      );

      let publishedAt = new Date().toISOString();
      if (body.published_at) {
        const d = new Date(body.published_at);
        if (Number.isNaN(d.getTime())) {
          fields.published_at = 'Format waktu published_at tidak valid';
        } else {
          publishedAt = d.toISOString();
        }
      }

      let openAt = null;
      let closeAt = null;
      let requirements = [];
      let terms = [];
      let requiredFiles = [];

      if (category === 'oprec') {
        const dOpen = body.open_at ? new Date(body.open_at) : null;
        const dClose = body.close_at ? new Date(body.close_at) : null;

        if (!dOpen || Number.isNaN(dOpen.getTime())) {
          fields.open_at = 'Waktu buka oprec (open_at) wajib diisi dan valid';
        }
        if (!dClose || Number.isNaN(dClose.getTime())) {
          fields.close_at =
            'Waktu tutup oprec (close_at) wajib diisi dan valid';
        }
        if (
          dOpen &&
          dClose &&
          !Number.isNaN(dOpen.getTime()) &&
          !Number.isNaN(dClose.getTime())
        ) {
          if (dClose <= dOpen) {
            fields.close_at = 'Waktu tutup harus lebih besar dari waktu buka';
          } else {
            openAt = dOpen.toISOString();
            closeAt = dClose.toISOString();
          }
        }

        requirements = parseJsonArrayField(
          body.requirements,
          'requirements',
          fields
        ).map((s) => String(s));
        terms = parseJsonArrayField(body.terms, 'terms', fields).map((s) =>
          String(s)
        );

        const rawSlots = parseJsonArrayField(
          body.required_files,
          'required_files',
          fields
        );
        requiredFiles = rawSlots.map((slot, idx) => {
          const label =
            slot && typeof slot.label === 'string' ? slot.label.trim() : '';
          const accept =
            slot && typeof slot.accept === 'string' ? slot.accept.trim() : '';
          const isReq =
            slot && slot.is_required !== undefined
              ? Boolean(slot.is_required)
              : true;

          if (!label || label.length > 100) {
            fields[`required_files[${idx}].label`] = 'Label slot berkas wajib diisi';
          }
          if (!VALID_ACCEPTS.has(accept)) {
            fields[`required_files[${idx}].accept`] =
              'Jenis accept harus image, pdf, atau any';
          }
          return { label, accept, is_required: isReq, sort_order: idx };
        });
      }

      if (Object.keys(fields).length > 0) {
        throw Errors.validation(fields);
      }

      const bannerFile = req.files && req.files.banner && req.files.banner[0];
      const posterFile = req.files && req.files.poster && req.files.poster[0];
      const attachmentFiles = (req.files && req.files.attachments) || [];

      const bannerUrl = bannerFile
        ? `/uploads/public/posts/${path.basename(bannerFile.path)}`
        : null;
      const posterUrl = posterFile
        ? `/uploads/public/posts/${path.basename(posterFile.path)}`
        : null;

      const ukmName = ukmRes.rows[0].name;

      const createdPost = await db.withTransaction(async (client) => {
        const postIns = await client.query(
          `INSERT INTO posts
             (ukm_id, created_by, category, badge, title, description, content, location, tags, banner_url, published_at)
           VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11)
           RETURNING id`,
          [
            ukmId,
            req.user.id,
            category,
            badge,
            title,
            description,
            content,
            location,
            tags,
            bannerUrl,
            publishedAt,
          ]
        );
        const postId = postIns.rows[0].id;

        for (const att of attachmentFiles) {
          const attType = detectAttachmentType(att);
          const attUrl = `/uploads/public/attachments/${path.basename(att.path)}`;
          await client.query(
            `INSERT INTO post_attachments (post_id, type, name, url, size_bytes)
             VALUES ($1, $2, $3, $4, $5)`,
            [postId, attType, clampFileName(att.originalname), attUrl, att.size]
          );
        }

        if (category === 'oprec') {
          await client.query(
            `INSERT INTO oprec_details (post_id, open_at, close_at, poster_url, requirements, terms)
             VALUES ($1, $2, $3, $4, $5, $6)`,
            [postId, openAt, closeAt, posterUrl, requirements, terms]
          );

          for (const slot of requiredFiles) {
            await client.query(
              `INSERT INTO oprec_required_files (post_id, label, accept, is_required, sort_order)
               VALUES ($1, $2, $3, $4, $5)`,
              [
                postId,
                slot.label,
                slot.accept,
                slot.is_required,
                slot.sort_order,
              ]
            );
          }
        }

        // Kirim notifikasi new_post ke semua follower UKM dalam transaksi yang sama
        const notifTitle = `${ukmName} memposting kabar baru`.slice(0, 150);
        const notifBody = title.slice(0, 300);

        // created_at = waktu tayang (bila dijadwalkan), sehingga GET /notifications
        // baru mengembalikannya saat post muncul di feed. Tanpa penjadwal/cron.
        await client.query(
          `INSERT INTO notifications (user_id, type, title, body, ref_id, post_id, created_at)
           SELECT f.user_id, 'new_post', $2, $3, $4, $4, GREATEST(now(), $5::timestamptz)
           FROM follows f
           WHERE f.ukm_id = $1`,
          [ukmId, notifTitle, notifBody, postId, publishedAt]
        );

        return fetchPostDetail(req, postId, req.user.id, client, {
          includeUnpublished: true,
        });
      });

      return sendData(res, createdPost, 201);
    } catch (err) {
      cleanupUploadedFiles(uploaded);
      throw err;
    }
  })
);

/**
 * A6. PATCH /api/v1/admin/posts/:id
 * Ubah postingan (termasuk proteksi 409 SLOT_HAS_FILES pada slot berkas oprec).
 */
router.patch(
  '/admin/posts/:id',
  requireAuth,
  requireAnyAdmin,
  uploadAdminPostFiles,
  asyncHandler(async (req, res) => {
    const uploaded = collectAdminFiles(req);
    try {
      const postId = req.params.id;
      if (!isUuid(postId)) throw Errors.notFound();

      const curRes = await db.query('SELECT * FROM posts WHERE id = $1', [
        postId,
      ]);
      if (curRes.rowCount === 0) throw Errors.notFound();
      const current = curRes.rows[0];

      const allowed = await canManageUkm(req.user, current.ukm_id);
      if (!allowed) throw Errors.forbidden();

      const body = req.body || {};
      const fields = {};

      if (
        body.category !== undefined &&
        String(body.category).trim() !== current.category
      ) {
        fields.category = 'Kategori postingan tidak dapat diubah setelah dibuat';
      }

      const badge =
        body.badge !== undefined
          ? String(body.badge).trim() || null
          : current.badge;
      const title =
        body.title !== undefined ? String(body.title).trim() : current.title;
      const description =
        body.description !== undefined
          ? String(body.description).trim()
          : current.description;
      const content =
        body.content !== undefined
          ? String(body.content).trim()
          : current.content;
      const location =
        body.location !== undefined
          ? String(body.location).trim() || null
          : current.location;

      if (!title || title.length > 200) {
        fields.title = 'Judul wajib diisi (maksimal 200 karakter)';
      }
      if (!description || description.length > 500) {
        fields.description = 'Ringkasan wajib diisi (maksimal 500 karakter)';
      }
      if (!content) {
        fields.content = 'Isi postingan wajib diisi';
      }
      if (badge && charLength(badge) > 50) {
        fields.badge = 'Badge maksimal 50 karakter';
      }
      if (location && charLength(location) > 150) {
        fields.location = 'Lokasi maksimal 150 karakter';
      }

      const tags =
        body.tags !== undefined
          ? parseJsonArrayField(body.tags, 'tags', fields).map((t) => String(t))
          : current.tags;

      let publishedAt = current.published_at;
      if (body.published_at !== undefined && body.published_at !== '') {
        const d = new Date(body.published_at);
        if (Number.isNaN(d.getTime())) {
          fields.published_at = 'Format waktu published_at tidak valid';
        } else {
          publishedAt = d.toISOString();
        }
      }

      let oprecCurrent = null;
      let nextOpenAt = null;
      let nextCloseAt = null;
      let nextRequirements = null;
      let nextTerms = null;
      let parsedSlots = null;

      if (current.category === 'oprec') {
        const odRes = await db.query(
          'SELECT * FROM oprec_details WHERE post_id = $1',
          [postId]
        );
        oprecCurrent = odRes.rows[0];

        const dOpen =
          body.open_at !== undefined
            ? new Date(body.open_at)
            : new Date(oprecCurrent.open_at);
        const dClose =
          body.close_at !== undefined
            ? new Date(body.close_at)
            : new Date(oprecCurrent.close_at);

        if (Number.isNaN(dOpen.getTime())) {
          fields.open_at = 'Format open_at tidak valid';
        }
        if (Number.isNaN(dClose.getTime())) {
          fields.close_at = 'Format close_at tidak valid';
        }
        if (!Number.isNaN(dOpen.getTime()) && !Number.isNaN(dClose.getTime())) {
          if (dClose <= dOpen) {
            fields.close_at = 'Waktu tutup harus lebih besar dari waktu buka';
          } else {
            nextOpenAt = dOpen.toISOString();
            nextCloseAt = dClose.toISOString();
          }
        }

        nextRequirements =
          body.requirements !== undefined
            ? parseJsonArrayField(
                body.requirements,
                'requirements',
                fields
              ).map((s) => String(s))
            : oprecCurrent.requirements;

        nextTerms =
          body.terms !== undefined
            ? parseJsonArrayField(body.terms, 'terms', fields).map((s) =>
                String(s)
              )
            : oprecCurrent.terms;

        if (body.required_files !== undefined) {
          const rawSlots = parseJsonArrayField(
            body.required_files,
            'required_files',
            fields
          );
          parsedSlots = rawSlots.map((slot, idx) => {
            const id =
              slot && typeof slot.id === 'string' && slot.id.trim()
                ? slot.id.trim()
                : null;
            const label =
              slot && typeof slot.label === 'string' ? slot.label.trim() : '';
            const accept =
              slot && typeof slot.accept === 'string' ? slot.accept.trim() : '';
            const isReq =
              slot && slot.is_required !== undefined
                ? Boolean(slot.is_required)
                : true;

            if (id && !isUuid(id)) {
              fields[`required_files[${idx}].id`] = 'ID slot tidak valid';
            }
            if (!label || label.length > 100) {
              fields[`required_files[${idx}].label`] =
                'Label slot berkas wajib diisi';
            }
            if (!VALID_ACCEPTS.has(accept)) {
              fields[`required_files[${idx}].accept`] =
                'Jenis accept harus image, pdf, atau any';
            }
            return { id, label, accept, is_required: isReq, sort_order: idx };
          });
        }
      }

      if (Object.keys(fields).length > 0) {
        throw Errors.validation(fields);
      }

      const bannerFile = req.files && req.files.banner && req.files.banner[0];
      const posterFile = req.files && req.files.poster && req.files.poster[0];
      const attachmentFiles = (req.files && req.files.attachments) || [];

      const bannerUrl = bannerFile
        ? `/uploads/public/posts/${path.basename(bannerFile.path)}`
        : current.banner_url;

      const updatedPost = await db.withTransaction(async (client) => {
        await client.query(
          `UPDATE posts
           SET badge = $1,
               title = $2,
               description = $3,
               content = $4,
               location = $5,
               tags = $6,
               banner_url = $7,
               published_at = $8,
               updated_at = now()
           WHERE id = $9`,
          [
            badge,
            title,
            description,
            content,
            location,
            tags,
            bannerUrl,
            publishedAt,
            postId,
          ]
        );

        // Jadwal tayang diubah: notifikasi new_post yang BELUM terkirim
        // (created_at masih di masa depan) ikut pindah ke waktu tayang baru.
        await client.query(
          `UPDATE notifications
           SET created_at = GREATEST(now(), $2::timestamptz)
           WHERE post_id = $1 AND type = 'new_post' AND created_at > now()`,
          [postId, publishedAt]
        );

        for (const att of attachmentFiles) {
          const attType = detectAttachmentType(att);
          const attUrl = `/uploads/public/attachments/${path.basename(att.path)}`;
          await client.query(
            `INSERT INTO post_attachments (post_id, type, name, url, size_bytes)
             VALUES ($1, $2, $3, $4, $5)`,
            [postId, attType, clampFileName(att.originalname), attUrl, att.size]
          );
        }

        if (current.category === 'oprec' && oprecCurrent) {
          const posterUrl = posterFile
            ? `/uploads/public/posts/${path.basename(posterFile.path)}`
            : oprecCurrent.poster_url;

          await client.query(
            `UPDATE oprec_details
             SET open_at = $1,
                 close_at = $2,
                 poster_url = $3,
                 requirements = $4,
                 terms = $5
             WHERE post_id = $6`,
            [
              nextOpenAt,
              nextCloseAt,
              posterUrl,
              nextRequirements,
              nextTerms,
              postId,
            ]
          );

          if (parsedSlots !== null) {
            const existingSlotsRes = await client.query(
              `SELECT
                 s.id,
                 s.accept,
                 s.is_required,
                 EXISTS (
                   SELECT 1 FROM oprec_registration_files rf
                   WHERE rf.required_file_id = s.id
                 ) AS has_files
               FROM oprec_required_files s
               WHERE s.post_id = $1`,
              [postId]
            );
            const existingMap = new Map(
              existingSlotsRes.rows.map((r) => [r.id, r])
            );
            const keptIds = new Set();

            for (const slot of parsedSlots) {
              if (slot.id) {
                const prev = existingMap.get(slot.id);
                if (!prev) {
                  throw Errors.validation({
                    required_files: `Slot ${slot.id} tidak ditemukan pada oprec ini`,
                  });
                }
                // Kontrak A6: slot yang sudah punya berkas pendaftar hanya boleh
                // diubah label dan urutannya (accept & is_required dikunci).
                if (
                  prev.has_files &&
                  (prev.accept !== slot.accept ||
                    prev.is_required !== slot.is_required)
                ) {
                  throw Errors.slotHasFiles();
                }
                keptIds.add(slot.id);
                await client.query(
                  `UPDATE oprec_required_files
                   SET label = $1, accept = $2, is_required = $3, sort_order = $4
                   WHERE id = $5`,
                  [
                    slot.label,
                    slot.accept,
                    slot.is_required,
                    slot.sort_order,
                    slot.id,
                  ]
                );
              } else {
                await client.query(
                  `INSERT INTO oprec_required_files (post_id, label, accept, is_required, sort_order)
                   VALUES ($1, $2, $3, $4, $5)`,
                  [
                    postId,
                    slot.label,
                    slot.accept,
                    slot.is_required,
                    slot.sort_order,
                  ]
                );
              }
            }

            // Hapus slot lama yang tidak ada di daftar baru (tolak 409 jika sudah punya berkas pendaftar)
            for (const [oldId, oldRow] of existingMap.entries()) {
              if (!keptIds.has(oldId)) {
                if (oldRow.has_files) {
                  throw Errors.slotHasFiles();
                }
                await client.query(
                  'DELETE FROM oprec_required_files WHERE id = $1',
                  [oldId]
                );
              }
            }
          }
        }

        return fetchPostDetail(req, postId, req.user.id, client, {
          includeUnpublished: true,
        });
      });

      await removeUnusedPublicFiles([
        bannerFile ? current.banner_url : null,
        posterFile && oprecCurrent ? oprecCurrent.poster_url : null,
      ]);

      return sendData(res, updatedPost);
    } catch (err) {
      cleanupUploadedFiles(uploaded);
      throw err;
    }
  })
);

/**
 * A7. DELETE /api/v1/admin/posts/:id
 * Hapus postingan (tolak 409 HAS_REGISTRATIONS bila oprec sudah punya pendaftar).
 */
router.delete(
  '/admin/posts/:id',
  requireAuth,
  asyncHandler(async (req, res) => {
    const postId = req.params.id;
    if (!isUuid(postId)) throw Errors.notFound();

    const postRes = await db.query(
      'SELECT id, ukm_id, category FROM posts WHERE id = $1',
      [postId]
    );
    if (postRes.rowCount === 0) throw Errors.notFound();
    const post = postRes.rows[0];

    const allowed = await canManageUkm(req.user, post.ukm_id);
    if (!allowed) throw Errors.forbidden();

    if (post.category === 'oprec') {
      const regCheck = await db.query(
        'SELECT 1 FROM oprec_registrations WHERE post_id = $1 LIMIT 1',
        [postId]
      );
      if (regCheck.rowCount > 0) {
        throw Errors.hasRegistrations();
      }
    }

    const filesRes = await db.query(
      `SELECT p.banner_url AS url FROM posts p WHERE p.id = $1
       UNION ALL
       SELECT d.poster_url FROM oprec_details d WHERE d.post_id = $1
       UNION ALL
       SELECT a.url FROM post_attachments a WHERE a.post_id = $1`,
      [postId]
    );

    await db.query('DELETE FROM posts WHERE id = $1', [postId]);
    await removeUnusedPublicFiles(filesRes.rows.map((r) => r.url));
    return res.status(204).send();
  })
);

/**
 * A8. DELETE /api/v1/admin/posts/:id/attachments/:attachment_id
 * Hapus satu lampiran postingan.
 */
router.delete(
  '/admin/posts/:id/attachments/:attachment_id',
  requireAuth,
  asyncHandler(async (req, res) => {
    const { id: postId, attachment_id: attId } = req.params;
    if (!isUuid(postId) || !isUuid(attId)) throw Errors.notFound();

    const postRes = await db.query('SELECT ukm_id FROM posts WHERE id = $1', [
      postId,
    ]);
    if (postRes.rowCount === 0) throw Errors.notFound();

    const allowed = await canManageUkm(req.user, postRes.rows[0].ukm_id);
    if (!allowed) throw Errors.forbidden();

    const delRes = await db.query(
      'DELETE FROM post_attachments WHERE id = $1 AND post_id = $2 RETURNING url',
      [attId, postId]
    );
    if (delRes.rowCount === 0) throw Errors.notFound();
    await removeUnusedPublicFiles([delRes.rows[0].url]);

    return res.status(204).send();
  })
);

/**
 * A9. DELETE /api/v1/admin/comments/:id
 * Moderasi: hapus komentar di postingan milik UKM yang dikelola.
 */
router.delete(
  '/admin/comments/:id',
  requireAuth,
  asyncHandler(async (req, res) => {
    const commentId = req.params.id;
    if (!isUuid(commentId)) throw Errors.notFound();

    const comRes = await db.query(
      `SELECT c.id, p.ukm_id
       FROM comments c
       JOIN posts p ON p.id = c.post_id
       WHERE c.id = $1`,
      [commentId]
    );
    if (comRes.rowCount === 0) throw Errors.notFound();

    const allowed = await canManageUkm(req.user, comRes.rows[0].ukm_id);
    if (!allowed) throw Errors.forbidden();

    await db.query('DELETE FROM comments WHERE id = $1', [commentId]);
    return res.status(204).send();
  })
);

/**
 * A10. GET /api/v1/admin/comment-reports
 * Daftar laporan komentar (?resolved=false|true&ukm_id=...&page=1&limit=20).
 */
router.get(
  '/admin/comment-reports',
  requireAuth,
  requireAnyAdmin,
  asyncHandler(async (req, res) => {
    const { page, limit, offset } = parsePagination(req.query, 20, 50);
    const resolved = req.query.resolved === 'true';
    const ukmId =
      typeof req.query.ukm_id === 'string' && req.query.ukm_id.trim()
        ? req.query.ukm_id.trim()
        : null;

    if (ukmId) {
      if (!isUuid(ukmId)) {
        throw Errors.validation({ ukm_id: 'ID UKM tidak valid' });
      }
      const allowed = await canManageUkm(req.user, ukmId);
      if (!allowed) throw Errors.forbidden();
    }

    const whereParams = [];
    const conditions = [
      resolved ? 'cr.resolved_at IS NOT NULL' : 'cr.resolved_at IS NULL',
    ];

    if (!req.user.is_superadmin) {
      whereParams.push(req.user.id);
      conditions.push(
        `EXISTS (SELECT 1 FROM ukm_admins ua WHERE ua.ukm_id = p.ukm_id AND ua.user_id = $${whereParams.length})`
      );
    }
    if (ukmId) {
      whereParams.push(ukmId);
      conditions.push(`p.ukm_id = $${whereParams.length}`);
    }

    const whereClause = `WHERE ${conditions.join(' AND ')}`;

    const countRes = await db.query(
      `SELECT count(*)::int AS total
       FROM comment_reports cr
       JOIN comments c ON c.id = cr.comment_id
       JOIN posts p ON p.id = c.post_id
       ${whereClause}`,
      whereParams
    );
    const total = countRes.rows[0].total;

    const listRes = await db.query(
      `SELECT
         cr.id,
         cr.reason,
         cr.resolved_at,
         cr.created_at,
         c.id AS comment_id,
         c.content AS comment_content,
         cu.nama AS comment_author_nama,
         p.id AS post_id,
         p.title AS post_title,
         p.ukm_id,
         uk.name AS ukm_name,
         ru.id AS reporter_id,
         ru.nama AS reporter_nama
       FROM comment_reports cr
       JOIN comments c ON c.id = cr.comment_id
       JOIN users cu ON cu.id = c.user_id
       JOIN posts p ON p.id = c.post_id
       JOIN ukm uk ON uk.id = p.ukm_id
       JOIN users ru ON ru.id = cr.reporter_id
       ${whereClause}
       ORDER BY cr.created_at DESC
       LIMIT $${whereParams.length + 1} OFFSET $${whereParams.length + 2}`,
      [...whereParams, limit, offset]
    );

    const items = listRes.rows.map((r) => ({
      id: r.id,
      reason: r.reason,
      resolved: Boolean(r.resolved_at),
      resolved_at: r.resolved_at || null,
      created_at: r.created_at,
      comment: {
        id: r.comment_id,
        content: r.comment_content,
        author_name: r.comment_author_nama,
      },
      post: {
        id: r.post_id,
        title: r.post_title,
        ukm_id: r.ukm_id,
        ukm_name: r.ukm_name,
      },
      reporter: {
        id: r.reporter_id,
        nama: r.reporter_nama,
      },
    }));

    return sendList(res, items, { page, limit, total });
  })
);

/**
 * A11. PATCH /api/v1/admin/comment-reports/:id
 * Tandai laporan komentar sebagai selesai (resolved: true).
 */
router.patch(
  '/admin/comment-reports/:id',
  requireAuth,
  asyncHandler(async (req, res) => {
    const reportId = req.params.id;
    if (!isUuid(reportId)) throw Errors.notFound();

    const repRes = await db.query(
      `SELECT cr.id, p.ukm_id
       FROM comment_reports cr
       JOIN comments c ON c.id = cr.comment_id
       JOIN posts p ON p.id = c.post_id
       WHERE cr.id = $1`,
      [reportId]
    );
    if (repRes.rowCount === 0) throw Errors.notFound();

    const allowed = await canManageUkm(req.user, repRes.rows[0].ukm_id);
    if (!allowed) throw Errors.forbidden();

    const resolved =
      req.body && req.body.resolved !== undefined
        ? Boolean(req.body.resolved)
        : true;

    const upd = await db.query(
      `UPDATE comment_reports
       SET resolved_at = CASE WHEN $1::boolean THEN COALESCE(resolved_at, now()) ELSE NULL END
       WHERE id = $2
       RETURNING id, comment_id, reporter_id, reason, resolved_at, created_at`,
      [resolved, reportId]
    );

    return sendData(res, {
      ...upd.rows[0],
      resolved: Boolean(upd.rows[0].resolved_at),
    });
  })
);

/**
 * A12. GET /api/v1/admin/oprec/:post_id/registrations
 * Daftar pendaftar pada satu postingan oprec (?status=...&page=1&limit=20).
 */
router.get(
  '/admin/oprec/:post_id/registrations',
  requireAuth,
  asyncHandler(async (req, res) => {
    const postId = req.params.post_id;
    if (!isUuid(postId)) throw Errors.notFound();

    const postRes = await db.query(
      "SELECT id, ukm_id FROM posts WHERE id = $1 AND category = 'oprec'",
      [postId]
    );
    if (postRes.rowCount === 0) throw Errors.notFound();

    const allowed = await canManageUkm(req.user, postRes.rows[0].ukm_id);
    if (!allowed) throw Errors.forbidden();

    const { page, limit, offset } = parsePagination(req.query, 20, 50);
    const status =
      typeof req.query.status === 'string' && req.query.status.trim()
        ? req.query.status.trim()
        : null;

    if (status && !STATUS_LABELS[status]) {
      throw Errors.validation({ status: 'Status pendaftaran tidak valid' });
    }

    const whereParams = [postId];
    const conditions = ['post_id = $1'];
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
        includeUser: true,
        isAdminView: true,
      });
      items.push(full);
    }

    return sendList(res, items, { page, limit, total });
  })
);

/**
 * A13. GET /api/v1/admin/registrations/:id
 * Detail lengkap satu pendaftaran oprec beserta user, post, dan history.
 */
router.get(
  '/admin/registrations/:id',
  requireAuth,
  asyncHandler(async (req, res) => {
    const regId = req.params.id;
    if (!isUuid(regId)) throw Errors.notFound();

    const regCheck = await db.query(
      `SELECT r.id, p.ukm_id
       FROM oprec_registrations r
       JOIN posts p ON p.id = r.post_id
       WHERE r.id = $1`,
      [regId]
    );
    if (regCheck.rowCount === 0) throw Errors.notFound();

    const allowed = await canManageUkm(req.user, regCheck.rows[0].ukm_id);
    if (!allowed) throw Errors.forbidden();

    const full = await fetchRegistrationObject(req, regId, {
      includeUser: true,
      includePost: true,
      includeHistory: true,
      isAdminView: true,
    });
    return sendData(res, full);
  })
);

/**
 * A14. GET /api/v1/admin/registrations/:id/files/:file_id
 * Unduh satu berkas pendaftar oprec oleh pengurus UKM terkait.
 */
router.get(
  '/admin/registrations/:id/files/:file_id',
  requireAuth,
  asyncHandler(async (req, res) => {
    const { id: regId, file_id: fileId } = req.params;
    if (!isUuid(regId) || !isUuid(fileId)) throw Errors.notFound();

    const regCheck = await db.query(
      `SELECT r.id, p.ukm_id
       FROM oprec_registrations r
       JOIN posts p ON p.id = r.post_id
       WHERE r.id = $1`,
      [regId]
    );
    if (regCheck.rowCount === 0) throw Errors.notFound();

    const allowed = await canManageUkm(req.user, regCheck.rows[0].ukm_id);
    if (!allowed) throw Errors.forbidden();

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

/**
 * A15. PATCH /api/v1/admin/registrations/:id/status
 * Ubah status seleksi pendaftaran + tambah oprec_status_history + buat notifikasi
 * registration_status dalam satu transaksi database.
 */
router.patch(
  '/admin/registrations/:id/status',
  requireAuth,
  asyncHandler(async (req, res) => {
    const regId = req.params.id;
    if (!isUuid(regId)) throw Errors.notFound();

    const regRes = await db.query(
      `SELECT r.id, r.user_id, r.post_id, r.status, p.ukm_id, uk.name AS ukm_name
       FROM oprec_registrations r
       JOIN posts p ON p.id = r.post_id
       JOIN ukm uk ON uk.id = p.ukm_id
       WHERE r.id = $1`,
      [regId]
    );
    if (regRes.rowCount === 0) throw Errors.notFound();
    const regRow = regRes.rows[0];

    const allowed = await canManageUkm(req.user, regRow.ukm_id);
    if (!allowed) throw Errors.forbidden();

    const body = req.body || {};
    const nextStatus =
      typeof body.status === 'string' ? body.status.trim() : '';
    const note =
      typeof body.note === 'string' && body.note.trim()
        ? body.note.trim()
        : null;

    if (!STATUS_LABELS[nextStatus]) {
      throw Errors.validation({ status: 'Status tujuan tidak valid' });
    }

    const allowedSet = ALLOWED_STATUS_TRANSITIONS[regRow.status];
    if (!allowedSet || !allowedSet.has(nextStatus)) {
      throw Errors.invalidTransition();
    }

    const updatedObj = await db.withTransaction(async (client) => {
      // Syarat status lama diulang di UPDATE: bila mahasiswa membatalkan atau
      // admin lain mengubah status di sela pengecekan, tidak ada baris berubah.
      const upd = await client.query(
        `UPDATE oprec_registrations
         SET status = $1, updated_at = now()
         WHERE id = $2 AND status = $3`,
        [nextStatus, regId, regRow.status]
      );
      if (upd.rowCount === 0) {
        throw Errors.invalidTransition();
      }

      await client.query(
        `INSERT INTO oprec_status_history
           (registration_id, from_status, to_status, note, changed_by)
         VALUES ($1, $2, $3, $4, 'admin')`,
        [regId, regRow.status, nextStatus, note]
      );

      const statusLabel = STATUS_LABELS[nextStatus];
      const notifBodyRaw = note
        ? `Pendaftaranmu di ${regRow.ukm_name} kini: ${statusLabel}. ${note}`
        : `Pendaftaranmu di ${regRow.ukm_name} kini: ${statusLabel}.`;

      await client.query(
        `INSERT INTO notifications (user_id, type, title, body, ref_id, post_id)
         VALUES ($1, 'registration_status', 'Status pendaftaran berubah', $2, $3, $4)`,
        [regRow.user_id, notifBodyRaw.slice(0, 300), regId, regRow.post_id]
      );

      return fetchRegistrationObject(
        req,
        regId,
        { includeHistory: true, includePost: true, includeUser: true, isAdminView: true },
        client
      );
    });

    return sendData(res, updatedObj);
  })
);

module.exports = {
  adminRouter: router,
};
