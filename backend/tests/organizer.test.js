const { test, before, after } = require('node:test');
const assert = require('node:assert/strict');
const app = require('../src/app');
const db = require('../src/config/db');

let server;
let baseUrl;
const tokens = {};

const PNG = Buffer.from(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
  'base64'
);

async function api(path, { method = 'GET', token, body } = {}) {
  const headers = { Authorization: `Bearer ${token}` };
  const res = await fetch(`${baseUrl}${path}`, { method, headers, body });
  const text = await res.text();
  return { status: res.status, json: text ? JSON.parse(text) : null };
}

async function login(identifier, password) {
  const res = await fetch(`${baseUrl}/auth/login`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ identifier, password }),
  });
  return (await res.json()).data.token;
}

function validForm(oprec, name) {
  const form = new FormData();
  form.set('full_name', name);
  form.set('nim', '2411522010');
  form.set('prodi', 'Sistem Informasi');
  form.set('whatsapp', '081234567003');
  form.set('motivation', 'Saya ingin bergabung dan berkontribusi di UKM ini.');
  for (const slot of oprec.required_files) {
    const image = slot.accept === 'image';
    form.set(
      `files[${slot.id}]`,
      new Blob([image ? PNG : Buffer.from('%PDF-1.4 uji')], {
        type: image ? 'image/png' : 'application/pdf',
      }),
      image ? 'berkas.png' : 'berkas.pdf'
    );
  }
  return form;
}

before(async () => {
  server = app.listen(0);
  baseUrl = `http://127.0.0.1:${server.address().port}/api/v1`;
  tokens.lutfi = await login('2411522010', 'password123');
  tokens.aldo = await login('2411522013', 'password123');
  tokens.superadmin = await login('2400000001', 'admin12345');
});

after(async () => {
  if (server) server.close();
  await db.pool.end();
});

test('Oprec menandai is_organizer untuk pengurus UKM dan superadmin', async () => {
  const forLutfi = (await api('/oprec', { token: tokens.lutfi })).json.data;
  const flags = Object.fromEntries(forLutfi.map((o) => [o.ukm.name, o.is_organizer]));
  assert.equal(flags['AIESEC'], true);
  assert.equal(flags['Neo Telemetri'], true);
  assert.equal(flags['Andalas Sinematografi'], false);

  const forAldo = (await api('/oprec', { token: tokens.aldo })).json.data;
  assert.ok(forAldo.length > 0);
  assert.ok(forAldo.every((o) => o.is_organizer === false));

  const forAdmin = (await api('/oprec', { token: tokens.superadmin })).json.data;
  assert.ok(forAdmin.every((o) => o.is_organizer === true));

  const aiesec = forLutfi.find((o) => o.ukm.name === 'AIESEC');
  const detail = await api(`/oprec/${aiesec.id}`, { token: tokens.lutfi });
  assert.equal(detail.json.data.is_organizer, true);
  const detailAldo = await api(`/oprec/${aiesec.id}`, { token: tokens.aldo });
  assert.equal(detailAldo.json.data.is_organizer, false);
});

test('Pengurus dan superadmin ditolak saat mendaftar ke oprec UKM yang dikelola', async () => {
  const open = (await api('/oprec?status=open', { token: tokens.lutfi })).json.data;
  const aiesec = open.find((o) => o.ukm.name === 'AIESEC');

  for (const who of ['lutfi', 'superadmin']) {
    const res = await api(`/oprec/${aiesec.id}/registrations`, {
      method: 'POST',
      token: tokens[who],
      body: validForm(aiesec, `Uji ${who}`),
    });
    assert.equal(res.status, 409, who);
    assert.equal(res.json.error.code, 'ALREADY_ORGANIZER');
    assert.equal(
      res.json.error.message,
      'Kamu pengurus UKM ini, jadi tidak perlu mendaftar.'
    );
  }

  const mine = (await api('/registrations', { token: tokens.lutfi })).json.data;
  assert.equal(mine.filter((r) => r.post_id === aiesec.id).length, 0);
});
