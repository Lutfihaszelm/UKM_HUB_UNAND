const express = require('express');
const db = require('../../config/db');
const { Errors } = require('../../utils/errors');
const {
  asyncHandler,
  sendData,
  sendList,
  parsePagination,
  buildPublicUrl,
  isUuid,
} = require('../../utils/response');
const { requireAuth } = require('../../middlewares/auth.middleware');

const router = express.Router();

/**
 * Memetakan baris query UKM ke Objek UKM sesuai docs/api-contract.md.
 */
function formatUkmRow(req, row) {
  return {
    id: row.id,
    name: row.name,
    description: row.description,
    contact: row.contact || null,
    logo_url: buildPublicUrl(req, row.logo_url),
    banner_url: buildPublicUrl(req, row.banner_url),
    is_verified: Boolean(row.is_verified),
    follower_count: Number(row.follower_count) || 0,
    followed_by_me: Boolean(row.followed_by_me),
    has_open_oprec: Boolean(row.has_open_oprec),
  };
}

/**
 * Mengambil satu Objek UKM berdasarkan ID (dipakai GET /ukm/:id & endpoint admin).
 */
async function fetchSingleUkm(req, ukmId, userId, client = db) {
  if (!isUuid(ukmId)) {
    throw Errors.notFound();
  }

  const res = await client.query(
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
         SELECT 1 FROM follows f WHERE f.ukm_id = u.id AND f.user_id = $2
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
     WHERE u.id = $1`,
    [ukmId, userId]
  );

  if (res.rowCount === 0) {
    throw Errors.notFound();
  }

  return formatUkmRow(req, res.rows[0]);
}

/**
 * 4. GET /api/v1/ukm
 * Daftar dan pencarian UKM (?q=..., ?followed=true, ?page=1&limit=20).
 */
router.get(
  '/ukm',
  requireAuth,
  asyncHandler(async (req, res) => {
    const { page, limit, offset } = parsePagination(req.query, 20, 50);
    const q = typeof req.query.q === 'string' ? req.query.q.trim() : '';
    const onlyFollowed = req.query.followed === 'true';

    const whereParams = [];
    const conditions = [];

    if (onlyFollowed) {
      whereParams.push(req.user.id);
      const idx = whereParams.length;
      conditions.push(
        `EXISTS (SELECT 1 FROM follows f WHERE f.ukm_id = u.id AND f.user_id = $${idx})`
      );
    }

    if (q) {
      whereParams.push(`%${q}%`);
      const idx = whereParams.length;
      conditions.push(`(u.name ILIKE $${idx} OR u.description ILIKE $${idx})`);
    }

    const whereClause =
      conditions.length > 0 ? `WHERE ${conditions.join(' AND ')}` : '';

    const countRes = await db.query(
      `SELECT count(*)::int AS total FROM ukm u ${whereClause}`,
      whereParams
    );
    const total = countRes.rows[0].total;

    const dataParams = [...whereParams, req.user.id, limit, offset];
    const userIdx = whereParams.length + 1;
    const limitIdx = whereParams.length + 2;
    const offsetIdx = whereParams.length + 3;

    // Urutan tampil awal menonjolkan AIESEC, Neo Telemetri, & MAPALA sesuai desain Figma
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
       ORDER BY
         CASE
           WHEN u.name = 'AIESEC' THEN 1
           WHEN u.name = 'Neo Telemetri' THEN 2
           WHEN u.name = 'MAPALA UNAND' THEN 3
           ELSE 4
         END ASC,
         u.created_at ASC,
         u.name ASC
       LIMIT $${limitIdx} OFFSET $${offsetIdx}`,
      dataParams
    );

    const items = listRes.rows.map((row) => formatUkmRow(req, row));
    return sendList(res, items, { page, limit, total });
  })
);

/**
 * 5. GET /api/v1/ukm/:id
 * Detail profil satu UKM.
 */
router.get(
  '/ukm/:id',
  requireAuth,
  asyncHandler(async (req, res) => {
    const ukm = await fetchSingleUkm(req, req.params.id, req.user.id);
    return sendData(res, ukm);
  })
);

/**
 * 6. PUT /api/v1/ukm/:id/follow
 * Mengikuti UKM (Idempoten: tetap 200 bila dipanggil berulang).
 */
router.put(
  '/ukm/:id/follow',
  requireAuth,
  asyncHandler(async (req, res) => {
    const ukmId = req.params.id;
    if (!isUuid(ukmId)) throw Errors.notFound();

    const exists = await db.query('SELECT 1 FROM ukm WHERE id = $1', [ukmId]);
    if (exists.rowCount === 0) throw Errors.notFound();

    await db.query(
      `INSERT INTO follows (user_id, ukm_id)
       VALUES ($1, $2)
       ON CONFLICT (user_id, ukm_id) DO NOTHING`,
      [req.user.id, ukmId]
    );

    const countRes = await db.query(
      'SELECT count(*)::int AS follower_count FROM follows WHERE ukm_id = $1',
      [ukmId]
    );

    return sendData(res, {
      followed: true,
      follower_count: countRes.rows[0].follower_count,
    });
  })
);

/**
 * 7. DELETE /api/v1/ukm/:id/follow
 * Berhenti mengikuti UKM (Idempoten: tetap 200 bila dipanggil berulang).
 */
router.delete(
  '/ukm/:id/follow',
  requireAuth,
  asyncHandler(async (req, res) => {
    const ukmId = req.params.id;
    if (!isUuid(ukmId)) throw Errors.notFound();

    const exists = await db.query('SELECT 1 FROM ukm WHERE id = $1', [ukmId]);
    if (exists.rowCount === 0) throw Errors.notFound();

    await db.query('DELETE FROM follows WHERE user_id = $1 AND ukm_id = $2', [
      req.user.id,
      ukmId,
    ]);

    const countRes = await db.query(
      'SELECT count(*)::int AS follower_count FROM follows WHERE ukm_id = $1',
      [ukmId]
    );

    return sendData(res, {
      followed: false,
      follower_count: countRes.rows[0].follower_count,
    });
  })
);

module.exports = {
  ukmRouter: router,
  formatUkmRow,
  fetchSingleUkm,
};
