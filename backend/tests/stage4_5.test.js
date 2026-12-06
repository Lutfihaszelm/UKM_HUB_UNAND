const fs = require('fs');
const path = require('path');
const { test, before, after } = require('node:test');
const assert = require('node:assert/strict');
const app = require('../src/app');
const db = require('../src/config/db');
const env = require('../src/config/env');

let server;
let baseUrl;
let aldoToken;
let farrelToken;
let lutfiToken;
let superadminToken;

const POST_WORKSHOP_ID = '20000000-0000-4000-8000-000000000001';
const OPREC_NEO_ID = '20000000-0000-4000-8000-000000000002';
const OPREC_CLOSED_ID = '20000000-0000-4000-8000-000000000009';
const UKM_NEO_ID = '10000000-0000-4000-8000-000000000007';
const SLOT_NEO_KTM = '40000000-0000-4000-8000-000000000004';
const SLOT_NEO_PORTO = '40000000-0000-4000-8000-000000000005';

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

  const contentType = res.headers.get('content-type') || '';
  if (contentType.includes('application/json')) {
    const json = await res.json();
    return { status: res.status, json, headers: res.headers };
  }
  const buf = Buffer.from(await res.arrayBuffer());
  return { status: res.status, buffer: buf, headers: res.headers };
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

  aldoToken = await login('2411522013', 'password123');
  farrelToken = await login('2411521002', 'password123');
  lutfiToken = await login('2411522010', 'password123');
  superadminToken = await login('2400000001', 'admin12345');
});

after(async () => {
  if (server) server.close();
  await db.pool.end();
});

test('Tahap 4: Modul 2 Like Post, Komentar Berjenjang, organizer badge, Report, & Notifikasi comment_reply', async () => {
  // 1. PUT & DELETE /posts/:id/like idempoten
  const like1 = await api(`/posts/${POST_WORKSHOP_ID}/like`, {
    method: 'PUT',
    token: lutfiToken,
  });
  const like2 = await api(`/posts/${POST_WORKSHOP_ID}/like`, {
    method: 'PUT',
    token: lutfiToken,
  });
  assert.equal(like1.status, 200);
  assert.equal(like2.status, 200);
  assert.equal(like2.json.data.liked, true);
  assert.equal(like2.json.data.like_count, 3);

  const unlike = await api(`/posts/${POST_WORKSHOP_ID}/like`, {
    method: 'DELETE',
    token: lutfiToken,
  });
  assert.equal(unlike.status, 200);
  assert.equal(unlike.json.data.liked, false);
  assert.equal(unlike.json.data.like_count, 2);

  // 2. Aldo membuat komentar tingkat atas
  const topCom = await api(`/posts/${POST_WORKSHOP_ID}/comments`, {
    method: 'POST',
    token: aldoToken,
    body: { content: 'Apakah laptop wajib bawa sendiri saat workshop berlangsung?', reply_to_id: null },
  });
  assert.equal(topCom.status, 201);
  assert.equal(topCom.json.data.author.is_organizer, false);
  assert.equal(topCom.json.data.is_mine, true);
  const topCommentId = topCom.json.data.id;

  // 3. Lutfi (pengurus Neo Telemetri) membalas komentar Aldo -> is_organizer = true + notif comment_reply
  const replyCom = await api(`/posts/${POST_WORKSHOP_ID}/comments`, {
    method: 'POST',
    token: lutfiToken,
    body: {
      content: 'Iya betul, disarankan membawa laptop yang sudah terpasang Flutter SDK ya!',
      reply_to_id: topCommentId,
    },
  });
  assert.equal(replyCom.status, 201);
  assert.equal(replyCom.json.data.author.is_organizer, true);
  assert.equal(replyCom.json.data.author.display_name, 'Neo Telemetri');
  assert.equal(replyCom.json.data.parent_id, topCommentId);
  assert.equal(replyCom.json.data.reply_to.display_name, 'Aldo Septia Elvawan');

  // Cek notifikasi comment_reply otomatis muncul untuk Aldo
  const aldoNotifs = await api('/notifications?type=comment_reply', {
    token: aldoToken,
  });
  assert.equal(aldoNotifs.status, 200);
  assert.ok(
    aldoNotifs.json.data.some((n) => n.ref_id === replyCom.json.data.id)
  );

  // 4. PATCH /comments/:id oleh pemilik (200) vs bukan pemilik (403)
  const forbiddenEdit = await api(`/comments/${topCommentId}`, {
    method: 'PATCH',
    token: farrelToken,
    body: { content: 'Coba ubah komentar orang lain' },
  });
  assert.equal(forbiddenEdit.status, 403);

  const okEdit = await api(`/comments/${topCommentId}`, {
    method: 'PATCH',
    token: aldoToken,
    body: { content: 'Apakah laptop wajib bawa sendiri saat workshop berlangsung nanti?' },
  });
  assert.equal(okEdit.status, 200);
  assert.ok(okEdit.json.data.edited_at !== null);

  // 5. Like komentar & Report komentar (201 pertama, 200 saat diulang)
  const cLike = await api(`/comments/${topCommentId}/like`, {
    method: 'PUT',
    token: farrelToken,
  });
  assert.equal(cLike.status, 200);
  assert.equal(cLike.json.data.like_count, 1);

  const rep1 = await api(`/comments/${topCommentId}/report`, {
    method: 'POST',
    token: farrelToken,
    body: { reason: 'tidak_relevan' },
  });
  const rep2 = await api(`/comments/${topCommentId}/report`, {
    method: 'POST',
    token: farrelToken,
    body: { reason: 'tidak_relevan' },
  });
  assert.equal(rep1.status, 201);
  assert.equal(rep2.status, 200);

  // Admin melihat laporan komentar (A10) dan menandai selesai (A11)
  const adminReports = await api('/admin/comment-reports', {
    token: lutfiToken,
  });
  assert.equal(adminReports.status, 200);
  assert.ok(adminReports.json.data.some((r) => r.id === rep1.json.data.id));

  const resolveRep = await api(`/admin/comment-reports/${rep1.json.data.id}`, {
    method: 'PATCH',
    token: lutfiToken,
    body: { resolved: true },
  });
  assert.equal(resolveRep.status, 200);
  assert.equal(resolveRep.json.data.resolved, true);

  // 6. Hapus komentar induk -> balasan & laporan terhapus cascade
  const delCom = await api(`/comments/${topCommentId}`, {
    method: 'DELETE',
    token: aldoToken,
  });
  assert.equal(delCom.status, 204);

  await db.query(
    "DELETE FROM notifications WHERE type = 'comment_reply' AND ref_id = $1",
    [replyCom.json.data.id]
  );
});

test('Tahap 5: Modul 3 Oprec Upload per Slot, Soft-Cancel, Daftar Ulang, & Seleksi Admin (A12-A15)', async () => {
  // 1. GET /oprec?status=open (2 oprec) & ?status=closed (1 oprec)
  const openList = await api('/oprec?status=open', { token: aldoToken });
  assert.equal(openList.status, 200);
  assert.equal(openList.json.meta.total, 2);

  const closedList = await api('/oprec?status=closed', { token: aldoToken });
  assert.equal(closedList.status, 200);
  assert.equal(closedList.json.meta.total, 1);

  // 2. Daftar ke oprec yang sudah tutup -> 409 OPREC_CLOSED
  const closedFd = new FormData();
  closedFd.set('full_name', 'Aldo Septia Elvawan');
  closedFd.set('nim', '2411522013');
  closedFd.set('prodi', 'Sistem Informasi');
  closedFd.set('whatsapp', '081234567001');
  closedFd.set('motivation', 'Saya sangat tertarik bergabung di divisi videografi kampus.');
  const closedAttempt = await api(`/oprec/${OPREC_CLOSED_ID}/registrations`, {
    method: 'POST',
    token: aldoToken,
    body: closedFd,
  });
  assert.equal(closedAttempt.status, 409);
  assert.equal(closedAttempt.json.error.code, 'OPREC_CLOSED');

  // 3. Unggah berkas dengan jenis salah (PDF ke slot KTM yang meminta image) -> 415 UNSUPPORTED_FILE_TYPE
  const badMimeFd = new FormData();
  badMimeFd.set('full_name', 'Aldo Septia Elvawan');
  badMimeFd.set('nim', '2411522013');
  badMimeFd.set('prodi', 'Sistem Informasi');
  badMimeFd.set('whatsapp', '081234567001');
  badMimeFd.set('motivation', 'Saya ingin belajar dan berkontribusi penuh di Neo Telemetri.');
  badMimeFd.set(
    `files[${SLOT_NEO_KTM}]`,
    new Blob([Buffer.from('%PDF-1.4 dummy')], { type: 'application/pdf' }),
    'ktm-salah.pdf'
  );
  badMimeFd.set(
    `files[${SLOT_NEO_PORTO}]`,
    new Blob([Buffer.from('%PDF-1.4 dummy')], { type: 'application/pdf' }),
    'cv.pdf'
  );
  const badMimeRes = await api(`/oprec/${OPREC_NEO_ID}/registrations`, {
    method: 'POST',
    token: aldoToken,
    body: badMimeFd,
  });
  assert.equal(badMimeRes.status, 415);
  assert.equal(badMimeRes.json.error.code, 'UNSUPPORTED_FILE_TYPE');

  // 4. Pendaftaran valid (KTM PNG + Portofolio PDF) -> 201 Created
  const makeValidForm = () => {
    const fd = new FormData();
    fd.set('full_name', 'Aldo Septia Elvawan');
    fd.set('nim', '2411522013');
    fd.set('prodi', 'Sistem Informasi');
    fd.set('whatsapp', '081234567001');
    fd.set(
      'motivation',
      'Saya ingin mengembangkan keahlian pemrograman mobile dan backend bersama Neo Telemetri.'
    );
    fd.set(
      `files[${SLOT_NEO_KTM}]`,
      new Blob([Buffer.from([0x89, 0x50, 0x4e, 0x47])], { type: 'image/png' }),
      'ktm-aldo.png'
    );
    fd.set(
      `files[${SLOT_NEO_PORTO}]`,
      new Blob([Buffer.from('%PDF-1.4 portofolio')], {
        type: 'application/pdf',
      }),
      'portofolio-aldo.pdf'
    );
    return fd;
  };

  const reg1 = await api(`/oprec/${OPREC_NEO_ID}/registrations`, {
    method: 'POST',
    token: aldoToken,
    body: makeValidForm(),
  });
  assert.equal(reg1.status, 201);
  assert.equal(reg1.json.data.status, 'menunggu');
  assert.equal(reg1.json.data.can_modify, true);
  assert.equal(reg1.json.data.files.length, 2);
  const firstRegId = reg1.json.data.id;

  // 5. Daftar lagi saat masih aktif -> 409 ALREADY_REGISTERED
  const dupReg = await api(`/oprec/${OPREC_NEO_ID}/registrations`, {
    method: 'POST',
    token: aldoToken,
    body: makeValidForm(),
  });
  assert.equal(dupReg.status, 409);
  assert.equal(dupReg.json.error.code, 'ALREADY_REGISTERED');

  // 6. Soft-cancel pendaftaran pertama (DELETE -> 204), lalu daftar ulang HARUS BISA (partial unique index!)
  const cancelRes = await api(`/registrations/${firstRegId}`, {
    method: 'DELETE',
    token: aldoToken,
  });
  assert.equal(cancelRes.status, 204);

  const reg2 = await api(`/oprec/${OPREC_NEO_ID}/registrations`, {
    method: 'POST',
    token: aldoToken,
    body: makeValidForm(),
  });
  assert.equal(reg2.status, 201);
  const activeRegId = reg2.json.data.id;

  // 7. PATCH /registrations/:id mengubah prodi saat masih menunggu
  const patchFd = new FormData();
  patchFd.set('prodi', 'Sistem Informasi (S1)');
  const patched = await api(`/registrations/${activeRegId}`, {
    method: 'PATCH',
    token: aldoToken,
    body: patchFd,
  });
  assert.equal(patched.status, 200);
  assert.equal(patched.json.data.prodi, 'Sistem Informasi (S1)');

  // 8. NFR-04: Unduh berkas privat hanya boleh oleh pemilik atau admin UKM terkait
  const fileId = reg2.json.data.files[0].id;
  const farrelDownload = await api(
    `/registrations/${activeRegId}/files/${fileId}`,
    { token: farrelToken }
  );
  assert.equal(farrelDownload.status, 403);

  const ownerDownload = await api(
    `/registrations/${activeRegId}/files/${fileId}`,
    { token: aldoToken }
  );
  assert.equal(ownerDownload.status, 200);
  assert.ok(ownerDownload.buffer.length > 0);

  const adminDownload = await api(
    `/admin/registrations/${activeRegId}/files/${fileId}`,
    { token: lutfiToken }
  );
  assert.equal(adminDownload.status, 200);

  // 9. Proteksi A6 (409 SLOT_HAS_FILES) & A7 (409 HAS_REGISTRATIONS) saat sudah ada pendaftar
  const tryDeleteSlot = await api(`/admin/posts/${OPREC_NEO_ID}`, {
    method: 'PATCH',
    token: lutfiToken,
    body: { required_files: [] },
  });
  assert.equal(tryDeleteSlot.status, 409);
  assert.equal(tryDeleteSlot.json.error.code, 'SLOT_HAS_FILES');

  const tryDeleteOprec = await api(`/admin/posts/${OPREC_NEO_ID}`, {
    method: 'DELETE',
    token: lutfiToken,
  });
  assert.equal(tryDeleteOprec.status, 409);
  assert.equal(tryDeleteOprec.json.error.code, 'HAS_REGISTRATIONS');

  // 10. Admin mengubah status pendaftaran (A15):
  // - Lompat menunggu -> diterima harus ditolak 409 INVALID_TRANSITION
  const badTrans = await api(`/admin/registrations/${activeRegId}/status`, {
    method: 'PATCH',
    token: lutfiToken,
    body: { status: 'diterima' },
  });
  assert.equal(badTrans.status, 409);
  assert.equal(badTrans.json.error.code, 'INVALID_TRANSITION');

  // - Transisi valid menunggu -> seleksi + notifikasi registration_status untuk Aldo
  const okTrans = await api(`/admin/registrations/${activeRegId}/status`, {
    method: 'PATCH',
    token: lutfiToken,
    body: { status: 'seleksi', note: 'Berkas lengkap, lanjut verifikasi panitia.' },
  });
  assert.equal(okTrans.status, 200);
  assert.equal(okTrans.json.data.status, 'seleksi');
  assert.equal(okTrans.json.data.can_modify, false);

  // Mahasiswa tidak boleh lagi membatalkan setelah status seleksi -> 409 REGISTRATION_LOCKED
  const lockedCancel = await api(`/registrations/${activeRegId}`, {
    method: 'DELETE',
    token: aldoToken,
  });
  assert.equal(lockedCancel.status, 409);
  assert.equal(lockedCancel.json.error.code, 'REGISTRATION_LOCKED');

  // Cek notifikasi registration_status diterima oleh Aldo
  const regNotifs = await api('/notifications?type=registration_status', {
    token: aldoToken,
  });
  assert.equal(regNotifs.status, 200);
  assert.ok(regNotifs.json.data.some((n) => n.ref_id === activeRegId));

  // Bersihkan berkas & baris pendaftaran uji agar DB kembali ke kondisi seed awal
  const savedFiles = await db.query(
    'SELECT file_path FROM oprec_registration_files WHERE registration_id = ANY($1::uuid[])',
    [[firstRegId, activeRegId]]
  );
  await db.query(
    'DELETE FROM oprec_registrations WHERE id = ANY($1::uuid[])',
    [[firstRegId, activeRegId]]
  );
  await db.query(
    "DELETE FROM notifications WHERE type = 'registration_status' AND ref_id = $1",
    [activeRegId]
  );
  for (const f of savedFiles.rows) {
    const p = path.join(env.uploadsPrivateDir, f.file_path);
    if (fs.existsSync(p)) fs.unlinkSync(p);
  }
});

test('Tahap 5: Website Admin CRUD UKM & Postingan + Notifikasi new_post (A1-A8)', async () => {
  // 1. A1 GET /admin/ukm: Lutfi mengelola 2 UKM, Superadmin mengelola 20 UKM, Aldo ditolak 403
  const aldoAdmin = await api('/admin/ukm', { token: aldoToken });
  assert.equal(aldoAdmin.status, 403);

  const lutfiAdmin = await api('/admin/ukm', { token: lutfiToken });
  assert.equal(lutfiAdmin.status, 200);
  assert.equal(lutfiAdmin.json.meta.total, 2);

  const superUkm = await api('/admin/ukm?limit=50', { token: superadminToken });
  assert.equal(superUkm.status, 200);
  assert.equal(superUkm.json.meta.total, 20);

  // 2. A5 POST /admin/posts oleh Lutfi di Neo Telemetri -> otomatis mengirim notifikasi new_post ke Aldo & Farrel
  const newPostRes = await api('/admin/posts', {
    method: 'POST',
    token: lutfiToken,
    body: {
      ukm_id: UKM_NEO_ID,
      category: 'pengumuman',
      badge: 'Info Penting',
      title: 'Pengumuman Jadwal Tech Talk Mingguan',
      description: 'Tech talk mingguan Neo Telemetri diadakan Jumat sore di Gedung PKM.',
      content: 'Seluruh anggota dan simpatisan diundang hadir pada sesi Tech Talk Jumat sore.',
      location: 'Gedung PKM Lt. 2',
      tags: ['#TechTalk', '#NeoTelemetri'],
    },
  });
  assert.equal(newPostRes.status, 201);
  const createdPostId = newPostRes.json.data.id;

  // Pastikan notifikasi new_post masuk untuk follower (Aldo)
  const newPostNotifs = await api('/notifications?type=new_post', {
    token: aldoToken,
  });
  assert.equal(newPostNotifs.status, 200);
  assert.ok(newPostNotifs.json.data.some((n) => n.post_id === createdPostId));

  // 3. A7 DELETE /admin/posts/:id menghapus post tersebut (dan otomatis cascade menghapus notifikasinya)
  const delPost = await api(`/admin/posts/${createdPostId}`, {
    method: 'DELETE',
    token: lutfiToken,
  });
  assert.equal(delPost.status, 204);
});
