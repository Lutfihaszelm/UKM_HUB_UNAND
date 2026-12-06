const { Pool } = require('pg');
const env = require('./env');

/**
 * Pool koneksi PostgreSQL.
 * Memakai query SQL langsung (node-postgres) tanpa ORM berat agar setiap
 * query transparan dan sesuai DDL resmi di docs/api-contract.md.
 */
const pool = new Pool({
  host: env.db.host,
  port: env.db.port,
  database: env.db.database,
  user: env.db.user,
  password: env.db.password,
  max: 15,
  idleTimeoutMillis: 30000,
});

/**
 * Menjalankan satu query SQL dengan parameter ($1, $2, ...).
 */
function query(text, params) {
  return pool.query(text, params);
}

/**
 * Menjalankan serangkaian query dalam satu transaksi database atomik
 * (BEGIN -> callback(client) -> COMMIT / ROLLBACK).
 * Wajib dipakai saat aksi bisnis harus membuat riwayat/notifikasi bersamaan.
 */
async function withTransaction(callback) {
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    const result = await callback(client);
    await client.query('COMMIT');
    return result;
  } catch (err) {
    await client.query('ROLLBACK');
    throw err;
  } finally {
    client.release();
  }
}

module.exports = {
  pool,
  query,
  withTransaction,
};
