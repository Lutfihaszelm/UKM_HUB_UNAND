# Panduan Demo UKM Hub Unand

Naskah video demo, dibagi per segmen bertimestamp. Tiap segmen berisi perkiraan waktu mulai dan durasi, pembawa, apa yang tampil di layar, langkah, dan naskah yang diucapkan. Total sekitar 15 menit.

Waktu di sini perkiraan. Setelah video selesai diedit, ganti waktunya dengan waktu sebenarnya di daftar timestamp (bagian terakhir).

## Persiapan (sebelum merekam, tidak masuk video)

**Data dan akun**
- [ ] HP login sebagai **mahasiswa biasa** (mis. akun Farrel `2411521002`), bukan akun pengurus.
- [ ] Laptop siap menjalankan skrip pengurus dengan **akun Lutfi** (pengurus AIESEC dan Neo Telemetri).
- [ ] Akun demo **belum punya pendaftaran aktif** di AIESEC dan Neo.
- [ ] Slot **KTM sudah PDF** dan **poster Andalas Sinematografi sudah diganti** di server Railway.

**Berkas di HP**
- [ ] Satu **KTM dalam PDF** dan satu **PDF CV/Portofolio**. Pas foto diambil dengan kamera saat demo.

**Pengaturan HP**
- [ ] Izin notifikasi aktif. HP Xiaomi: Setelan → Aplikasi → UKM Hub, aktifkan **Mulai otomatis**, Penghemat baterai **Tanpa batasan**.
- [ ] Mode **Jangan Ganggu** mati.

**Perekaman**
- [ ] Layar **HP dan terminal laptop tampil berdampingan**: mirror HP ke laptop dengan **scrcpy**, lalu rekam seluruh layar laptop dengan OBS. Alternatif: rekam terpisah, gabungkan saat mengedit.
- [ ] Coba sekali alur daftar sampai notifikasi "seleksi" sebelum merekam.
- [ ] Catat waktu mulai tiap segmen saat merekam atau mengedit, untuk daftar timestamp.

---

## [00:00] Pembukaan · 1 menit · Lutfi

**Layar:** splash screen aplikasi.

**Naskah:**
> "Halo, kami Kelompok 2. Kami membuat UKM Hub Unand, aplikasi untuk mahasiswa Universitas Andalas melihat UKM, mengikuti kabar terbarunya, berinteraksi di postingan, dan mendaftar open recruitment.
>
> Masalah yang kami angkat: informasi UKM dan open recruitment tersebar di banyak tempat, dan mahasiswa sulit memantau status pendaftarannya.
>
> Ada dua jenis pengguna. Mahasiswa memakai aplikasi mobile ini; pengurus UKM mengelola UKM, postingan, dan status pendaftaran lewat website admin.
>
> Aplikasi dibangun dengan Flutter memakai pola MVVM dan Riverpod. Datanya disimpan di server Express dan PostgreSQL yang kami deploy di Railway. Notifikasi memakai Firebase Cloud Messaging, dan di HP kami memakai SharedPreferences untuk sesi login serta SQLite untuk cache offline.
>
> Pembagiannya: Modul 1 direktori dan feed UKM oleh Aldo, Modul 2 interaksi sosial oleh Farrel, dan Modul 3 open recruitment oleh saya, Lutfi."

---

## [01:00] Akun: login dan aktivasi · 1 menit

**Layar:** halaman Login.

**Langkah**
1. Tunjukkan halaman **Login**.
2. Ketuk **Aktivasi Akun**, tunjukkan formulir, lalu kembali.
3. Login dengan akun demo.

**Naskah:**
> "Mahasiswa bisa login memakai email atau NIM. Kalau belum punya akun, mahasiswa membuat akun sendiri lewat Aktivasi Akun; akun langsung aktif tanpa menunggu persetujuan admin. Data dicek di aplikasi dan sekali lagi di server.
>
> Setelah login, sesi disimpan dengan SharedPreferences, jadi saat aplikasi dibuka lagi pengguna tidak perlu login ulang."

---

## [02:00] Modul 1: Direktori dan feed UKM · 1,5 menit · Aldo

**Layar:** tab UKM.

**Langkah**
1. Buka tab **UKM**, ketik di "Jelajahi UKM baru", pilih kategori.
2. Buka profil sebuah UKM.
3. Tekan **Follow**; tombol berubah menjadi "Following" berwarna abu-abu.
4. Kembali ke Home, tunjukkan postingan UKM yang diikuti.

**Naskah:**
> "Di Modul 1, mahasiswa menjelajahi daftar UKM, mencari dengan kata kunci, dan menyaring per kategori. Semua data diambil dari server.
>
> Di profil UKM ada deskripsi, kontak, dan postingan. Saat kita tekan Follow, status mengikuti tersimpan di server, tombol berubah menjadi Following, dan postingan UKM ini muncul di feed."

---

## [03:30] Modul 2: Interaksi sosial · 2 menit · Farrel

**Layar:** Home, lalu detail postingan.

**Langkah**
1. Buka sebuah postingan, tekan **like**.
2. Tulis komentar, **Balas** komentar lain, ubah urutan ke **Terpopuler**.
3. Ubah lalu hapus komentar sendiri.
4. Tunjukkan **Laporkan Komentar**.
5. Tekan **Bagikan Postingan**.

**Naskah:**
> "Di Modul 2, mahasiswa bisa menyukai postingan dan berdiskusi di kolom komentar: menulis, membalas, mengubah, dan menghapus komentarnya sendiri. Komentar bisa diurutkan dari yang terbaru atau terpopuler.
>
> Komentar yang tidak pantas bisa dilaporkan ke pengurus UKM. Postingan juga bisa dibagikan ke aplikasi lain lewat menu bagikan bawaan HP."

---

## [05:30] Modul 3: Daftar open recruitment · 1 menit · Lutfi

**Layar:** tab Open Recruitment.

**Langkah**
1. Buka tab **Open Recruitment**, tunjukkan daftar oprec yang sedang dibuka.
2. Ketik di kolom cari.
3. Tekan tombol filter, pilih **Sudah ditutup**; tunjukkan oprec Andalas Sinematografi.
4. Kembalikan filter ke **Sedang dibuka**.

**Naskah:**
> "Modul 3 adalah open recruitment. Di tab ini mahasiswa melihat semua oprec yang sedang dibuka, diurutkan dari tenggat terdekat. Data diambil dari server.
>
> Mahasiswa bisa mencari oprec, dan lewat filter bisa melihat oprec yang sudah ditutup, misalnya oprec Andalas Sinematografi ini."

---

## [06:30] Modul 3: Formulir pendaftaran (Create) · 1,5 menit · Lutfi

**Layar:** detail oprec AIESEC, lalu formulir.

**Langkah**
1. Buka **AIESEC**; tunjukkan syarat, berkas yang diminta, dan S&K. Tekan **Daftar**.
2. Isi Nama, NIM, Program Studi, No. WhatsApp, dan Motivasi.
3. **Pas Foto:** tekan tombol kamera, ambil foto.
4. **KTM:** coba pilih gambar dulu, sehingga muncul pesan error; lalu pilih PDF lewat **Pilih File**.
5. Isi slot berkas lainnya, tekan **KONFIRMASI**.

**Naskah:**
> "Di detail oprec ada syarat, berkas yang harus diunggah, serta syarat dan ketentuan. Berkas yang diminta ditentukan pengurus untuk setiap oprec, jadi tiap UKM bisa berbeda.
>
> Di formulir, mahasiswa mengisi data diri dan motivasi. Untuk berkas, kami memakai dua fitur perangkat: kamera untuk pas foto, dan pemilih berkas untuk dokumen.
>
> Jenis dan ukuran berkas diperiksa. Slot KTM di sini hanya menerima PDF, jadi kalau dipilih gambar langsung muncul pesan kesalahan. Ukurannya juga dibatasi maksimal 2 MB per berkas.
>
> Setelah konfirmasi, data dan berkas dikirim ke server. Inilah operasi Create."

---

## [08:00] Modul 3: Pendaftaran Saya dan ubah data (Read, Update) · 1 menit · Lutfi

**Layar:** Pendaftaran Saya, lalu detail pendaftaran.

**Langkah**
1. Buka **Pendaftaran Saya** dari header tab Open Recruitment.
2. Buka pendaftaran AIESEC; tunjukkan garis waktu, data, dan berkas.
3. Tekan **Ubah Data**, ganti motivasi, simpan.

**Naskah:**
> "Semua pendaftaran mahasiswa ada di Pendaftaran Saya, lengkap dengan statusnya. Di detailnya ada garis waktu riwayat status, data yang dikirim, dan berkas yang diunggah. Ini operasi Read.
>
> Selama status masih menunggu, mahasiswa boleh mengubah data atau mengganti berkas. Ini operasi Update. Begitu pengurus memproses pendaftaran, data tidak bisa diubah lagi."

---

## [09:00] Modul 3: Batalkan pendaftaran (Delete) · 45 detik · Lutfi

**Layar:** detail oprec Neo Telemetri.

**Langkah**
1. Daftar ke **Neo Telemetri** dengan cepat (isian bisa disiapkan sebelumnya).
2. Buka detail pendaftarannya, tekan **Batalkan**, lalu konfirmasi.

**Naskah:**
> "Mahasiswa juga bisa membatalkan pendaftaran selama statusnya masih menunggu. Pembatalan tidak menghapus data: statusnya menjadi dibatalkan, riwayatnya tetap tersimpan, dan mahasiswa boleh mendaftar lagi nanti. Ini operasi Delete di modul kami."

---

## [09:45] Modul 3: Aturan pengurus (opsional) · 30 detik · Lutfi

**Layar:** detail oprec AIESEC dari akun pengurus (bisa direkam terpisah dengan HP login sebagai Lutfi).

**Langkah:** buka oprec AIESEC; tombol tertulis **KAMU PENGURUS UKM INI** dan tidak bisa ditekan.

**Naskah:**
> "Pengurus UKM tidak bisa mendaftar ke oprec UKM yang ia kelola. Aplikasi mengganti tombol Daftar dengan keterangan ini, dan server juga menolak bila tetap dicoba."

---

## [10:15] Notifikasi perubahan status (FCM) · 2,5 menit · Lutfi

**Layar:** HP dan terminal laptop berdampingan.

**Siapkan:** pendaftaran AIESEC dari segmen sebelumnya, status *menunggu*. Di laptop, dari root repo:

```
powershell -ExecutionPolicy Bypass -File tools\ubah-status-pendaftaran.ps1
```

Untuk server lokal, tambahkan `-Server http://localhost:3000/api/v1` di akhir perintah.

Login dengan akun Lutfi, pilih oprec **AIESEC**, lalu pilih **pendaftar akun demo**.

**Naskah pembuka:**
> "Sekarang kita lihat notifikasi. Di aplikasi sebenarnya pengurus mengubah status lewat website admin. Untuk demo, kami memanggil endpoint admin yang sama lewat skrip di laptop ini."

| Tahap | Keadaan HP | Ubah status ke | Yang ditunjukkan |
|---|---|---|---|
| 1 | Aplikasi **terbuka** | `seleksi`, catatan "Berkas lengkap" | Notifikasi muncul; ditekan, terbuka Detail Pendaftaran dengan status dan catatan baru |
| 2 | Aplikasi di **latar belakang** (tekan Home) | `wawancara`, catatan jadwal wawancara | Notifikasi di bilah atas; ditekan, langsung ke detail |
| 3 | Aplikasi **ditutup** (geser dari daftar aplikasi terbaru) | `diterima` | Notifikasi tetap masuk; ditekan, aplikasi mulai dari splash lalu ke detail |

**Naskah selama menunggu notifikasi (5–10 detik):**
> "Saat pengurus mengubah status, server menyimpan riwayat status dan membuat notifikasi dalam satu transaksi. Pengirim di server memeriksa notifikasi baru setiap lima detik, lalu mengirimnya lewat Firebase Cloud Messaging ke perangkat milik pendaftar.
>
> Perangkat dikenali dengan Firebase Installation ID, sesuai materi praktikum, bukan token lama yang sudah usang.
>
> Notifikasi membawa id pendaftaran, jadi saat ditekan aplikasi langsung membuka detail pendaftaran yang tepat, baik saat aplikasi terbuka, di latar belakang, maupun tertutup."

**Bila notifikasi telat:** terus jelaskan sampai notifikasi masuk. **Bila gagal total:** tunjukkan halaman Notifikasi di aplikasi; pengecekan berkala tetap berjalan sebagai cadangan.

Satu pendaftaran hanya bisa sekali melewati ketiga tahap (*diterima* adalah status akhir). Untuk mengambil ulang, buat pendaftaran baru.

---

## [12:45] Mode offline (SQLite) · 45 detik · Lutfi

**Layar:** tab Open Recruitment.

**Langkah**
1. Nyalakan **mode pesawat**.
2. Tarik untuk refresh di tab Open Recruitment, lalu buka Pendaftaran Saya; tunjukkan banner "data tersimpan".
3. Matikan mode pesawat, refresh lagi; banner hilang.

**Naskah:**
> "Kalau HP tidak bisa terhubung ke server, daftar oprec dan pendaftaran tetap bisa dilihat. Setiap kali data berhasil diambil dari server, salinannya disimpan di SQLite. Saat offline, aplikasi memakai salinan itu dan menampilkan banner beserta waktu data terakhir diperbarui.
>
> Strukturnya mengikuti materi praktikum: kelas database singleton sebagai DbHelper, dan model dengan toMap dan fromMap. Mendaftar dan mengubah data tetap harus online, karena data utamanya ada di server."

---

## [13:30] Profil · 30 detik · Lutfi

**Layar:** halaman Profil.

**Langkah:** ganti foto profil lewat kamera atau galeri; tunjukkan avatar di Home ikut berganti.

**Naskah:**
> "Pengguna bisa mengganti foto profil lewat kamera atau galeri. Foto disimpan di server, jadi tetap muncul walaupun login dari HP lain."

---

## [14:00] Penutup · 45 detik · Lutfi

**Layar:** Home, atau slide ringkasan.

**Naskah:**
> "Sebagai ringkasan:
> - Setiap modul memiliki fungsi CRUD. Di Modul 3: mendaftar, melihat, mengubah, dan membatalkan pendaftaran.
> - Data utama disimpan di server PostgreSQL di Railway.
> - Di HP kami memakai SharedPreferences untuk sesi dan SQLite untuk cache offline.
> - Fitur perangkat yang dipakai adalah kamera dan pemilih berkas.
> - Notifikasi memakai Firebase Cloud Messaging dan membuka layar detail yang sesuai.
> - Arsitekturnya MVVM dengan Riverpod.
>
> Terima kasih."

---

## Daftar timestamp untuk deskripsi video

Salin ke deskripsi video, lalu ganti waktunya dengan waktu sebenarnya setelah diedit. Agar YouTube membuat chapter otomatis, baris pertama harus `00:00` dan tiap segmen minimal 10 detik.

```
00:00 Pembukaan dan gambaran aplikasi
01:00 Akun: login dan aktivasi
02:00 Modul 1: Direktori dan feed UKM
03:30 Modul 2: Interaksi sosial (like, komentar, bagikan)
05:30 Modul 3: Daftar open recruitment
06:30 Modul 3: Formulir pendaftaran (kamera dan file picker)
08:00 Modul 3: Pendaftaran Saya dan ubah data
09:00 Modul 3: Batalkan pendaftaran
09:45 Modul 3: Pengurus tidak bisa mendaftar
10:15 Notifikasi perubahan status (FCM)
12:45 Mode offline (SQLite)
13:30 Foto profil
14:00 Penutup
```
