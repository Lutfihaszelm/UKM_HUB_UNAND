# Website Admin UKM Hub Unand

Website untuk pengurus UKM dan superadmin. Dibuat sederhana (React + Vite, tanpa library UI) karena tidak masuk penilaian; tujuannya memudahkan demo tiap modul, termasuk memicu notifikasi FCM ke HP.

## Menjalankan

```bash
cd admin-web
npm install
npm run dev
```

Buka `http://localhost:5173`, lalu masuk dengan akun pengurus UKM atau superadmin (akun uji ada di `backend/README.md`). Akun mahasiswa biasa ditolak.

Secara bawaan website memakai server bersama di Railway, sama dengan aplikasi di HP, sehingga perubahan dari website langsung terlihat di aplikasi. Untuk memakai backend lokal, buat berkas `.env.local` di folder ini:

```
VITE_API_BASE_URL=http://localhost:3000/api/v1
```

lalu jalankan ulang `npm run dev`. Contoh isinya ada di `.env.example`.

## Halaman per modul

| Modul | Halaman | Yang bisa dilakukan | Notifikasi yang terpicu |
| --- | --- | --- | --- |
| Modul 1 (Direktori & Feed) | Profil UKM | Ubah nama, deskripsi, kontak, logo, banner (superadmin: status terverifikasi) | - |
| | Postingan | Buat, ubah, hapus postingan event, lomba, prestasi, pengumuman; bisa terjadwal | `new_post` ke follower UKM |
| Modul 2 (Interaksi Sosial) | Komentar | Lihat komentar per postingan, balas atas nama UKM, hapus | `comment_reply` ke penulis komentar |
| | Laporan Komentar | Hapus komentar yang dilaporkan, tandai laporan selesai | - |
| Modul 3 (Open Recruitment) | Oprec & Pendaftar | Buat dan ubah oprec (periode, poster, syarat, S&K, slot berkas), lihat pendaftar, unduh berkas, ubah status | `registration_status` ke pendaftar |
| Notifikasi | Panduan Uji Notifikasi | Tabel ketiga notifikasi dan langkah pembuktian di HP | - |

Setiap halaman punya kotak biru "Yang terjadi di aplikasi mobile" yang menjelaskan efeknya di HP, supaya saat demo jelas apa yang harus diperhatikan.

## Batasan

- Postingan terjadwal (waktu tayang belum tiba) belum bisa dibuka di form ubah, karena backend belum punya endpoint detail postingan khusus admin. Hapus lalu buat ulang bila perlu.
- Slot berkas oprec hanya diatur saat membuat oprec. Mengubah slot setelah ada pendaftar bisa ditolak server (`SLOT_HAS_FILES`), jadi form ubah tidak menyediakannya.
- Membuat UKM baru (A2, superadmin) belum ada di website.

## Struktur

```
src/
  api.js            pemanggil REST API (token Bearer, pesan error server)
  auth.jsx          login, logout, sesi di localStorage
  hooks.js          pemuatan data dan daftar UKM yang dikelola
  format.js         label status, kategori, format tanggal WIB
  modules.js        daftar menu per modul
  components/       Layout (sidebar) dan komponen tampilan bersama
  pages/            Beranda, Login, form postingan, panduan notifikasi
    modul1/ modul2/ modul3/
```
