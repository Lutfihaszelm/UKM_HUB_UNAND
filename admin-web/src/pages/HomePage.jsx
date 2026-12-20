import { Link } from 'react-router-dom';
import { useAuth } from '../auth.jsx';
import { MODUL_1, MODUL_2, MODUL_3, NOTIFIKASI } from '../modules.js';

const SECTIONS = [
  {
    module: MODUL_1,
    summary: 'Data yang tampil di tab Jelajahi UKM dan Home (feed).',
    steps: [
      { to: '/modul-1/ukm', text: 'Ubah profil UKM (nama, deskripsi, logo, banner).' },
      { to: '/modul-1/postingan', text: 'Buat, ubah, atau hapus postingan event, lomba, prestasi, dan pengumuman.' },
    ],
    notif: 'Postingan baru mengirim notifikasi "memposting kabar baru" ke semua follower UKM.',
  },
  {
    module: MODUL_2,
    summary: 'Komentar dan laporan komentar di detail postingan.',
    steps: [
      { to: '/modul-2/komentar', text: 'Lihat komentar per postingan, balas sebagai UKM, atau hapus.' },
      { to: '/modul-2/laporan', text: 'Tindak lanjuti komentar yang dilaporkan mahasiswa.' },
    ],
    notif: 'Membalas komentar mengirim notifikasi "membalas komentarmu" ke penulis komentar.',
  },
  {
    module: MODUL_3,
    summary: 'Tab Open Recruitment dan Pendaftaran Saya.',
    steps: [
      { to: '/modul-3/oprec', text: 'Buat oprec beserta syarat, S&K, dan slot berkas.' },
      { to: '/modul-3/oprec', text: 'Lihat pendaftar, unduh berkas, lalu ubah status pendaftaran.' },
    ],
    notif: 'Mengubah status mengirim notifikasi "Status pendaftaran berubah" ke pendaftar.',
  },
];

export default function HomePage() {
  const { user } = useAuth();
  const managed = user.managed_ukm || [];

  return (
    <div className="stack">
      <header className="page-header">
        <div>
          <h1>Halo, {user.nama}</h1>
          <p className="muted">
            {user.is_superadmin
              ? 'Kamu superadmin, jadi bisa mengelola semua UKM.'
              : `Kamu mengelola: ${managed.map((ukm) => ukm.name).join(', ')}.`}{' '}
            Pilih menu sesuai modul yang sedang didemokan.
          </p>
        </div>
      </header>

      <div className="module-grid">
        {SECTIONS.map((section) => (
          <section key={section.module.id} className={`module-card border-${section.module.id}`}>
            <span className={`module-tag module-${section.module.id}`}>{section.module.label}</span>
            <p className="muted">{section.summary}</p>
            <ul className="step-list">
              {section.steps.map((step) => (
                <li key={step.text}>
                  <Link to={step.to}>{step.text}</Link>
                </li>
              ))}
            </ul>
            <p className="notif-line">{section.notif}</p>
          </section>
        ))}
      </div>

      <section className={`module-card border-${NOTIFIKASI.id}`}>
        <span className={`module-tag module-${NOTIFIKASI.id}`}>{NOTIFIKASI.label}</span>
        <p>
          Ketiga notifikasi di atas dikirim server lewat Firebase Cloud Messaging ke HP penerima.{' '}
          <Link to="/notifikasi">Lihat panduan uji notifikasi</Link> untuk langkah pembuktian di HP
          (aplikasi terbuka, di latar belakang, dan ditutup).
        </p>
      </section>
    </div>
  );
}
