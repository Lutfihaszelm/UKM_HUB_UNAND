const jwt = require('jsonwebtoken');
const env = require('../config/env');
const db = require('../config/db');
const { Errors } = require('../utils/errors');
const { asyncHandler, isUuid } = require('../utils/response');

/**
 * Middleware wajib login (Bearer JWT) untuk seluruh endpoint kecuali
 * POST /auth/register dan POST /auth/login.
 */
const requireAuth = asyncHandler(async (req, _res, next) => {
  const authHeader = req.headers.authorization;
  if (!authHeader || !authHeader.startsWith('Bearer ')) {
    throw Errors.unauthenticated();
  }

  const token = authHeader.slice(7).trim();
  if (!token) {
    throw Errors.unauthenticated();
  }

  let payload;
  try {
    payload = jwt.verify(token, env.jwtSecret);
  } catch (_err) {
    throw Errors.unauthenticated();
  }

  if (!payload || !payload.sub || !isUuid(payload.sub)) {
    throw Errors.unauthenticated();
  }

  const userRes = await db.query(
    `SELECT id, trim(nim) AS nim, nama, email, no_hp, avatar_url, is_superadmin
     FROM users
     WHERE id = $1`,
    [payload.sub]
  );

  if (userRes.rowCount === 0) {
    throw Errors.unauthenticated();
  }

  req.user = userRes.rows[0];
  next();
});

/**
 * Middleware khusus endpoint /admin/* yang hanya boleh diakses superadmin.
 */
const requireSuperadmin = (req, _res, next) => {
  if (!req.user || !req.user.is_superadmin) {
    return next(Errors.forbidden());
  }
  return next();
};

/**
 * Memeriksa apakah pengguna saat ini berhak mengelola ukmId tertentu
 * (tercatat di tabel ukm_admins atau is_superadmin = true).
 */
async function canManageUkm(user, ukmId, client = db) {
  if (!user) return false;
  if (user.is_superadmin) return true;
  if (!isUuid(ukmId)) return false;

  const check = await client.query(
    'SELECT 1 FROM ukm_admins WHERE user_id = $1 AND ukm_id = $2',
    [user.id, ukmId]
  );
  return check.rowCount > 0;
}

/**
 * Memastikan pengguna minimal merupakan superadmin atau pengurus salah satu UKM.
 */
const requireAnyAdmin = asyncHandler(async (req, _res, next) => {
  if (req.user.is_superadmin) return next();

  const check = await db.query(
    'SELECT 1 FROM ukm_admins WHERE user_id = $1 LIMIT 1',
    [req.user.id]
  );
  if (check.rowCount === 0) {
    throw Errors.forbidden();
  }
  return next();
});

module.exports = {
  requireAuth,
  requireSuperadmin,
  requireAnyAdmin,
  canManageUkm,
};
