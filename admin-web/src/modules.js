export const MODUL_1 = { id: 'm1', label: 'Modul 1 · Direktori & Feed' };
export const MODUL_2 = { id: 'm2', label: 'Modul 2 · Interaksi Sosial' };
export const MODUL_3 = { id: 'm3', label: 'Modul 3 · Open Recruitment' };
export const NOTIFIKASI = { id: 'notif', label: 'Notifikasi FCM' };

export const NAV_SECTIONS = [
  {
    module: MODUL_1,
    links: [
      { to: '/modul-1/ukm', label: 'Profil UKM' },
      { to: '/modul-1/postingan', label: 'Postingan' },
    ],
  },
  {
    module: MODUL_2,
    links: [
      { to: '/modul-2/komentar', label: 'Komentar' },
      { to: '/modul-2/laporan', label: 'Laporan Komentar' },
    ],
  },
  {
    module: MODUL_3,
    links: [{ to: '/modul-3/oprec', label: 'Oprec & Pendaftar' }],
  },
  {
    module: NOTIFIKASI,
    links: [{ to: '/notifikasi', label: 'Panduan Uji Notifikasi' }],
  },
];
