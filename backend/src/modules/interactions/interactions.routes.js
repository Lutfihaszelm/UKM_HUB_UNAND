const express = require('express');
const db = require('../../config/db');
const { Errors } = require('../../utils/errors');
const {
  asyncHandler,
  sendData,
  sendList,
  parsePagination,
  isUuid,
  charLength,
  buildPublicUrl,
} = require('../../utils/response');
const { requireAuth } = require('../../middlewares/auth.middleware');

const router = express.Router();

const VALID_REPORT_REASONS = new Set([
  'spam',
  'kasar',
  'tidak_relevan',
  'lainnya',
]);

/**
 * Mengambil satu komentar lengkap (baik komentar induk maupun balasan)
 * sesuai bentuk Objek Comment pada docs/api-contract.md.
 */
async function fetchSingleComment(commentId, currentUserId, client = db, req = null) {
  const res = await client.query(
    `SELECT
       c.id,
       c.post_id,
       c.user_id,
       c.parent_id,
       c.reply_to_id,
       c.content,
       c.edited_at,
       c.created_at,
       u.nama AS author_nama,
       u.avatar_url AS author_avatar_url,
       uk.name AS ukm_name,
       uk.logo_url AS ukm_logo_url,
       EXISTS (
         SELECT 1 FROM ukm_admins ua
         WHERE ua.user_id = c.user_id AND ua.ukm_id = p.ukm_id
       ) AS is_organizer,
       (SELECT count(*)::int FROM comment_likes cl WHERE cl.comment_id = c.id) AS like_count,
       EXISTS (
         SELECT 1 FROM comment_likes cl
         WHERE cl.comment_id = c.id AND cl.user_id = $2
       ) AS liked_by_me,
       rc.id AS target_comment_id,
       ru.nama AS target_author_nama,
       EXISTS (
         SELECT 1 FROM ukm_admins ua2
         WHERE rc.user_id IS NOT NULL
           AND ua2.user_id = rc.user_id
           AND ua2.ukm_id = p.ukm_id
       ) AS target_is_organizer
     FROM comments c
     JOIN posts p ON p.id = c.post_id
     JOIN ukm uk ON uk.id = p.ukm_id
     JOIN users u ON u.id = c.user_id
     LEFT JOIN comments rc ON rc.id = c.reply_to_id
     LEFT JOIN users ru ON ru.id = rc.user_id
     WHERE c.id = $1`,
    [commentId, currentUserId]
  );

  if (res.rowCount === 0) {
    throw Errors.notFound();
  }

  const row = res.rows[0];
  const displayName = row.is_organizer ? row.ukm_name : row.author_nama;

  let replyTo = null;
  if (row.target_comment_id) {
    replyTo = {
      id: row.target_comment_id,
      display_name: row.target_is_organizer
        ? row.ukm_name
        : row.target_author_nama,
    };
  }

  const rawAvatar = row.is_organizer ? row.ukm_logo_url : row.author_avatar_url;
  const base = {
    id: row.id,
    post_id: row.post_id,
    author: {
      id: row.user_id,
      display_name: displayName,
      avatar_url: req ? buildPublicUrl(req, rawAvatar) : (rawAvatar || null),
      is_organizer: Boolean(row.is_organizer),
    },
    content: row.content,
    like_count: Number(row.like_count) || 0,
    liked_by_me: Boolean(row.liked_by_me),
    is_mine: row.user_id === currentUserId,
    parent_id: row.parent_id || null,
    reply_to: replyTo,
    edited_at: row.edited_at || null,
    created_at: row.created_at,
  };

  // Bila komentar tingkat atas, sertakan reply_count dan daftar replies
  if (!row.parent_id) {
    const repliesRes = await client.query(
      `SELECT
         c.id,
         c.post_id,
         c.user_id,
         c.parent_id,
         c.reply_to_id,
         c.content,
         c.edited_at,
         c.created_at,
         u.nama AS author_nama,
         u.avatar_url AS author_avatar_url,
         uk.name AS ukm_name,
         uk.logo_url AS ukm_logo_url,
         EXISTS (
           SELECT 1 FROM ukm_admins ua
           WHERE ua.user_id = c.user_id AND ua.ukm_id = p.ukm_id
         ) AS is_organizer,
         (SELECT count(*)::int FROM comment_likes cl WHERE cl.comment_id = c.id) AS like_count,
         EXISTS (
           SELECT 1 FROM comment_likes cl
           WHERE cl.comment_id = c.id AND cl.user_id = $2
         ) AS liked_by_me,
         rc.id AS target_comment_id,
         ru.nama AS target_author_nama,
         EXISTS (
           SELECT 1 FROM ukm_admins ua2
           WHERE rc.user_id IS NOT NULL
             AND ua2.user_id = rc.user_id
             AND ua2.ukm_id = p.ukm_id
         ) AS target_is_organizer
       FROM comments c
       JOIN posts p ON p.id = c.post_id
       JOIN ukm uk ON uk.id = p.ukm_id
       JOIN users u ON u.id = c.user_id
       LEFT JOIN comments rc ON rc.id = c.reply_to_id
       LEFT JOIN users ru ON ru.id = rc.user_id
       WHERE c.parent_id = $1
       ORDER BY c.created_at ASC`,
      [row.id, currentUserId]
    );

    const replies = repliesRes.rows.map((r) => {
      const replyAvatar = r.is_organizer ? r.ukm_logo_url : r.author_avatar_url;
      return {
        id: r.id,
        author: {
          id: r.user_id,
          display_name: r.is_organizer ? r.ukm_name : r.author_nama,
          avatar_url: req ? buildPublicUrl(req, replyAvatar) : (replyAvatar || null),
          is_organizer: Boolean(r.is_organizer),
        },
        content: r.content,
        parent_id: r.parent_id,
        reply_to: r.target_comment_id
          ? {
              id: r.target_comment_id,
              display_name: r.target_is_organizer
                ? r.ukm_name
                : r.target_author_nama,
            }
          : null,
        like_count: Number(r.like_count) || 0,
        liked_by_me: Boolean(r.liked_by_me),
        is_mine: r.user_id === currentUserId,
        edited_at: r.edited_at || null,
        created_at: r.created_at,
      };
    });

    base.reply_count = replies.length;
    base.replies = replies;
  }

  return base;
}

/**
 * 10. PUT /api/v1/posts/:id/like (Idempoten)
 */
router.put(
  '/posts/:id/like',
  requireAuth,
  asyncHandler(async (req, res) => {
    const postId = req.params.id;
    if (!isUuid(postId)) throw Errors.notFound();

    const exists = await db.query(
      'SELECT 1 FROM posts WHERE id = $1 AND published_at <= now()',
      [postId]
    );
    if (exists.rowCount === 0) throw Errors.notFound();

    await db.query(
      `INSERT INTO post_likes (user_id, post_id)
       VALUES ($1, $2)
       ON CONFLICT (user_id, post_id) DO NOTHING`,
      [req.user.id, postId]
    );

    const countRes = await db.query(
      'SELECT count(*)::int AS like_count FROM post_likes WHERE post_id = $1',
      [postId]
    );

    return sendData(res, {
      liked: true,
      like_count: countRes.rows[0].like_count,
    });
  })
);

/**
 * 11. DELETE /api/v1/posts/:id/like (Idempoten)
 */
router.delete(
  '/posts/:id/like',
  requireAuth,
  asyncHandler(async (req, res) => {
    const postId = req.params.id;
    if (!isUuid(postId)) throw Errors.notFound();

    const exists = await db.query(
      'SELECT 1 FROM posts WHERE id = $1 AND published_at <= now()',
      [postId]
    );
    if (exists.rowCount === 0) throw Errors.notFound();

    await db.query(
      'DELETE FROM post_likes WHERE user_id = $1 AND post_id = $2',
      [req.user.id, postId]
    );

    const countRes = await db.query(
      'SELECT count(*)::int AS like_count FROM post_likes WHERE post_id = $1',
      [postId]
    );

    return sendData(res, {
      liked: false,
      like_count: countRes.rows[0].like_count,
    });
  })
);

/**
 * 12. GET /api/v1/posts/:id/comments
 * Daftar komentar berjenjang (?sort=terbaru|terpopuler&page=1&limit=20).
 */
router.get(
  '/posts/:id/comments',
  requireAuth,
  asyncHandler(async (req, res) => {
    const postId = req.params.id;
    if (!isUuid(postId)) throw Errors.notFound();

    const postRes = await db.query(
      `SELECT p.id, p.ukm_id, u.name AS ukm_name, u.logo_url AS ukm_logo_url
       FROM posts p
       JOIN ukm u ON u.id = p.ukm_id
       WHERE p.id = $1 AND p.published_at <= now()`,
      [postId]
    );
    if (postRes.rowCount === 0) throw Errors.notFound();

    const { page, limit, offset } = parsePagination(req.query, 20, 50);
    const sort =
      typeof req.query.sort === 'string' && req.query.sort.trim()
        ? req.query.sort.trim()
        : 'terbaru';

    if (sort !== 'terbaru' && sort !== 'terpopuler') {
      throw Errors.validation({ sort: 'Sort harus terbaru atau terpopuler' });
    }

    const countsRes = await db.query(
      `SELECT
         count(*) FILTER (WHERE parent_id IS NULL)::int AS total,
         count(*)::int AS comment_count
       FROM comments
       WHERE post_id = $1`,
      [postId]
    );
    const { total, comment_count } = countsRes.rows[0];

    const orderBy =
      sort === 'terpopuler'
        ? 'like_count DESC, c.created_at DESC'
        : 'c.created_at DESC';

    const topRes = await db.query(
      `SELECT
         c.id,
         c.post_id,
         c.user_id,
         c.content,
         c.edited_at,
         c.created_at,
         u.nama AS author_nama,
         u.avatar_url AS author_avatar_url,
         EXISTS (
           SELECT 1 FROM ukm_admins ua
           WHERE ua.user_id = c.user_id AND ua.ukm_id = $2
         ) AS is_organizer,
         (SELECT count(*)::int FROM comment_likes cl WHERE cl.comment_id = c.id) AS like_count,
         EXISTS (
           SELECT 1 FROM comment_likes cl
           WHERE cl.comment_id = c.id AND cl.user_id = $3
         ) AS liked_by_me
       FROM comments c
       JOIN users u ON u.id = c.user_id
       WHERE c.post_id = $1 AND c.parent_id IS NULL
       ORDER BY ${orderBy}
       LIMIT $4 OFFSET $5`,
      [postId, postRes.rows[0].ukm_id, req.user.id, limit, offset]
    );

    const ukmName = postRes.rows[0].ukm_name;
    const ukmLogoUrl = postRes.rows[0].ukm_logo_url;
    const ukmId = postRes.rows[0].ukm_id;
    const topIds = topRes.rows.map((r) => r.id);

    const repliesByParent = new Map();
    if (topIds.length > 0) {
      const repliesRes = await db.query(
        `SELECT
           c.id,
           c.user_id,
           c.parent_id,
           c.reply_to_id,
           c.content,
           c.edited_at,
           c.created_at,
           u.nama AS author_nama,
           u.avatar_url AS author_avatar_url,
           EXISTS (
             SELECT 1 FROM ukm_admins ua
             WHERE ua.user_id = c.user_id AND ua.ukm_id = $2
           ) AS is_organizer,
           (SELECT count(*)::int FROM comment_likes cl WHERE cl.comment_id = c.id) AS like_count,
           EXISTS (
             SELECT 1 FROM comment_likes cl
             WHERE cl.comment_id = c.id AND cl.user_id = $3
           ) AS liked_by_me,
           rc.id AS target_comment_id,
           ru.nama AS target_author_nama,
           EXISTS (
             SELECT 1 FROM ukm_admins ua2
             WHERE rc.user_id IS NOT NULL
               AND ua2.user_id = rc.user_id
               AND ua2.ukm_id = $2
           ) AS target_is_organizer
         FROM comments c
         JOIN users u ON u.id = c.user_id
         LEFT JOIN comments rc ON rc.id = c.reply_to_id
         LEFT JOIN users ru ON ru.id = rc.user_id
         WHERE c.parent_id = ANY($1::uuid[])
         ORDER BY c.created_at ASC`,
        [topIds, ukmId, req.user.id]
      );

      for (const r of repliesRes.rows) {
        if (!repliesByParent.has(r.parent_id)) {
          repliesByParent.set(r.parent_id, []);
        }
        repliesByParent.get(r.parent_id).push({
          id: r.id,
          author: {
            id: r.user_id,
            display_name: r.is_organizer ? ukmName : r.author_nama,
            avatar_url: buildPublicUrl(
              req,
              r.is_organizer ? ukmLogoUrl : r.author_avatar_url
            ),
            is_organizer: Boolean(r.is_organizer),
          },
          content: r.content,
          parent_id: r.parent_id,
          reply_to: r.target_comment_id
            ? {
                id: r.target_comment_id,
                display_name: r.target_is_organizer
                  ? ukmName
                  : r.target_author_nama,
              }
            : null,
          like_count: Number(r.like_count) || 0,
          liked_by_me: Boolean(r.liked_by_me),
          is_mine: r.user_id === req.user.id,
          edited_at: r.edited_at || null,
          created_at: r.created_at,
        });
      }
    }

    const items = topRes.rows.map((row) => {
      const replies = repliesByParent.get(row.id) || [];
      return {
        id: row.id,
        post_id: row.post_id,
        author: {
          id: row.user_id,
          display_name: row.is_organizer ? ukmName : row.author_nama,
          avatar_url: buildPublicUrl(
            req,
            row.is_organizer ? ukmLogoUrl : row.author_avatar_url
          ),
          is_organizer: Boolean(row.is_organizer),
        },
        content: row.content,
        like_count: Number(row.like_count) || 0,
        liked_by_me: Boolean(row.liked_by_me),
        is_mine: row.user_id === req.user.id,
        parent_id: null,
        reply_to: null,
        edited_at: row.edited_at || null,
        created_at: row.created_at,
        reply_count: replies.length,
        replies,
      };
    });

    return sendList(res, items, { page, limit, total, comment_count });
  })
);

/**
 * 13. POST /api/v1/posts/:id/comments
 * Tambah komentar induk atau balasan (+ notifikasi comment_reply dalam 1 transaksi DB).
 */
router.post(
  '/posts/:id/comments',
  requireAuth,
  asyncHandler(async (req, res) => {
    const postId = req.params.id;
    if (!isUuid(postId)) throw Errors.notFound();

    const postRes = await db.query(
      `SELECT p.id, p.ukm_id, u.name AS ukm_name, u.logo_url AS ukm_logo_url
       FROM posts p
       JOIN ukm u ON u.id = p.ukm_id
       WHERE p.id = $1 AND p.published_at <= now()`,
      [postId]
    );
    if (postRes.rowCount === 0) throw Errors.notFound();
    const postRow = postRes.rows[0];

    const body = req.body || {};
    const content = typeof body.content === 'string' ? body.content.trim() : '';
    const replyToId =
      body.reply_to_id !== undefined && body.reply_to_id !== null && body.reply_to_id !== ''
        ? String(body.reply_to_id).trim()
        : null;

    const fields = {};
    if (!content) {
      fields.content = 'Komentar wajib diisi';
    } else if (charLength(content) < 3 || charLength(content) > 1000) {
      fields.content = 'Komentar harus 3 sampai 1000 karakter';
    }

    let parentId = null;
    let targetComment = null;

    if (replyToId !== null) {
      if (!isUuid(replyToId)) {
        fields.reply_to_id = 'Komentar tujuan tidak valid';
      } else {
        const targetRes = await db.query(
          'SELECT id, post_id, user_id, parent_id FROM comments WHERE id = $1',
          [replyToId]
        );
        if (targetRes.rowCount === 0 || targetRes.rows[0].post_id !== postId) {
          fields.reply_to_id =
            'Komentar yang dibalas harus berada di postingan yang sama';
        } else {
          targetComment = targetRes.rows[0];
          parentId = targetComment.parent_id || targetComment.id;
        }
      }
    }

    if (Object.keys(fields).length > 0) {
      throw Errors.validation(fields);
    }

    const commentObj = await db.withTransaction(async (client) => {
      const inserted = await client.query(
        `INSERT INTO comments (post_id, user_id, parent_id, reply_to_id, content)
         VALUES ($1, $2, $3, $4, $5)
         RETURNING id`,
        [postId, req.user.id, parentId, replyToId, content]
      );
      const newCommentId = inserted.rows[0].id;

      // Buat notifikasi comment_reply bila membalas komentar pengguna lain
      if (targetComment && targetComment.user_id !== req.user.id) {
        const orgCheck = await client.query(
          'SELECT 1 FROM ukm_admins WHERE user_id = $1 AND ukm_id = $2',
          [req.user.id, postRow.ukm_id]
        );
        const replierDisplayName =
          orgCheck.rowCount > 0 ? postRow.ukm_name : req.user.nama;

        const notifTitle = `${replierDisplayName} membalas komentarmu`.slice(
          0,
          150
        );
        const notifBody = content.slice(0, 80);

        await client.query(
          `INSERT INTO notifications (user_id, type, title, body, ref_id, post_id)
           VALUES ($1, 'comment_reply', $2, $3, $4, $5)`,
          [targetComment.user_id, notifTitle, notifBody, newCommentId, postId]
        );
      }

      return fetchSingleComment(newCommentId, req.user.id, client, req);
    });

    return sendData(res, commentObj, 201);
  })
);

/**
 * 14. PATCH /api/v1/comments/:id
 * Edit komentar milik sendiri.
 */
router.patch(
  '/comments/:id',
  requireAuth,
  asyncHandler(async (req, res) => {
    const commentId = req.params.id;
    if (!isUuid(commentId)) throw Errors.notFound();

    const existing = await db.query(
      'SELECT id, user_id FROM comments WHERE id = $1',
      [commentId]
    );
    if (existing.rowCount === 0) throw Errors.notFound();
    if (existing.rows[0].user_id !== req.user.id) {
      throw Errors.forbidden();
    }

    const content =
      req.body && typeof req.body.content === 'string'
        ? req.body.content.trim()
        : '';
    if (!content || charLength(content) < 3 || charLength(content) > 1000) {
      throw Errors.validation({
        content: 'Komentar harus 3 sampai 1000 karakter',
      });
    }

    await db.query(
      'UPDATE comments SET content = $1, edited_at = now() WHERE id = $2',
      [content, commentId]
    );

    const updated = await fetchSingleComment(commentId, req.user.id, db, req);
    return sendData(res, updated);
  })
);

/**
 * 15. DELETE /api/v1/comments/:id
 * Hapus komentar milik sendiri (komentar induk otomatis cascade menghapus balasannya).
 */
router.delete(
  '/comments/:id',
  requireAuth,
  asyncHandler(async (req, res) => {
    const commentId = req.params.id;
    if (!isUuid(commentId)) throw Errors.notFound();

    const existing = await db.query(
      'SELECT id, user_id FROM comments WHERE id = $1',
      [commentId]
    );
    if (existing.rowCount === 0) throw Errors.notFound();
    if (existing.rows[0].user_id !== req.user.id) {
      throw Errors.forbidden();
    }

    await db.query('DELETE FROM comments WHERE id = $1', [commentId]);
    return res.status(204).send();
  })
);

/**
 * 16. PUT /api/v1/comments/:id/like (Idempoten)
 */
router.put(
  '/comments/:id/like',
  requireAuth,
  asyncHandler(async (req, res) => {
    const commentId = req.params.id;
    if (!isUuid(commentId)) throw Errors.notFound();

    const exists = await db.query('SELECT 1 FROM comments WHERE id = $1', [
      commentId,
    ]);
    if (exists.rowCount === 0) throw Errors.notFound();

    await db.query(
      `INSERT INTO comment_likes (user_id, comment_id)
       VALUES ($1, $2)
       ON CONFLICT (user_id, comment_id) DO NOTHING`,
      [req.user.id, commentId]
    );

    const countRes = await db.query(
      'SELECT count(*)::int AS like_count FROM comment_likes WHERE comment_id = $1',
      [commentId]
    );

    return sendData(res, {
      liked: true,
      like_count: countRes.rows[0].like_count,
    });
  })
);

/**
 * 17. DELETE /api/v1/comments/:id/like (Idempoten)
 */
router.delete(
  '/comments/:id/like',
  requireAuth,
  asyncHandler(async (req, res) => {
    const commentId = req.params.id;
    if (!isUuid(commentId)) throw Errors.notFound();

    const exists = await db.query('SELECT 1 FROM comments WHERE id = $1', [
      commentId,
    ]);
    if (exists.rowCount === 0) throw Errors.notFound();

    await db.query(
      'DELETE FROM comment_likes WHERE user_id = $1 AND comment_id = $2',
      [req.user.id, commentId]
    );

    const countRes = await db.query(
      'SELECT count(*)::int AS like_count FROM comment_likes WHERE comment_id = $1',
      [commentId]
    );

    return sendData(res, {
      liked: false,
      like_count: countRes.rows[0].like_count,
    });
  })
);

/**
 * 18. POST /api/v1/comments/:id/report
 * Laporkan komentar (201 laporan pertama, 200 bila diulang oleh pelapor yang sama).
 */
router.post(
  '/comments/:id/report',
  requireAuth,
  asyncHandler(async (req, res) => {
    const commentId = req.params.id;
    if (!isUuid(commentId)) throw Errors.notFound();

    const exists = await db.query('SELECT 1 FROM comments WHERE id = $1', [
      commentId,
    ]);
    if (exists.rowCount === 0) throw Errors.notFound();

    const reason =
      req.body && typeof req.body.reason === 'string'
        ? req.body.reason.trim()
        : '';
    if (!VALID_REPORT_REASONS.has(reason)) {
      throw Errors.validation({
        reason: 'Alasan laporan harus spam, kasar, tidak_relevan, atau lainnya',
      });
    }

    // ON CONFLICT: dua laporan bersamaan dari orang yang sama tidak bentrok (unik
    // comment_id + reporter_id); yang kalah cukup membaca laporan yang sudah ada.
    const inserted = await db.query(
      `INSERT INTO comment_reports (comment_id, reporter_id, reason)
       VALUES ($1, $2, $3)
       ON CONFLICT (comment_id, reporter_id) DO NOTHING
       RETURNING id, comment_id, reason, resolved_at, created_at`,
      [commentId, req.user.id, reason]
    );
    if (inserted.rowCount > 0) {
      return sendData(res, inserted.rows[0], 201);
    }

    const existingReport = await db.query(
      `SELECT id, comment_id, reason, resolved_at, created_at
       FROM comment_reports
       WHERE comment_id = $1 AND reporter_id = $2`,
      [commentId, req.user.id]
    );
    return sendData(res, existingReport.rows[0], 200);
  })
);

module.exports = {
  interactionsRouter: router,
};
