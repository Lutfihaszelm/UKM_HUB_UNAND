# Backend REST API — UKM Hub Unand

Server REST API untuk aplikasi mobile **UKM Hub Unand** (Modul 1, 2, 3) dan **Website Admin UKM**, dibangun menggunakan **Node.js + Express + PostgreSQL (`pg` SQL murni)** tanpa Firebase sesuai spesifikasi di `../docs/api-contract.md` dan `../docs/modul3.md`.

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
| `npm run db:migrate` | Membuat database (bila belum ada) & mengeksekusi DDL `schema.sql` |
| `npm run db:seed` | Menyalin aset gambar publik & mengisi data awal (20 UKM, 13 post, 3 oprec, akun uji) |
| `npm run db:reset` | Mereset ulang seluruh skema database & menjalankan ulang *seed data* |
| `npm test` | Menjalankan pengujian otomatis ke seluruh modul API. Test memeriksa jumlah data seed (mis. 20 UKM, 13 post), jadi jalankan `npm run db:reset` dulu bila database sudah dipakai untuk demo |

## Akun Uji Bawaan (`seed.js`)

| Peran | NIM | Email | Password | Keterangan |
| :--- | :--- | :--- | :--- | :--- |
| Mahasiswa 1 | `2411522013` | `aldo@student.unand.ac.id` | `password123` | Follow AIESEC & Neo Telemetri |
| Mahasiswa 2 | `2411521002` | `farrel@student.unand.ac.id` | `password123` | Mahasiswa biasa |
| Pengurus UKM | `2411522010` | `lutfi@student.unand.ac.id` | `password123` | Admin AIESEC & Neo Telemetri (`ukm_admins`) |
| Superadmin | `2400000001` | `superadmin@unand.ac.id` | `admin12345` | `is_superadmin = true` (mengelola seluruh UKM) |
