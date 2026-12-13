const fs = require('fs');
const path = require('path');
const { test, before, after } = require('node:test');
const assert = require('node:assert/strict');
const app = require('../src/app');
const db = require('../src/config/db');
const env = require('../src/config/env');

let server;
let baseUrl;
let origin;
let token;

// PNG 1x1 piksel yang valid.
const PNG_1X1 = Buffer.from(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
  'base64'
);

async function json(res) {
  const text = await res.text();
  return text ? JSON.parse(text) : null;
}

async function putAvatar(bytes, fileName, { field = 'avatar', type = 'image/png' } = {}) {
  const form = new FormData();
  if (bytes) form.append(field, new Blob([bytes], { type }), fileName);
  const res = await fetch(`${baseUrl}/me/avatar`, {
    method: 'PUT',
    headers: { Authorization: `Bearer ${token}` },
    body: form,
  });
  return { status: res.status, json: await json(res) };
}

async function me() {
  const res = await fetch(`${baseUrl}/me`, {
    headers: { Authorization: `Bearer ${token}` },
  });
  return json(res);
}

/** Path berkas di disk dari URL publik foto profil. */
function diskPathOf(url) {
  return path.join(env.uploadsPublicDir, 'avatars', path.basename(new URL(url).pathname));
}

before(async () => {
  server = app.listen(0);
  const { port } = server.address();
  origin = `http://127.0.0.1:${port}`;
  baseUrl = `${origin}/api/v1`;

  const login = await fetch(`${baseUrl}/auth/login`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ identifier: '2411522010', password: 'password123' }),
  });
  token = (await json(login)).data.token;
});

after(async () => {
  // Kembalikan akun uji ke keadaan tanpa foto.
  await fetch(`${baseUrl}/me/avatar`, {
    method: 'DELETE',
    headers: { Authorization: `Bearer ${token}` },
  });
  if (server) server.close();
  await db.pool.end();
});

test('Foto profil: unggah, tampil di /me dan login, ganti, hapus', async () => {
  // Awalnya tanpa foto: field tetap ada dan bernilai null.
  const before = await me();
  assert.ok('avatar_url' in before.data);
  assert.equal(before.data.avatar_url, null);

  // Tanpa token -> 401.
  const unauth = await fetch(`${baseUrl}/me/avatar`, { method: 'PUT' });
  assert.equal(unauth.status, 401);

  // Unggah pertama.
  const first = await putAvatar(PNG_1X1, 'foto saya.png');
  assert.equal(first.status, 200);
  const firstUrl = first.json.data.avatar_url;
  assert.match(firstUrl, /^http:\/\/127\.0\.0\.1:\d+\/uploads\/public\/avatars\/.+\.png$/);
  assert.equal(first.json.data.nim, '2411522010');
  assert.ok(Array.isArray(first.json.data.managed_ukm));

  // Berkas tersaji publik.
  const served = await fetch(firstUrl);
  assert.equal(served.status, 200);
  assert.ok(fs.existsSync(diskPathOf(firstUrl)));

  // /me dan login ikut mengembalikan foto.
  assert.equal((await me()).data.avatar_url, firstUrl);
  const login = await fetch(`${baseUrl}/auth/login`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ identifier: '2411522010', password: 'password123' }),
  });
  assert.equal((await json(login)).data.user.avatar_url, firstUrl);

  // Ganti foto: berkas lama dihapus dari disk.
  const second = await putAvatar(PNG_1X1, 'baru.jpg', { type: 'image/jpeg' });
  assert.equal(second.status, 200);
  const secondUrl = second.json.data.avatar_url;
  assert.notEqual(secondUrl, firstUrl);
  assert.ok(!fs.existsSync(diskPathOf(firstUrl)));
  assert.ok(fs.existsSync(diskPathOf(secondUrl)));

  // Hapus foto: null dan berkas hilang; panggilan ulang tetap 200.
  const del = await fetch(`${baseUrl}/me/avatar`, {
    method: 'DELETE',
    headers: { Authorization: `Bearer ${token}` },
  });
  assert.equal(del.status, 200);
  assert.equal((await json(del)).data.avatar_url, null);
  assert.ok(!fs.existsSync(diskPathOf(secondUrl)));
  const delAgain = await fetch(`${baseUrl}/me/avatar`, {
    method: 'DELETE',
    headers: { Authorization: `Bearer ${token}` },
  });
  assert.equal(delAgain.status, 200);
});

test('Foto profil: menolak berkas kosong, bukan gambar, dan terlalu besar', async () => {
  const empty = await putAvatar(null);
  assert.equal(empty.status, 422);
  assert.equal(empty.json.error.code, 'VALIDATION_ERROR');
  assert.ok(empty.json.error.fields.avatar);

  const avatarDir = path.join(env.uploadsPublicDir, 'avatars');
  const countFiles = () => (fs.existsSync(avatarDir) ? fs.readdirSync(avatarDir).length : 0);
  const filesBefore = countFiles();

  const notImage = await putAvatar(Buffer.from('<script>alert(1)</script>'), 'x.html', {
    type: 'text/html',
  });
  assert.equal(notImage.status, 415);
  assert.equal(notImage.json.error.code, 'UNSUPPORTED_FILE_TYPE');

  const tooBig = await putAvatar(Buffer.alloc(2 * 1024 * 1024 + 1), 'besar.png');
  assert.equal(tooBig.status, 413);
  assert.equal(tooBig.json.error.code, 'FILE_TOO_LARGE');
  assert.match(tooBig.json.error.message, /2 MB/);

  // Berkas yang ditolak tidak tertinggal di disk.
  assert.equal(countFiles(), filesBefore);

  // Field salah nama -> 400.
  const wrongField = await putAvatar(PNG_1X1, 'a.png', { field: 'foto' });
  assert.equal(wrongField.status, 400);

  // Foto tidak berubah setelah semua penolakan.
  assert.equal((await me()).data.avatar_url, null);
});
