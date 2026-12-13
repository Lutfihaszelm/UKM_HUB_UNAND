const db = require('../../config/db');

const UNREGISTERED = 'messaging/registration-token-not-registered';

/**
 * Kirim notifikasi yang belum di-push. Baris yang gagal dicoba lagi pada siklus
 * berikutnya, paling lama sehari sejak waktu tayangnya.
 */
async function pushPending(messaging) {
  const { rows } = await db.query(
    `SELECT id, user_id, type, title, body, ref_id, post_id
     FROM notifications
     WHERE pushed_at IS NULL
       AND created_at <= now() AND created_at > now() - interval '1 day'
     ORDER BY created_at
     LIMIT 100`
  );

  for (const n of rows) {
    const devices = await db.query(
      'SELECT fid FROM device_tokens WHERE user_id = $1',
      [n.user_id]
    );
    const fids = devices.rows.map((d) => d.fid);
    let done = true;

    if (fids.length > 0) {
      const { responses } = await messaging.sendEach(
        fids.map((fid) => ({
          fid,
          notification: { title: n.title, body: n.body },
          data: {
            type: n.type,
            ref_id: n.ref_id || '',
            post_id: n.post_id || '',
            notification_id: n.id,
          },
          android: { priority: 'high' },
        }))
      );

      const dead = fids.filter((_, i) => responses[i].error?.code === UNREGISTERED);
      if (dead.length > 0) {
        await db.query('DELETE FROM device_tokens WHERE fid = ANY($1)', [dead]);
      }
      done = dead.length === fids.length || responses.some((r) => r.success);
      for (const r of responses) {
        if (r.error) console.warn('[FCM] Gagal kirim:', r.error.code);
      }
    }

    if (done) {
      await db.query('UPDATE notifications SET pushed_at = now() WHERE id = $1', [n.id]);
    }
  }
}

/** Jalankan pengirim berkala. Tanpa FIREBASE_SERVICE_ACCOUNT, push dimatikan. */
function startPushSender(intervalMs = 5000) {
  // Isi berkas JSON (hosting) atau path ke berkasnya (lokal).
  const key = (process.env.FIREBASE_SERVICE_ACCOUNT || '').trim();
  if (!key) {
    console.log('[FCM] FIREBASE_SERVICE_ACCOUNT kosong: push notifikasi dimatikan.');
    return;
  }
  const { initializeApp, cert } = require('firebase-admin/app');
  const { getMessaging } = require('firebase-admin/messaging');
  initializeApp({ credential: cert(key.startsWith('{') ? JSON.parse(key) : require('path').resolve(key)) });
  const messaging = getMessaging();

  let busy = false;
  setInterval(async () => {
    if (busy) return;
    busy = true;
    try {
      await pushPending(messaging);
    } catch (err) {
      console.warn('[FCM] Siklus kirim gagal:', err.message);
    } finally {
      busy = false;
    }
  }, intervalMs);
  console.log('[FCM] Pengirim notifikasi aktif.');
}

module.exports = { pushPending, startPushSender };
