const { test, after } = require('node:test');
const assert = require('node:assert/strict');
const db = require('../src/config/db');
const { pushPending } = require('../src/modules/notifications/push');

after(() => db.pool.end());

test('pushPending: kirim sekali, hapus FID mati, ulangi bila gagal sementara', async () => {
  const user = (await db.query('SELECT id FROM users LIMIT 1')).rows[0].id;
  await db.query('UPDATE notifications SET pushed_at = now() WHERE pushed_at IS NULL');
  await db.query('DELETE FROM device_tokens');
  await db.query("INSERT INTO device_tokens (user_id, fid) VALUES ($1, 'hidup'), ($1, 'mati')", [user]);
  const id = (await db.query(
    "INSERT INTO notifications (user_id, type, title, body) VALUES ($1, 'new_post', 't', 'b') RETURNING id",
    [user]
  )).rows[0].id;
  const pushedAt = async () =>
    (await db.query('SELECT pushed_at FROM notifications WHERE id = $1', [id])).rows[0].pushed_at;

  const down = { sendEach: async (m) => ({ responses: m.map(() => ({ success: false, error: { code: 'messaging/internal-error' } })) }) };
  await pushPending(down);
  assert.equal(await pushedAt(), null);

  let sent = 0;
  const ok = {
    sendEach: async (m) => {
      sent += m.length;
      return {
        responses: m.map((x) =>
          x.fid === 'hidup'
            ? { success: true }
            : { success: false, error: { code: 'messaging/registration-token-not-registered' } }
        ),
      };
    },
  };
  await pushPending(ok);
  await pushPending(ok);
  assert.equal(sent, 2);
  assert.ok(await pushedAt());
  assert.deepEqual((await db.query('SELECT fid FROM device_tokens')).rows, [{ fid: 'hidup' }]);

  await db.query('DELETE FROM notifications WHERE id = $1', [id]);
  await db.query('DELETE FROM device_tokens');
});
