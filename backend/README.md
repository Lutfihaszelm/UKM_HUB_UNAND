# Backend REST API — UKM Hub Unand

Server REST API untuk aplikasi mobile **UKM Hub Unand** (Modul 1, 2, 3) dan **Website Admin UKM**, dibangun menggunakan **Node.js + Express + PostgreSQL (`pg` SQL murni)** tanpa Firebase untuk penyimpanan data (FCM hanya untuk notifikasi), sesuai spesifikasi di `../docs/api-contract.md` dan `../docs/modul3.md`.

## Persiapan Cepat (Sekali Jalan)

1. Salin `.env.example` menjadi `.env` dan sesuaikan password PostgreSQL lokal:
   ```bash
   cp .env.example .env
   ```
2. Instal dependensi, buat skema 16 tabel, dan isi *seed data* awal:
   ```bash
   npm install
   npm run db:reset
   ```
3. Jalankan server API:
   ```bash
   npm run dev
   ```
   - **Laptop / Postman / Website Admin:** `http://localhost:3000/api/v1`
   - **Emulator Android Flutter:** `http://10.0.2.2:3000/api/v1`

## Perintah Penting

| Perintah | Fungsi |
| :--- | :--- |
| `npm run dev` | Menjalankan server mode pengembangan (`--watch`) |
| `npm start` | Menjalankan server produksi |
| `npm run db:migrate` | Membuat database (bila belum ada) & mengeksekusi DDL `schema.sql`. Pada database yang sudah berisi data, hanya menjalankan migrasi tambahan yang aman diulang (`fcm.sql`, `avatar.sql`) tanpa menghapus data. Migrasi tambahan ini juga dijalankan otomatis setiap `npm start` (daftar berkasnya di `src/db/incremental.js`) |
| `npm run db:seed` | Menyalin aset gambar publik & mengisi data awal (20 UKM, 13 post, 3 oprec, akun uji) |
| `npm run db:reset` | Mereset ulang seluruh skema database & menjalankan ulang *seed data* |
| `npm test` | Menjalankan pengujian otomatis ke seluruh modul API. Test memeriksa jumlah data seed (mis. 20 UKM, 13 post), jadi jalankan `npm run db:reset` dulu bila database sudah dipakai untuk demo |

### Menjalankan test tanpa menghapus data demo

`npm test` memakai database yang tertulis di `.env`. Agar data di `ukm_hub_unand` tetap utuh, arahkan test ke database terpisah (dibuat otomatis oleh `db:reset`):

```powershell
# PowerShell
$env:DB_NAME="ukm_hub_unand_test"; npm run db:reset; npm test; Remove-Item Env:DB_NAME
```

```bash
# Git Bash
DB_NAME=ukm_hub_unand_test npm run db:reset && DB_NAME=ukm_hub_unand_test npm test
```

## Aturan Tambahan di Luar Teks Kontrak (keputusan tim, 9 Des 2026)

- **Post terjadwal.** Post dengan `published_at` di masa depan belum muncul di endpoint mobile (feed, detail, oprec, like, komentar) dan notifikasi `new_post`-nya baru terlihat saat waktu tayang. Website admin (A4) tetap menampilkannya.
- **Oprec belum dibuka.** Mendaftar sebelum `open_at` ditolak `409 OPREC_CLOSED` dengan pesan "Pendaftaran belum dibuka.", dan `GET /oprec?status=open` hanya berisi oprec yang `open_at <= sekarang <= close_at`.
- Keduanya diuji di `tests/stage6_jadwal.test.js`.

## Akun Uji Bawaan (`seed.js`)

| Peran | NIM | Email | Password | Keterangan |
| :--- | :--- | :--- | :--- | :--- |
| Mahasiswa 1 | `2411522013` | `aldo@student.unand.ac.id` | `password123` | Follow AIESEC & Neo Telemetri |
| Mahasiswa 2 | `2411521002` | `farrel@student.unand.ac.id` | `password123` | Follow AIESEC & Neo Telemetri |
| Pengurus UKM | `2411522010` | `lutfi@student.unand.ac.id` | `password123` | Admin AIESEC & Neo Telemetri (`ukm_admins`) |
| Superadmin | `2400000001` | `superadmin@unand.ac.id` | `admin12345` | `is_superadmin = true` (mengelola seluruh UKM) |
