const { test, before, after } = require('node:test');
const assert = require('node:assert/strict');
const app = require('../src/app');
const db = require('../src/config/db');

let server;
let baseUrl;
let aldoToken;
let lutfiToken;

async function api(path, { method = 'GET', token = null, body = null } = {}) {
  const headers = {};
  if (token) headers.Authorization = `Bearer ${token}`;
  if (body !== null) headers['Content-Type'] = 'application/json';

  const res = await fetch(`${baseUrl}${path}`, {
    method,
    headers,
    body: body !== null ? JSON.stringify(body) : undefined,
  });
  const text = await res.text();
  const json = text ? JSON.parse(text) : null;
  return { status: res.status, json };
}

before(async () => {
  server = app.listen(0);
  const { port } = server.address();
  baseUrl = `http://127.0.0.1:${port}/api/v1`;
});

after(async () => {
  if (server) server.close();
  await db.pool.end();
});

test('Tahap 2: Autentikasi JWT (login NIM/Email, register, me, validasi & 401)', async () => {
  const unauth = await api('/me');
  assert.equal(unauth.status, 401);
  assert.equal(unauth.json.error.code, 'UNAUTHENTICATED');

  const badLogin = await api('/auth/login', {
    method: 'POST',
    body: { identifier: '2411522013', password: 'salahpassword' },
  });
  assert.equal(badLogin.status, 401);
  assert.equal(badLogin.json.error.code, 'INVALID_CREDENTIALS');

  const loginNim = await api('/auth/login', {
    method: 'POST',
    body: { identifier: '2411522013', password: 'password123' },
  });
  assert.equal(loginNim.status, 200);
  assert.equal(loginNim.json.data.token_type, 'Bearer');
  assert.equal(loginNim.json.data.expires_in, 604800);
  assert.equal(loginNim.json.data.user.nim, '2411522013');
  assert.equal(loginNim.json.data.user.is_superadmin, false);
  assert.deepEqual(loginNim.json.data.user.managed_ukm, []);
  aldoToken = loginNim.json.data.token;

  const loginEmail = await api('/auth/login', {
    method: 'POST',
    body: { identifier: 'LUTFI@student.unand.ac.id', password: 'password123' },
  });
  assert.equal(loginEmail.status, 200);
  assert.equal(loginEmail.json.data.user.managed_ukm.length, 2);
  lutfiToken = loginEmail.json.data.token;

  const me = await api('/me', { token: aldoToken });
  assert.equal(me.status, 200);
  assert.equal(me.json.data.nama, 'Aldo Septia Elvawan');

  const dupNim = await api('/auth/register', {
    method: 'POST',
    body: {
      nama: 'Mahasiswa Baru',
      nim: '2411522013',
      email: 'unik_sekali@student.unand.ac.id',
      no_hp: '081299998888',
      password: 'password123',
    },
  });
  assert.equal(dupNim.status, 409);
  assert.equal(dupNim.json.error.code, 'NIM_TAKEN');

  const reg = await api('/auth/register', {
    method: 'POST',
    body: {
      nama: 'Mahasiswa Uji Register',
      nim: '2411529999',
      email: 'uji.register@student.unand.ac.id',
      no_hp: '081299990000',
      password: 'password123',
    },
  });
  assert.equal(reg.status, 201);
  assert.ok(reg.json.data.token);
  await db.query('DELETE FROM users WHERE nim = $1', ['2411529999']);
});

test('Tahap 3: Modul 1 UKM Directory, Detail, & Idempotent Follow/Unfollow', async () => {
  const allUkm = await api('/ukm?limit=25', { token: aldoToken });
  assert.equal(allUkm.status, 200);
  assert.equal(allUkm.json.meta.total, 20);
  assert.equal(allUkm.json.data[0].name, 'AIESEC');
  assert.equal(allUkm.json.data[0].has_open_oprec, true);
  assert.equal(allUkm.json.data[0].followed_by_me, true);
  assert.ok(allUkm.json.data[0].logo_url.startsWith('http://127.0.0.1:'));

  const searchUkm = await api('/ukm?q=andalas', { token: aldoToken });
  assert.equal(searchUkm.status, 200);
  assert.equal(searchUkm.json.meta.total, 3);

  const followedUkm = await api('/ukm?followed=true', { token: aldoToken });
  assert.equal(followedUkm.status, 200);
  assert.equal(followedUkm.json.meta.total, 2);

  const mapalaId = '10000000-0000-4000-8000-000000000006';
  const f1 = await api(`/ukm/${mapalaId}/follow`, {
    method: 'PUT',
    token: aldoToken,
  });
  const f2 = await api(`/ukm/${mapalaId}/follow`, {
    method: 'PUT',
    token: aldoToken,
  });
  assert.equal(f1.status, 200);
  assert.equal(f2.status, 200);
  assert.equal(f2.json.data.followed, true);
  assert.equal(f2.json.data.follower_count, 1);

  const uf1 = await api(`/ukm/${mapalaId}/follow`, {
    method: 'DELETE',
    token: aldoToken,
  });
  const uf2 = await api(`/ukm/${mapalaId}/follow`, {
    method: 'DELETE',
    token: aldoToken,
  });
  assert.equal(uf1.status, 200);
  assert.equal(uf2.status, 200);
  assert.equal(uf2.json.data.followed, false);
  assert.equal(uf2.json.data.follower_count, 0);
});

test('Tahap 3: Modul 1 Feed Posts, Filter, & Post Detail', async () => {
  const feed = await api('/posts?limit=20', { token: aldoToken });
  assert.equal(feed.status, 200);
  assert.equal(feed.json.meta.total, 13);

  const followingFeed = await api('/posts?scope=following', {
    token: aldoToken,
  });
  assert.equal(followingFeed.status, 200);
  assert.equal(followingFeed.json.meta.total, 4);

  const oprecFeed = await api('/posts?category=oprec', { token: aldoToken });
  assert.equal(oprecFeed.status, 200);
  assert.equal(oprecFeed.json.meta.total, 3);
  assert.ok(oprecFeed.json.data[0].oprec !== null);

  const detail = await api('/posts/20000000-0000-4000-8000-000000000001', {
    token: aldoToken,
  });
  assert.equal(detail.status, 200);
  assert.equal(detail.json.data.like_count, 2);
  assert.equal(detail.json.data.comment_count, 2);
  assert.equal(detail.json.data.liked_by_me, true);
  assert.equal(detail.json.data.attachments.length, 1);
  assert.ok(detail.json.data.content.length > 50);
});

test('Tahap 3: Polling & Read Notifications', async () => {
  const list1 = await api('/notifications', { token: aldoToken });
  assert.equal(list1.status, 200);
  assert.equal(list1.json.meta.total, 2);
  assert.equal(list1.json.meta.unread_count, 2);
  assert.ok(list1.json.meta.server_time);

  const polled = await api(
    `/notifications?since=${encodeURIComponent(list1.json.meta.server_time)}`,
    { token: aldoToken }
  );
  assert.equal(polled.status, 200);
  assert.equal(polled.json.data.length, 0);

  const firstNotifId = list1.json.data[0].id;
  const forbidden = await api(`/notifications/${firstNotifId}/read`, {
    method: 'PATCH',
    token: lutfiToken,
  });
  assert.equal(forbidden.status, 403);
  assert.equal(forbidden.json.error.code, 'FORBIDDEN');

  const readOne = await api(`/notifications/${firstNotifId}/read`, {
    method: 'PATCH',
    token: aldoToken,
  });
  assert.equal(readOne.status, 200);
  assert.equal(readOne.json.data.is_read, true);

  const readAll = await api('/notifications/read-all', {
    method: 'POST',
    token: aldoToken,
  });
  assert.equal(readAll.status, 200);
  assert.equal(readAll.json.data.updated, 1);

  await db.query(
    'UPDATE notifications SET is_read = false WHERE user_id = $1',
    ['00000000-0000-4000-8000-000000000001']
  );
});
