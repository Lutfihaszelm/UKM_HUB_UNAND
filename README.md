# UKM Hub Unand

Tugas besar Pemrograman Mobile, Kelompok 2. Mahasiswa memakai aplikasi mobile untuk melihat UKM, feed postingan, berinteraksi, dan mendaftar open recruitment. Pengurus UKM memakai website admin.

## Isi repo

| Folder | Isi | Teknologi |
| --- | --- | --- |
| `mobile/` | Aplikasi untuk mahasiswa | Flutter |
| `backend/` | REST API `/api/v1` untuk mobile dan website admin | Node.js, Express, PostgreSQL |
| `admin-web/` | Website pengurus UKM (belum dibuat) | React |
| `docs/` | PRD, kontrak API dan database (`api-contract.md`), detail Modul 3 (`modul3.md`) | |
| `design/` | Desain UI (tidak disimpan di repo; dibagikan lewat jalur tim) | |

Ketiga proyek hanya berkomunikasi lewat API yang dijelaskan di `docs/api-contract.md`. Bila kontrak berubah, perbarui dokumen dan semua sisi yang terdampak dalam satu pull request.

## Menjalankan

**Backend** (lihat `backend/README.md` untuk detail dan akun uji):

```bash
cd backend
cp .env.example .env      # isi password PostgreSQL
npm install
npm run db:reset
npm run dev               # http://localhost:3000/api/v1
```

**Aplikasi mobile:**

```bash
cd mobile
flutter pub get
flutter analyze
flutter test
flutter run               # Android memakai server bersama di Railway
# server lokal: tambahkan --dart-define=API_BASE_URL=http://10.0.2.2:3000/api/v1
```

Di HP fisik, arahkan ke IP laptop: `flutter run --dart-define=API_BASE_URL=http://192.168.x.x:3000/api/v1`.

Buka folder `mobile/` (bukan root repo) di Android Studio agar proyek Flutter dikenali.

## Pembagian modul

| Modul | Pemilik | Lokasi utama di `mobile/lib/` |
| --- | --- | --- |
| 1. Direktori dan feed UKM | Aldo | `ui/jelajahi_ukm/` |
| 2. Interaksi sosial | Farrel | `ui/home/`, `ui/post_detail/` |
| 3. Open recruitment | Lutfi | `ui/oprec/` |
