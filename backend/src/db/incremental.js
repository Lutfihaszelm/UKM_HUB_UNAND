const fs = require('fs');
const path = require('path');

/**
 * Migrasi tambahan setelah schema.sql, urut dari yang terlama. Semuanya
 * idempoten (IF NOT EXISTS), jadi aman dijalankan berulang pada database yang
 * sudah berisi data. Migrasi baru cukup ditambahkan di akhir daftar ini.
 */
const INCREMENTAL_FILES = ['fcm.sql', 'avatar.sql'];

function incrementalSql() {
  return INCREMENTAL_FILES.map((file) =>
    fs.readFileSync(path.resolve(__dirname, file), 'utf8')
  ).join('\n');
}

/**
 * Dijalankan `migrate.js` dan juga saat server start, supaya kode baru yang
 * membaca kolom baru tidak pernah berjalan di database yang belum dimigrasi.
 */
async function applyIncrementalMigrations(client) {
  await client.query(incrementalSql());
}

module.exports = { INCREMENTAL_FILES, incrementalSql, applyIncrementalMigrations };
