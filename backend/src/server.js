const app = require('./app');
const env = require('./config/env');
const db = require('./config/db');
const { applyIncrementalMigrations } = require('./db/incremental');
const { startPushSender } = require('./modules/notifications/push');

async function start() {
  // Kolom baru (mis. users.avatar_url) sudah dibaca kode; pastikan ada sebelum
  // menerima request. Idempoten, jadi aman di setiap start dan setiap deploy.
  try {
    await applyIncrementalMigrations(db);
    console.log('[UKM Hub API] Migrasi tambahan sudah diterapkan.');
  } catch (err) {
    console.error('[UKM Hub API] Migrasi tambahan gagal:', err.message);
  }

  app.listen(env.port, '0.0.0.0', () => {
    console.log(
      `[UKM Hub API] Server berjalan di http://localhost:${env.port}/api/v1 (Emulator Android: http://10.0.2.2:${env.port}/api/v1)`
    );
  });

  startPushSender();
}

start();
