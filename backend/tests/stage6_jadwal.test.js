const { test, before, after } = require('node:test');
const assert = require('node:assert/strict');
const app = require('../src/app');
const db = require('../src/config/db');

// Aturan tambahan hasil keputusan tim (9 Des 2026), di luar teks kontrak:
// 1. Post dengan published_at di masa depan belum terlihat di endpoint mobile,
//    dan notifikasi new_post-nya baru muncul saat post tayang.
// 2. Pendaftaran oprec sebelum open_at ditolak 409 OPREC_CLOSED.
// Test ini membuat datanya sendiri lalu menghapusnya, sehingga data seed utuh.

let server;
let baseUrl;
let aldoToken;
let lutfiToken;

const UKM_NEO_ID = '10000000-0000-4000-8000-000000000007';
const HOUR = 3600 * 1000;

async function api(pathUrl, { method = 'GET', token = null, body = null } = {}) {
  const headers = {};
  if (token) headers.Authorization = `Bearer ${token}`;
  if (body !== null && !(body instanceof FormData)) {
    headers['Content-Type'] = 'application/json';
  }
  const res = await fetch(`${baseUrl}${pathUrl}`, {
    method,
    headers,
    body:
      body === null
        ? undefined
        : body instanceof FormData
          ? body
          : JSON.stringify(body),
  });
  const text = await res.text();
  return { status: res.status, json: text ? JSON.parse(text) : null };
}

const fromNow = (ms) => new Date(Date.now() + ms).toISOString();

async function newPostNotifIds() {
  const r = await api('/notifications?type=new_post&limit=50', {
    token: aldoToken,
  });
  assert.equal(r.status, 200);
  return {
    postIds: r.json.data.map((n) => n.post_id),
    unread: r.json.meta.unread_count,
  };
}

before(async () => {
  server = app.listen(0);
  const { port } = server.address();
  baseUrl = `http://127.0.0.1:${port}/api/v1`;

  const login = async (identifier, password) => {
    const r = await api('/auth/login', {
      method: 'POST',
      body: { identifier, password },
    });
    assert.equal(r.status, 200);
    return r.json.data.token;
  };
  aldoToken = await login('2411522013', 'password123'); // follower Neo Telemetri
  lutfiToken = await login('2411522010', 'password123'); // pengurus Neo Telemetri
});

after(async () => {
  if (server) server.close();
  await db.pool.end();
});

test('Tahap 6: Post terjadwal tersembunyi & notifikasi new_post muncul saat tayang', async () => {
  const awal = await newPostNotifIds();

  // 1. Lutfi menjadwalkan post 1 jam lagi
  const created = await api('/admin/posts', {
    method: 'POST',
    token: lutfiToken,
    body: {
      ukm_id: UKM_NEO_ID,
      category: 'pengumuman',
      title: 'Pengumuman Terjadwal',
      description: 'Post ini baru boleh terlihat satu jam lagi.',
      content: 'Isi pengumuman terjadwal.',
      published_at: fromNow(HOUR),
    },
  });
  assert.equal(created.status, 201);
  const postId = created.json.data.id;

  try {
    // 2. Mahasiswa belum bisa melihat atau berinteraksi dengan post itu
    assert.equal((await api(`/posts/${postId}`, { token: aldoToken })).status, 404);
    const feed = await api(`/posts?ukm_id=${UKM_NEO_ID}&limit=50`, {
      token: aldoToken,
    });
    assert.ok(!feed.json.data.some((p) => p.id === postId));
    const like = await api(`/posts/${postId}/like`, {
      method: 'POST',
      token: aldoToken,
    });
    assert.equal(like.status, 404);
    const comments = await api(`/posts/${postId}/comments`, { token: aldoToken });
    assert.equal(comments.status, 404);

    // 3. Pengurus tetap melihatnya di daftar admin (A4)
    const adminList = await api(`/admin/posts?ukm_id=${UKM_NEO_ID}&limit=50`, {
      token: lutfiToken,
    });
    assert.ok(adminList.json.data.some((p) => p.id === postId));

    // 4. Notifikasi sudah tersimpan, tetapi belum terlihat oleh follower
    const pending = await newPostNotifIds();
    assert.ok(!pending.postIds.includes(postId));
    assert.equal(pending.unread, awal.unread);

    // 5. Jadwal dimundurkan 2 jam (A6): notifikasi ikut pindah, tetap tersembunyi
    const moved = await api(`/admin/posts/${postId}`, {
      method: 'PATCH',
      token: lutfiToken,
      body: { published_at: fromNow(2 * HOUR) },
    });
    assert.equal(moved.status, 200);
    const notifRow = await db.query(
      `SELECT created_at FROM notifications WHERE post_id = $1 AND type = 'new_post'`,
      [postId]
    );
    assert.ok(notifRow.rowCount > 0);
    for (const row of notifRow.rows) {
      assert.ok(row.created_at.getTime() > Date.now() + 1.5 * HOUR);
    }

    // 6. Jadwal diubah ke sekarang: post tayang dan notifikasi langsung muncul
    const publishNow = await api(`/admin/posts/${postId}`, {
      method: 'PATCH',
      token: lutfiToken,
      body: { published_at: fromNow(0) },
    });
    assert.equal(publishNow.status, 200);
    assert.equal((await api(`/posts/${postId}`, { token: aldoToken })).status, 200);
    const delivered = await newPostNotifIds();
    assert.ok(delivered.postIds.includes(postId));
    assert.equal(delivered.unread, awal.unread + 1);
  } finally {
    await api(`/admin/posts/${postId}`, { method: 'DELETE', token: lutfiToken });
  }
});

test('Tahap 6: Oprec yang belum dibuka (open_at di masa depan) menolak pendaftaran', async () => {
  const created = await api('/admin/posts', {
    method: 'POST',
    token: lutfiToken,
    body: {
      ukm_id: UKM_NEO_ID,
      category: 'oprec',
      title: 'Oprec Gelombang 2',
      description: 'Pendaftaran dibuka besok.',
      content: 'Detail oprec gelombang 2.',
      open_at: fromNow(24 * HOUR),
      close_at: fromNow(10 * 24 * HOUR),
      required_files: [],
    },
  });
  assert.equal(created.status, 201);
  const postId = created.json.data.id;

  try {
    // Detail oprec boleh dilihat (post sudah tayang), tetapi belum bisa didaftari
    assert.equal((await api(`/oprec/${postId}`, { token: aldoToken })).status, 200);

    const reg = await api(`/oprec/${postId}/registrations`, {
      method: 'POST',
      token: aldoToken,
      body: new FormData(),
    });
    assert.equal(reg.status, 409);
    assert.equal(reg.json.error.code, 'OPREC_CLOSED');
    assert.equal(reg.json.error.message, 'Pendaftaran belum dibuka.');

    // status=open hanya berisi oprec yang periodenya sedang berjalan
    const open = await api('/oprec?status=open&limit=50', { token: aldoToken });
    assert.equal(open.status, 200);
    assert.ok(!open.json.data.some((o) => o.id === postId));
  } finally {
    await api(`/admin/posts/${postId}`, { method: 'DELETE', token: lutfiToken });
  }
});
