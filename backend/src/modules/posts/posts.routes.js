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

const VALID_CATEGORIES = new Set([
  'event',
  'lomba',
  'prestasi',
  'oprec',
  'pengumuman',
]);
const VALID_SCOPES = new Set(['all', 'following']);

/**
 * Mengambil metadata oprec lengkap untuk sekumpulan postIds berkategori 'oprec'.
 */
async function buildOprecMap(req, oprecPostIds, userId, client = db) {
  const map = new Map();
  if (!oprecPostIds || oprecPostIds.length === 0) return map;

  const detailsRes = await client.query(
    `SELECT
       d.post_id,
       d.open_at,
       d.close_at,
       d.poster_url,
       d.requirements,
       d.terms,
       (now() > d.close_at) AS is_closed
     FROM oprec_details d
     WHERE d.post_id = ANY($1::uuid[])`,
    [oprecPostIds]
  );

  const slotsRes = await client.query(
    `SELECT id, post_id, label, accept, is_required
     FROM oprec_required_files
     WHERE post_id = ANY($1::uuid[])
     ORDER BY sort_order ASC, id ASC`,
    [oprecPostIds]
  );

  const myRegsRes = userId
    ? await client.query(
        `SELECT id, post_id, status
         FROM oprec_registrations
         WHERE post_id = ANY($1::uuid[])
           AND user_id = $2
           AND status <> 'dibatalkan'`,
        [oprecPostIds, userId]
      )
    : { rows: [] };

  const slotsByPost = new Map();
  for (const s of slotsRes.rows) {
    if (!slotsByPost.has(s.post_id)) slotsByPost.set(s.post_id, []);
    slotsByPost.get(s.post_id).push({
      id: s.id,
      label: s.label,
      accept: s.accept,
      is_required: Boolean(s.is_required),
    });
  }

  const regByPost = new Map();
  for (const r of myRegsRes.rows) {
    regByPost.set(r.post_id, { id: r.id, status: r.status });
  }

  for (const d of detailsRes.rows) {
    map.set(d.post_id, {
      open_at: d.open_at,
      close_at: d.close_at,
      poster_url: buildPublicUrl(req, d.poster_url),
      requirements: d.requirements || [],
      terms: d.terms || [],
      required_files: slotsByPost.get(d.post_id) || [],
      is_closed: Boolean(d.is_closed),
      my_registration: regByPost.get(d.post_id) || null,
    });
  }

  return map;
}

/**
 * Memformat baris SQL menjadi Objek Post (bentuk daftar / detail).
 */
function formatPostRow(req, row, oprecObj = null, attachments = null) {
  const base = {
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
    oprec: row.category === 'oprec' ? oprecObj : null,
  };

  if (attachments !== null) {
    base.content = row.content;
    base.attachments = attachments;
  }

  return base;
}

/**
 * Mengambil satu Objek Post Detail lengkap (dipakai GET /posts/:id & admin A5/A6).
 * Post terjadwal (published_at di masa depan) dianggap belum ada bagi mahasiswa;
 * endpoint admin memakai includeUnpublished agar tetap bisa melihatnya.
 */
async function fetchPostDetail(
  req,
  postId,
  userId,
  client = db,
  { includeUnpublished = false } = {}
) {
  if (!isUuid(postId)) {
    throw Errors.notFound();
  }

  const postRes = await client.query(
    `SELECT
       p.id,
       p.ukm_id,
       p.category,
       p.badge,
       p.title,
       p.description,
       p.content,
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
         SELECT 1 FROM post_likes pl WHERE pl.post_id = p.id AND pl.user_id = $2
       ) AS liked_by_me
     FROM posts p
     JOIN ukm u ON u.id = p.ukm_id
     WHERE p.id = $1
       AND ($3::boolean OR p.published_at <= now())`,
    [postId, userId, includeUnpublished]
  );

  if (postRes.rowCount === 0) {
    throw Errors.notFound();
  }

  const row = postRes.rows[0];

  const attRes = await client.query(
    `SELECT id, type, name, size_bytes, url
     FROM post_attachments
     WHERE post_id = $1
     ORDER BY created_at ASC`,
    [postId]
  );

  const attachments = attRes.rows.map((a) => ({
    id: a.id,
    type: a.type,
    name: a.name,
    size_bytes: Number(a.size_bytes) || 0,
    url: buildPublicUrl(req, a.url),
  }));

  let oprecObj = null;
  if (row.category === 'oprec') {
    const oprecMap = await buildOprecMap(req, [row.id], userId, client);
    oprecObj = oprecMap.get(row.id) || null;
  }

  return formatPostRow(req, row, oprecObj, attachments);
}

/**
 * 8. GET /api/v1/posts
 * Feed postingan (?scope=all|following&category=...&ukm_id=...&q=...&page=1&limit=20).
 */
router.get(
  '/posts',
  requireAuth,
  asyncHandler(async (req, res) => {
    const { page, limit, offset } = parsePagination(req.query, 20, 50);
    const scope =
      typeof req.query.scope === 'string' && req.query.scope.trim()
        ? req.query.scope.trim()
        : 'all';
    const category =
      typeof req.query.category === 'string' && req.query.category.trim()
        ? req.query.category.trim()
        : null;
    const ukmId =
      typeof req.query.ukm_id === 'string' && req.query.ukm_id.trim()
        ? req.query.ukm_id.trim()
        : null;
    const q = typeof req.query.q === 'string' ? req.query.q.trim() : '';

    const fields = {};
    if (!VALID_SCOPES.has(scope)) {
      fields.scope = 'Scope harus bernilai all atau following';
    }
    if (category && !VALID_CATEGORIES.has(category)) {
      fields.category = 'Kategori postingan tidak valid';
    }
    if (ukmId && !isUuid(ukmId)) {
      fields.ukm_id = 'ID UKM tidak valid';
    }
    if (Object.keys(fields).length > 0) {
      throw Errors.validation(fields);
    }

    const whereParams = [];
    // Post terjadwal baru tampil di feed saat waktu tayangnya tiba.
    const conditions = ['p.published_at <= now()'];

    if (scope === 'following') {
      whereParams.push(req.user.id);
      const idx = whereParams.length;
      conditions.push(
        `EXISTS (SELECT 1 FROM follows f WHERE f.ukm_id = p.ukm_id AND f.user_id = $${idx})`
      );
    }

    if (category) {
      whereParams.push(category);
      conditions.push(`p.category = $${whereParams.length}`);
    }

    if (ukmId) {
      whereParams.push(ukmId);
      conditions.push(`p.ukm_id = $${whereParams.length}`);
    }

    if (q) {
      whereParams.push(`%${q}%`);
      const idx = whereParams.length;
      conditions.push(
        `(p.title ILIKE $${idx}
          OR p.description ILIKE $${idx}
          OR p.content ILIKE $${idx}
          OR u.name ILIKE $${idx}
          OR EXISTS (SELECT 1 FROM unnest(p.tags) t WHERE t ILIKE $${idx}))`
      );
    }

    const whereClause = `WHERE ${conditions.join(' AND ')}`;

    const countRes = await db.query(
      `SELECT count(*)::int AS total
       FROM posts p
       JOIN ukm u ON u.id = p.ukm_id
       ${whereClause}`,
      whereParams
    );
    const total = countRes.rows[0].total;

    const dataParams = [...whereParams, req.user.id, limit, offset];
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
      dataParams
    );

    const oprecPostIds = listRes.rows
      .filter((r) => r.category === 'oprec')
      .map((r) => r.id);
    const oprecMap = await buildOprecMap(req, oprecPostIds, req.user.id);

    const items = listRes.rows.map((row) =>
      formatPostRow(req, row, oprecMap.get(row.id) || null, null)
    );

    return sendList(res, items, { page, limit, total });
  })
);

/**
 * 9. GET /api/v1/posts/:id
 * Detail satu postingan beserta content, attachments, dan oprec (bila kategori oprec).
 */
router.get(
  '/posts/:id',
  requireAuth,
  asyncHandler(async (req, res) => {
    const post = await fetchPostDetail(req, req.params.id, req.user.id);
    return sendData(res, post);
  })
);

module.exports = {
  postsRouter: router,
  fetchPostDetail,
  buildOprecMap,
  VALID_CATEGORIES,
};
