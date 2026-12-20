import { Link } from 'react-router-dom';
import { Card, PageHeader } from '../components/ui.jsx';
import { NOTIFIKASI } from '../modules.js';

const TYPES = [
  {
    module: 'Modul 1',
    type: 'new_post',
    trigger: 'Buat postingan baru (termasuk oprec) di menu Postingan atau Oprec.',
    link: '/modul-1/postingan/baru',
    receiver: 'Semua mahasiswa yang mengikuti (follow) UKM tersebut.',
    phone: '"{UKM} memposting kabar baru", isinya judul postingan.',
    opens: 'Detail postingan.',
  },
  {
    module: 'Modul 2',
    type: 'comment_reply',
    trigger: 'Balas komentar mahasiswa di menu Komentar.',
    link: '/modul-2/komentar',
    receiver: 'Penulis komentar yang dibalas.',
    phone: '"{UKM} membalas komentarmu", isinya awal balasan.',
    opens: 'Detail postingan tempat komentar itu.',
  },
  {
    module: 'Modul 3',
    type: 'registration_status',
    trigger: 'Ubah status pendaftaran di halaman detail pendaftar.',
    link: '/modul-3/oprec',
    receiver: 'Mahasiswa pemilik pendaftaran.',
    phone: '"Status pendaftaran berubah", isinya status baru dan catatan.',
    opens: 'Detail Pendaftaran.',
  },
];

export default function NotificationsPage() {
  return (
    <div className="stack">
      <PageHeader
        module={NOTIFIKASI}
        title="Panduan Uji Notifikasi"
        description="Notifikasi dibuat server saat admin melakukan aksi tertentu, lalu dikirim ke HP lewat Firebase Cloud Messaging (FCM). Biasanya tiba dalam 5 sampai 10 detik."
      />

      <Card title="Tiga jenis notifikasi">
        <div className="table-wrap">
          <table>
            <thead>
              <tr>
                <th>Modul</th>
                <th>Cara memicu dari website</th>
                <th>Penerima</th>
                <th>Yang tampil di HP</th>
                <th>Saat ditekan membuka</th>
              </tr>
            </thead>
            <tbody>
              {TYPES.map((item) => (
                <tr key={item.type}>
                  <td>
                    <strong>{item.module}</strong>
                    <div className="muted small">
                      <code>{item.type}</code>
                    </div>
                  </td>
                  <td>
                    <Link to={item.link}>{item.trigger}</Link>
                  </td>
                  <td>{item.receiver}</td>
                  <td>{item.phone}</td>
                  <td>{item.opens}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </Card>

      <Card title="Langkah pembuktian di HP">
        <ol className="step-list numbered">
          <li>Login di aplikasi dengan akun mahasiswa penerima (bukan akun pengurus yang sedang dipakai di website ini).</li>
          <li>Pastikan izin notifikasi aplikasi diizinkan, lalu siapkan kondisinya: follow UKM (Modul 1), tulis komentar (Modul 2), atau daftar oprec (Modul 3).</li>
          <li>
            Picu notifikasi dari website dalam tiga keadaan aplikasi, satu per satu:
            <ul>
              <li><strong>Terbuka</strong>: aplikasi sedang di layar.</li>
              <li><strong>Latar belakang</strong>: tekan tombol Home di HP.</li>
              <li><strong>Ditutup</strong>: geser aplikasi dari daftar aplikasi terbaru.</li>
            </ul>
          </li>
          <li>Tekan notifikasi yang muncul. Aplikasi harus membuka layar yang sesuai (kolom terakhir tabel di atas).</li>
        </ol>
        <p className="muted small">
          Satu HP hanya menerima notifikasi untuk akun yang sedang login di HP itu. Bila notifikasi
          tidak muncul, cek koneksi internet HP, izin notifikasi, dan optimasi baterai (beberapa
          merek HP mematikan aplikasi di latar belakang).
        </p>
      </Card>
    </div>
  );
}
