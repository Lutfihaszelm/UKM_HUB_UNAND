const fs = require('fs');
const path = require('path');
const { Client } = require('pg');
const env = require('../config/env');
const { incrementalSql } = require('./incremental');

async function ensureDatabaseExists() {
  const adminClient = new Client({
    host: env.db.host,
    port: env.db.port,
    database: 'postgres',
    user: env.db.user,
    password: env.db.password,
  });

  await adminClient.connect();
  try {
    const check = await adminClient.query(
      'SELECT 1 FROM pg_database WHERE datname = $1',
      [env.db.database]
    );
    if (check.rowCount === 0) {
      await adminClient.query(
        `CREATE DATABASE "${env.db.database}" ENCODING 'UTF8'`
      );
      console.log(`[Migrate] Database "${env.db.database}" berhasil dibuat.`);
    }
  } finally {
    await adminClient.end();
  }
}

async function runMigration() {
  const isReset = process.argv.includes('--reset');
  await ensureDatabaseExists();

  const client = new Client({
    host: env.db.host,
    port: env.db.port,
    database: env.db.database,
    user: env.db.user,
    password: env.db.password,
  });

  await client.connect();
  // Migrasi tambahan setelah schema.sql (lihat incremental.js).
  const extraSql = incrementalSql();
  try {
    if (isReset) {
      console.log('[Migrate] Mereset skema public...');
      await client.query('DROP SCHEMA public CASCADE; CREATE SCHEMA public;');
    } else {
      const existing = await client.query(
        "SELECT to_regclass('public.users') AS users_table"
      );
      if (existing.rows[0].users_table) {
        await client.query(extraSql);
        console.log(
          '[Migrate] Tabel sudah tersedia. Gunakan "npm run db:reset" jika ingin membangun ulang dari nol.'
        );
        return;
      }
    }

    const schemaPath = path.resolve(__dirname, 'schema.sql');
    const sql = fs.readFileSync(schemaPath, 'utf8');

    await client.query('BEGIN');
    await client.query(sql);
    await client.query(extraSql);
    await client.query('COMMIT');

    const tables = await client.query(
      "SELECT count(*)::int AS total FROM information_schema.tables WHERE table_schema = 'public' AND table_type = 'BASE TABLE'"
    );
    console.log(
      `[Migrate] Sukses mengeksekusi DDL (${tables.rows[0].total} tabel siap digunakan).`
    );
  } catch (err) {
    await client.query('ROLLBACK').catch(() => {});
    console.error('[Migrate] Gagal menjalankan migrasi:', err.message);
    process.exitCode = 1;
  } finally {
    await client.end();
  }
}

runMigration();
