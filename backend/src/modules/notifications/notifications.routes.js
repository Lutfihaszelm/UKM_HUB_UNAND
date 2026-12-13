const express = require('express');
const db = require('../../config/db');
const { Errors } = require('../../utils/errors');
const {
  asyncHandler,
  sendData,
  sendList,
  parsePagination,
  isUuid,
} = require('../../utils/response');
const { requireAuth } = require('../../middlewares/auth.middleware');

const router = express.Router();

const VALID_NOTIFICATION_TYPES = new Set([
  'new_post',
  'comment_reply',
  'registration_status',
]);

function formatNotificationRow(row) {
  return {
    id: row.id,
    type: row.type,
    title: row.title,
    body: row.body,
    ref_id: row.ref_id || null,
    post_id: row.post_id || null,
    is_read: Boolean(row.is_read),
    created_at: row.created_at,
  };
}

/**
 * 27. GET /api/v1/notifications
 * Daftar & polling notifikasi tiap 30 detik (?since=...&unread=true&type=...&page=1&limit=20).
 * Mengembalikan meta.unread_count dan meta.server_time dari jam PostgreSQL.
 */
router.get(
  '/notifications',
  requireAuth,
  asyncHandler(async (req, res) => {
    const { page, limit, offset } = parsePagination(req.query, 20, 50);
    const rawSince =
      typeof req.query.since === 'string' ? req.query.since.trim() : '';
    const unreadOnly = req.query.unread === 'true';
    const type =
      typeof req.query.type === 'string' && req.query.type.trim()
        ? req.query.type.trim()
        : null;

    const fields = {};
    let sinceDate = null;
    if (rawSince) {
      const parsed = new Date(rawSince);
      if (Number.isNaN(parsed.getTime())) {
        fields.since = 'Format waktu since harus ISO 8601 yang valid';
      } else {
        sinceDate = parsed.toISOString();
      }
    }

    if (type && !VALID_NOTIFICATION_TYPES.has(type)) {
      fields.type = 'Tipe notifikasi tidak valid';
    }

    if (Object.keys(fields).length > 0) {
      throw Errors.validation(fields);
    }

    const params = [req.user.id];
    // Notifikasi new_post untuk post terjadwal disimpan dengan created_at = waktu
    // tayang, jadi baru "terkirim" (terlihat saat polling) ketika waktunya tiba.
    const conditions = ['n.user_id = $1', 'n.created_at <= now()'];

    if (sinceDate) {
      params.push(sinceDate);
      conditions.push(`n.created_at > $${params.length}`);
    }

    if (unreadOnly) {
      conditions.push('n.is_read = false');
    }

    if (type) {
      params.push(type);
      conditions.push(`n.type = $${params.length}`);
    }

    const whereClause = `WHERE ${conditions.join(' AND ')}`;

    // Ambil server_time dan unread_count langsung dari PostgreSQL agar bebas selisih jam HP
    const metaRes = await db.query(
      `SELECT
         now() AS server_time,
         (SELECT count(*)::int FROM notifications
          WHERE user_id = $1 AND is_read = false AND created_at <= now()) AS unread_count`,
      [req.user.id]
    );
    const { server_time, unread_count } = metaRes.rows[0];

    const countRes = await db.query(
      `SELECT count(*)::int AS total FROM notifications n ${whereClause}`,
      params
    );
    const total = countRes.rows[0].total;

    const dataParams = [...params, limit, offset];
    const limitIdx = params.length + 1;
    const offsetIdx = params.length + 2;

    const listRes = await db.query(
      `SELECT id, type, title, body, ref_id, post_id, is_read, created_at
       FROM notifications n
       ${whereClause}
       ORDER BY n.created_at DESC
       LIMIT $${limitIdx} OFFSET $${offsetIdx}`,
      dataParams
    );

    const items = listRes.rows.map(formatNotificationRow);

    return sendList(res, items, {
      page,
      limit,
      total,
      unread_count,
      server_time,
    });
  })
);

/**
 * 28. PATCH /api/v1/notifications/:id/read
 * Tandai satu notifikasi milik sendiri sebagai sudah dibaca (idempoten).
 */
router.patch(
  '/notifications/:id/read',
  requireAuth,
  asyncHandler(async (req, res) => {
    const notifId = req.params.id;
    if (!isUuid(notifId)) throw Errors.notFound();

    const checkRes = await db.query(
      'SELECT user_id FROM notifications WHERE id = $1',
      [notifId]
    );
    if (checkRes.rowCount === 0) {
      throw Errors.notFound();
    }
    if (checkRes.rows[0].user_id !== req.user.id) {
      throw Errors.forbidden();
    }

    const updatedRes = await db.query(
      `UPDATE notifications
       SET is_read = true
       WHERE id = $1
       RETURNING id, type, title, body, ref_id, post_id, is_read, created_at`,
      [notifId]
    );

    return sendData(res, formatNotificationRow(updatedRes.rows[0]));
  })
);

/**
 * 29. POST /api/v1/notifications/read-all
 * Tandai semua notifikasi milik pengguna sebagai sudah dibaca.
 */
router.post(
  '/notifications/read-all',
  requireAuth,
  asyncHandler(async (req, res) => {
    const result = await db.query(
      `UPDATE notifications
       SET is_read = true
       WHERE user_id = $1 AND is_read = false AND created_at <= now()`,
      [req.user.id]
    );

    return sendData(res, { updated: result.rowCount });
  })
);

/**
 * 30. POST /api/v1/devices
 * Daftarkan FID perangkat. FID yang pindah akun ikut dipindahkan.
 */
router.post(
  '/devices',
  requireAuth,
  asyncHandler(async (req, res) => {
    const fid = typeof req.body?.fid === 'string' ? req.body.fid.trim() : '';
    if (!fid || fid.length > 200) {
      throw Errors.validation({ fid: 'fid wajib diisi (maksimal 200 karakter)' });
    }
    await db.query(
      `INSERT INTO device_tokens (user_id, fid) VALUES ($1, $2)
       ON CONFLICT (fid) DO UPDATE SET user_id = $1, updated_at = now()`,
      [req.user.id, fid]
    );
    return sendData(res, { registered: true });
  })
);

/**
 * 31. DELETE /api/v1/devices/:fid
 * Hapus FID milik sendiri (dipanggil saat logout).
 */
router.delete(
  '/devices/:fid',
  requireAuth,
  asyncHandler(async (req, res) => {
    await db.query('DELETE FROM device_tokens WHERE fid = $1 AND user_id = $2', [
      req.params.fid,
      req.user.id,
    ]);
    return res.status(204).end();
  })
);

module.exports = {
  notificationsRouter: router,
  formatNotificationRow,
};
