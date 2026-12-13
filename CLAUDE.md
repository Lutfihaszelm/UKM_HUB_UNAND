# UKM Hub Unand

Tugas besar mata kuliah Pemrograman Mobile (Kelompok 2). Mahasiswa memakai aplikasi mobile Flutter untuk melihat direktori UKM, feed postingan, berinteraksi (like, komentar, bagikan), dan mendaftar open recruitment. Pengelola UKM tidak memakai aplikasi ini; mereka memakai website admin.

## Monorepo
- `mobile/`: aplikasi Flutter. **Semua perintah `flutter` dijalankan dari folder ini.** Path `lib/...` di dokumen ini berarti `mobile/lib/...`.
- `backend/`: REST API Express + PostgreSQL (dibuat partner), melayani mobile dan website admin.
- `admin-web/`: website pengurus UKM, React, dibuat Lutfi. Sengaja sederhana karena tidak masuk penilaian. Belum dibuat.
- `docs/`: PRD, `api-contract.md`, `modul3.md`, slide praktikum. `design/`: desain UI (png), hanya di laptop masing-masing; diabaikan `.gitignore` root dan tidak di-commit.
- Ketiga proyek hanya berkomunikasi lewat API. Perubahan kontrak: perbarui `docs/` dan semua sisi terdampak dalam satu PR.

Pekerjaan di repo ini difokuskan ke **Modul 3 (Open Recruitment)**, milik Lutfi. Modul 1 (Direktori dan Feed) dan Modul 2 (Interaksi Sosial) milik anggota lain: jangan diubah kecuali benar-benar perlu dan bilang dulu.

## Dokumen acuan
- `docs/api-contract.md`: ERD, DDL PostgreSQL, dan seluruh endpoint (34 mobile + 15 admin; tambahan di luar nomor asli: 3a, 3b, 3c untuk foto dan nama profil, 30, 31 untuk perangkat FCM). **Acuan utama.**
- `docs/modul3.md`: detail Modul 3 (kolom, aturan bisnis, contoh request/response, antarmuka repository, tahapan kerja). Bila isinya bentrok dengan `api-contract.md`, pakai `api-contract.md`.
- Keduanya hasil ekspor dari dokumen di claude.ai. Bila kode perlu menyimpang dari kontrak, tanyakan dulu ke Lutfi; jangan ubah isi `docs/` sendiri.

## Stack
- Flutter, `flutter_riverpod`, `google_fonts`, `share_plus`, `file_picker`, `image_picker`, `shared_preferences`, `sqflite` + `path_provider` + `path` (cache offline Modul 3). Dev: `sqflite_common_ffi` untuk menguji SQLite di laptop.
- Backend (dibuat partner) ada di `backend/`: Express + PostgreSQL, REST di `/api/v1`, JWT Bearer. Cara menjalankan ada di `backend/README.md`. Seluruh 8 endpoint oprec sudah ada di `backend/src/modules/oprec/oprec.routes.js`.
- Klien HTTP: `dio` lewat `lib/data/services/api_client.dart` (`getJson/postJson/putJson/patchJson/deleteJson`, header Bearer, penanganan 401). Unggah berkas cukup mengirim `FormData` sebagai `data`; Dio mengganti `Content-Type` menjadi multipart sendiri. Base URL di `lib/config/api_config.dart` (`--dart-define=API_BASE_URL=...`).
- Semua modul memakai repository `Remote*`. Modul 3: `oprecRepositoryProvider` = `CachedOprecRepository` yang membungkus `RemoteOprecRepository` (dibuat Aldo, diuji di `test/remote_oprec_repository_test.dart`). `FakeOprecRepository` hanya untuk test, lewat `oprecRepositoryProvider.overrideWithValue`.
- Cache offline SQLite Modul 3 (13 Des 2026, pola slide `docs/Flutter_SQLite_Architecture.pptx`): `OprecDatabase` (`lib/data/services/oprec_database.dart`, singleton "DbHelper", tabel `oprec_posts` dan `registrations`, berkas `ukm_hub_cache.db` via `path_provider`), model `toMap()`/`fromMap()` di `OprecPost` dan `Registration`. Baca: server dulu lalu simpan; hanya bila `OprecNetworkException` (gagal tersambung, bukan ditolak server) data diambil dari SQLite dan `oprecOfflineProvider` berisi waktu simpan, sehingga `OprecOfflineBanner` tampil. Tulis (daftar, ubah, batal) wajib lewat server. Pendaftaran disimpan per `owner_id` (id user login). Menambah plugin native butuh `flutter run` ulang, bukan hot restart.
- Test widget yang menyentuh SQLite asli menggantung (koneksi isolate di jam palsu widget test); uji SQLite di unit test dengan `sqflite_common_ffi`, dan di test layar pakai repository tiruan.
- Konfigurasi Firebase tidak ada di git: `firebase_options.dart` ditaruh di `mobile/lib/`, `google-services.json` di `mobile/android/app/` (keduanya diabaikan `mobile/.gitignore`). Jangan simpan di `docs/` atau folder lain yang tidak diabaikan. Tanpa `firebase_options.dart`, `flutter analyze` melaporkan 2 error di `main.dart`.
- Foto profil (13 Des 2026): kolom `users.avatar_url`, endpoint `PUT /me/avatar` (multipart field `avatar`, JPG/PNG/WebP, maks 2 MB) dan `DELETE /me/avatar` (nomor 3a dan 3b di kontrak). Mobile: `User.avatarUrl`, `AuthRepository.uploadAvatar/deleteAvatar`, `ProfilePhotoViewModel` (`lib/ui/profile/view_models/`), dan `ProfileAvatar` yang membaca `currentUserProvider`. Foto tidak lagi disimpan sebagai path lokal di SharedPreferences.
- Migrasi database yang sudah berisi data (mis. Railway): tambahkan berkas SQL idempoten (`ALTER TABLE ... IF NOT EXISTS`) di `backend/src/db/`, daftarkan di `INCREMENTAL_FILES` (`backend/src/db/incremental.js`; lihat `fcm.sql`, `avatar.sql`), dan ubah juga `schema.sql`. Migrasi ini dijalankan otomatis saat server start (`server.js`) dan oleh `npm run db:migrate`. Jangan `db:reset` di server.
- Test backend: `$env:DB_NAME="ukm_hub_unand_test"; npm run db:reset; npm test` (database terpisah, data demo aman). Saat ini 12 test, semuanya lulus.
- Notifikasi saat ini (polling, sementara sampai FCM terbukti): `lib/data/services/notification_polling_service.dart` memanggil `GET /notifications?since=...` tiap 30 detik dan menampilkannya lewat `flutter_local_notifications`. Backend sudah membuat notifikasi `registration_status` saat admin mengubah status pendaftaran, jadi notifikasi Modul 3 praktis sudah tercakup; tinggal diuji dengan data nyata.
- **Dosen kini mewajibkan FCM** (Praktikum 3, `docs/Slide_Praktikum_3_FCM (1).pptx`): minimal satu notifikasi bermakna yang saat ditekan membuka layar detail yang sesuai. Disetujui tim 13 Des 2026: rancangannya ada di bagian Notifikasi `docs/api-contract.md`; polling dilepas setelah FCM terbukti. Ketentuan slide: `firebase_messaging` 17, `minSdk 24`, penanda perangkat memakai Firebase Installation ID (`onRegistered` + `register()`), **bukan** `getToken()` yang sudah usang; `firebase_options.dart` dan `google-services.json` tidak disebarkan (sudah di `mobile/.gitignore`). Kelompok memakai **satu project Firebase bersama**; berkas konfigurasinya dibagikan lewat jalur privat, bukan git. `firebase-admin` (Node) bisa mengirim langsung ke FID lewat field `fid` (satu perangkat) atau `fids` di `sendEachForMulticast` (maks 500); `token` sudah usang. Nilai `data` harus string. Kode error FCM `UNREGISTERED` berarti FID harus dihapus dari server.

## Struktur
Proyek dirombak (9 Des 2026) menjadi lapisan `ui` / `domain` / `data` / `config`, bukan lagi per fitur. Polanya **MVVM** (diminta dosen): View = widget di `ui/<fitur>/widgets/`, ViewModel = Riverpod `Notifier`/`AsyncNotifier` di `ui/<fitur>/view_models/`, Model = `domain/models/` + repository di `data/`. View hanya menampilkan state dan memanggil method ViewModel; ViewModel yang memanggil repository. Auth, Modul 1, dan layar Modul 3 baru sudah begini; `oprec_detail_screen.dart` dan `oprec_form_screen.dart` masih memanggil repository langsung dari `State` (belum dipindah).
- `lib/config/`: `api_config.dart`, `*_providers.dart` (provider Riverpod). **`oprec_providers.dart` memuat `oprecRepositoryProvider` dan data dummy oprec.**
- `lib/domain/models/`: model bersama. Modul 3: `oprec_post.dart`, `registration.dart`.
- `lib/data/repositories/`: antarmuka dan implementasi. Modul 3: `oprec_repository.dart` (antarmuka, `RegistrationException`, `OprecNetworkException`), `cached_oprec_repository.dart` (cache SQLite), `remote_oprec_repository.dart` (server), `fake_oprec_repository.dart` (test).
- `lib/data/services/`: `api_client.dart`, `notification_polling_service.dart`, `storage_service.dart`, `oprec_database.dart` (SQLite).
- `lib/ui/oprec/widgets/`: **layar Modul 3**: `oprec_list_screen.dart` (tab ke-3 Home, tombol "Pendaftaran Saya" di header), `oprec_detail_screen.dart`, `oprec_form_screen.dart` (daftar baru, atau mode ubah dengan `initial`), `my_registrations_screen.dart`, `registration_detail_screen.dart` (garis waktu, ubah, batal), `registration_status_chip.dart`.
- `lib/ui/oprec/view_models/`: `oprec_list_view_model.dart`, `registration_view_models.dart` (Pendaftaran Saya dan detail per id). Rute `AppRoutes.registrationDetail` menerima **id pendaftaran (String)**, supaya notifikasi FCM cukup membawa `registration_id`.
- `lib/ui/auth/`, `lib/ui/jelajahi_ukm/`, `lib/ui/home/`, `lib/ui/post_detail/`, `lib/ui/profile/`: modul lain.
- `lib/ui/core/themes/`: warna utama `#2C6E49`, `app_colors.dart`, `oprec_theme.dart`. `lib/ui/core/widgets/`: widget bersama.
- `lib/utils/validators.dart`: validator Nama, NIM, Prodi, WhatsApp, Motivasi (dipakai bersama).
- `lib/routing/app_routes.dart`: rute. `mobile/testing/`: fake dan fixture untuk test.

## Keputusan yang sudah final (Modul 3)
- Satu postingan oprec = satu baris `posts` (`category = 'oprec'`) + satu baris `oprec_details` (`open_at`, `close_at`, `poster_url`).
- Status pendaftaran: `menunggu`, `seleksi`, `wawancara`, `diterima`, `ditolak`, `dibatalkan`. Perpindahan status hanya oleh admin; mahasiswa hanya bisa membatalkan.
- **Edit dan batal pendaftaran hanya saat status `menunggu`** (dan sebelum `close_at`). Batal tidak menghapus data: status jadi `dibatalkan`, riwayat tetap ada, dan mahasiswa boleh mendaftar lagi.
- Form pendaftaran mengirim: `full_name`, `nim`, `prodi`, `whatsapp`, `motivation`, dan satu berkas per slot yang diminta oprec (maks 2 MB per berkas). `prodi` dan `whatsapp` diisi di form dan disimpan per pendaftaran; **bukan** data akun user.
- Slot berkas dinamis per oprec (`RequiredFile`: label, jenis `image`/`pdf`/`any`, wajib atau opsional), ditentukan admin. Detail oprec juga punya daftar `requirements` dan `terms`. Ini keputusan 6 Nov 2026 dan sudah tercatat di kedua dokumen `docs/` (DDL, ERD Mermaid, endpoint); dokumen di claude.ai belum diperbarui.
- Pendaftaran akun baru lewat aplikasi (`POST /auth/register`), tanpa aktivasi admin.
- Penggantian data palsu ke server cukup dengan mengganti satu implementasi `OprecRepository` lewat `oprecRepositoryProvider`. Layar tidak boleh tahu bedanya.
- Pesan error 409 dari server sama dengan pesan di `FakeOprecRepository`, jadi tampilan error tidak berubah.

## Aturan proyek dari dosen
- Minimal 4 fungsi per modul, mencakup CRUD; data di server atau database lokal; tanpa Firebase untuk penyimpanan data.
- Tiap anggota wajib punya notifikasi di modulnya (Modul 3: perubahan status pendaftaran) dan memakai fitur perangkat (Modul 3: `file_picker` dan kamera lewat `image_picker`).

## Perintah
```
cd mobile
flutter pub get
flutter analyze      # harus bersih (No issues found)
flutter test         # saat ini 123 test; 7 test Modul 1 gagal sejak commit Farrel 3d46d55 (data dummy 21 UKM, test mengharapkan 20)
flutter run
```
Setelah mengubah kode: jalankan `flutter analyze` dan `flutter test`. Tambahkan test untuk model baru (pemetaan JSON, enum status) dan untuk layar yang ditambah.

## Konvensi
- Teks UI dalam Bahasa Indonesia. Warna dan gaya lewat `lib/ui/core/themes/`, jangan hard-code warna baru.
- Error yang aman ditampilkan ke user dibungkus `RegistrationException(message)`.
- Jangan commit `build/`, `.dart_tool/`, `.env`, atau berkas rahasia Firebase. Aturan abaikan ada per proyek (`mobile/.gitignore`, `backend/.gitignore`) plus aturan umum di `.gitignore` root.
- Kerjakan bertahap sesuai tabel "Rencana pengerjaan" di `docs/modul3.md`. Test layar memakai `FakeOprecRepository`; test pemetaan JSON dan request memakai Dio dengan adapter palsu.
- Layar harus muat di ponsel sempit (iPhone SE 375, iPhone 16 393, Android 360) dan teks diperbesar sampai 130%: teks dinamis (nama, judul) diberi `maxLines` + `ellipsis` atau `FittedBox`, jangan `Row` dengan teks tanpa batas.

## Hal yang perlu diperhatikan saat menghubungkan Modul 3 ke API
- `OprecPost.fromJson` memetakan Objek Oprec server. Nama field `posterAsset` dan `logoUKM` dipertahankan, tetapi isinya bisa path aset (dummy) atau URL; tampilkan lewat `AppImage` (`lib/ui/core/widgets/app_image.dart`, memakai `ApiConfig.resolveMediaUrl`).
- Ringkasan postingan dari `GET /registrations` dan `/registrations/{id}` sudah dipetakan ke `Registration.post` (`RegistrationPost`) dan diisi Fake. `logoUrl` di Fake berisi path aset, dari server berupa URL; `UkmLogo` mendukung keduanya lewat `AppImage`.
- `fetchOprecPosts({OprecListStatus? status})` sama dengan query `status=open|closed`; null berarti semua.
- Unggah berkas memakai field multipart `files[<required_file_id>]` (sesuai `oprec.routes.js`); edit hanya mengirim field dan berkas yang berubah.
- Urutan pemeriksaan edit/batal di server dan Fake sudah sama: `REGISTRATION_LOCKED` dulu, baru `OPREC_CLOSED`.
- `lib/ui/home/widgets/detail_screen.dart` masih memakai model lama `lib/domain/models/legacy_ukm.dart` yang punya `category`; API tidak punya field itu. Ganti atau hapus barisnya (Modul 1/2, bilang dulu).
- Tampilan komentar menampilkan program studi penulis (`dept`), tetapi API komentar tidak mengirim `prodi`. Hapus atau ganti baris itu.
- Emulator Android mengakses laptop lewat `10.0.2.2`, bukan `localhost` (sudah ditangani `ApiConfig`). `usesCleartextTraffic` sudah diaktifkan di `AndroidManifest.xml`.
- Unggah berkas: `MultipartFile.fromFile(file.path!)`. `PlatformFile.path` bernilai null di web, tetapi target proyek ini Android.
- Windows: bila Gradle error "different roots", letakkan proyek di drive yang sama dengan Pub cache.
