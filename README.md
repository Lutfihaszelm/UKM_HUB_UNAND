# UKM Hub Unand

Tugas besar Pemrograman Mobile, Kelompok 2. Mahasiswa memakai aplikasi mobile untuk melihat UKM, membaca feed postingan, berinteraksi (like, komentar, bagikan), dan mendaftar open recruitment. Pengurus UKM mengelola UKM, postingan, dan status pendaftaran lewat website admin.

## Fitur

| Modul | Pemilik | Isi |
| --- | --- | --- |
| 1. Direktori dan feed UKM | Aldo | Jelajahi dan cari UKM, profil UKM, ikuti UKM, feed postingan |
| 2. Interaksi sosial | Farrel | Like, komentar dan balasan, laporkan komentar, bagikan postingan |
| 3. Open recruitment | Lutfi | Daftar oprec (cari, filter dibuka/ditutup), formulir dengan unggah berkas per slot (kamera dan file picker), Pendaftaran Saya dengan garis waktu status, ubah dan batal pendaftaran |

Fitur bersama:

- **Akun:** login dengan email atau NIM, aktivasi akun dari aplikasi, foto profil dan nama tersimpan di server.
- **Notifikasi:** push lewat Firebase Cloud Messaging (FCM). Misalnya saat pengurus mengubah status pendaftaran, notifikasi masuk dan saat ditekan membuka Detail Pendaftaran, baik aplikasi sedang terbuka, di latar belakang, maupun tertutup.
- **Offline:** daftar oprec dan Pendaftaran Saya disimpan di SQLite. Bila HP tidak bisa terhubung ke server, data tersimpan tetap tampil dengan banner "data tersimpan".

Data utama disimpan di server (PostgreSQL). Firebase hanya dipakai untuk notifikasi.

## Isi repo

| Folder | Isi | Teknologi |
| --- | --- | --- |
| `mobile/` | Aplikasi untuk mahasiswa | Flutter, Riverpod, Dio, sqflite, firebase_messaging |
| `backend/` | REST API `/api/v1` untuk mobile dan website admin | Node.js, Express, PostgreSQL, firebase-admin |
| `admin-web/` | Website pengurus UKM: halaman dipisah per modul untuk demo (lihat `admin-web/README.md`) | React, Vite |
| `docs/` | PRD, kontrak API dan database (`api-contract.md`, acuan utama), detail Modul 3 (`modul3.md`), panduan demo (`panduan-demo.md`) | |
| `tools/` | Skrip bantu, mis. mengubah status pendaftaran sebagai pengurus untuk demo notifikasi | PowerShell |

Ketiga proyek hanya berkomunikasi lewat API di `docs/api-contract.md`. Bila kontrak berubah, perbarui dokumen dan semua sisi yang terdampak dalam satu pull request.

Tidak disimpan di repo: folder `design/` (desain UI) dan slide praktikum `docs/*.pptx`. Keduanya dibagikan lewat jalur tim. `INTEGRASI.md` adalah catatan integrasi 18 Okt 2026 dengan struktur folder lama, sebelum perombakan 9 Des 2026.

## Persiapan

**Konfigurasi Firebase** tidak ada di git karena berisi identitas project. Minta berkasnya ke anggota tim lewat jalur privat, lalu taruh di:

| Berkas | Lokasi |
| --- | --- |
| `firebase_options.dart` | `mobile/lib/` |
| `google-services.json` | `mobile/android/app/` |

Keduanya sudah diabaikan `mobile/.gitignore`. Jangan simpan di folder lain seperti `docs/`. Tanpa `firebase_options.dart`, `flutter analyze` melaporkan error di `main.dart`.

**Backend lokal** membutuhkan PostgreSQL dan berkas `backend/.env` (salin dari `.env.example`).

## Menjalankan

**Aplikasi mobile** (jalankan dari folder `mobile/`):

```bash
cd mobile
flutter pub get
flutter run               # Android memakai server bersama di Railway
```

Memakai server lokal:

```bash
# Emulator Android
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000/api/v1
# HP fisik di Wi-Fi yang sama dengan laptop
flutter run --dart-define=API_BASE_URL=http://<IP-laptop>:3000/api/v1
```

Setelah menambah plugin baru atau mengubah berkas Android (mis. `AndroidManifest.xml`), hentikan `flutter run` lalu jalankan ulang; hot restart tidak cukup. Di Android Studio, buka folder `mobile/`, bukan root repo.

**Backend** (detail dan akun uji di `backend/README.md`):

```bash
cd backend
cp .env.example .env      # isi password PostgreSQL
npm install
npm run db:reset          # buat tabel dan isi data awal
npm run dev               # http://localhost:3000/api/v1
```

**Website admin** (detail di `admin-web/README.md`):

```bash
cd admin-web
npm install
npm run dev               # http://localhost:5173, memakai server Railway
```

## Server bersama (Railway)

- Backend di Railway ter-deploy otomatis setiap ada merge ke `main`.
- Migrasi tambahan (mis. kolom baru) dijalankan otomatis saat server start, tanpa menghapus data. Daftarnya ada di `backend/src/db/incremental.js`.
- **Jangan jalankan `npm run db:reset` ke database Railway**: semua data akan terhapus. Mengubah data di sana dilakukan lewat endpoint admin atau perintah SQL yang terarah.
- Berkas unggahan (foto profil, poster, berkas pendaftaran) disimpan di folder `uploads` yang dipasang sebagai Volume, supaya tidak hilang saat deploy ulang.

## Pengujian

```bash
cd mobile
flutter analyze           # harus bersih
flutter test
```

```powershell
# Backend, ke database test terpisah supaya data demo aman
cd backend
$env:DB_NAME="ukm_hub_unand_test"; npm run db:reset; npm test; Remove-Item Env:DB_NAME
```

## Struktur kode mobile

Pola MVVM dengan lapisan di `mobile/lib/`:

| Folder | Isi |
| --- | --- |
| `ui/<fitur>/widgets/` | View: layar dan widget, hanya menampilkan state |
| `ui/<fitur>/view_models/` | ViewModel: Riverpod `Notifier`/`AsyncNotifier` yang memanggil repository |
| `domain/models/` | Model data dan pemetaan JSON |
| `data/repositories/`, `data/services/` | Akses server (Dio), SQLite, penyimpanan lokal, notifikasi |
| `config/` | Provider Riverpod dan konfigurasi API |
| `routing/` | Rute halaman |

Lokasi tiap modul: Modul 1 di `ui/jelajahi_ukm/`, Modul 2 di `ui/home/` dan `ui/post_detail/`, Modul 3 di `ui/oprec/`.

## Alur kerja

1. Buat branch dari `main` untuk setiap perubahan, mis. `feat/...` atau `fix/...`.
2. Jalankan `flutter analyze` dan `flutter test` (serta test backend bila backend berubah).
3. Push branch, buat pull request ke `main`, lalu merge. Merge ke `main` langsung ter-deploy ke Railway.
4. Jangan commit `.env`, konfigurasi Firebase, `build/`, atau `.dart_tool/`. Perubahan akhir baris di `mobile/linux`, `mobile/macos`, dan `mobile/windows` yang muncul setelah perintah `flutter` tidak perlu di-commit.
