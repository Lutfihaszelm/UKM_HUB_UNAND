const fs = require('fs');
const path = require('path');
const bcrypt = require('bcrypt');
const db = require('../config/db');
const env = require('../config/env');

// Helper UUID deterministik agar pengujian di Postman & Flutter selalu konsisten
const uUser = (n) => `00000000-0000-4000-8000-${String(n).padStart(12, '0')}`;
const uUkm = (n) => `10000000-0000-4000-8000-${String(n).padStart(12, '0')}`;
const uPost = (n) => `20000000-0000-4000-8000-${String(n).padStart(12, '0')}`;
const uAtt = (n) => `30000000-0000-4000-8000-${String(n).padStart(12, '0')}`;
const uSlot = (n) => `40000000-0000-4000-8000-${String(n).padStart(12, '0')}`;
const uComment = (n) => `50000000-0000-4000-8000-${String(n).padStart(12, '0')}`;
const uNotif = (n) => `60000000-0000-4000-8000-${String(n).padStart(12, '0')}`;

/**
 * Menyalin gambar dari backend/seed-assets ke backend/uploads/public/images
 * serta membuat berkas PDF contoh untuk lampiran postingan.
 */
function preparePublicAssets() {
  const flutterImagesDir = path.resolve(__dirname, '../../seed-assets');
  const publicImagesDir = path.join(env.uploadsPublicDir, 'images');
  const publicAttachmentsDir = path.join(env.uploadsPublicDir, 'attachments');

  fs.mkdirSync(publicImagesDir, { recursive: true });
  fs.mkdirSync(publicAttachmentsDir, { recursive: true });
  fs.mkdirSync(path.join(env.uploadsPrivateDir, 'registrations'), {
    recursive: true,
  });

  const assetMappings = [
    ['Logo_AIESEC.png', 'Logo_AIESEC.png'],
    ['logoneo.png', 'logoneo.png'],
    ['mapalalogo.png', 'mapalalogo.png'],
    ['logounand.jpg', 'logounand.jpg'],
    ['bemkm.jpg', 'bemkm.jpg'],
    ['fotoaiesec.jpg', 'fotoaiesec.jpg'],
    ['aiesec.png', 'aiesec.png'],
    ['firetech neo.jpeg', 'firetech-neo.jpeg'],
    ['firetech.jpeg', 'firetech.jpeg'],
    ['hacker.jpg', 'hacker.jpg'],
    ['what next.jpg', 'what-next.jpg'],
    ['karhutla.jpg', 'karhutla.jpg'],
    ['wowok.jpg', 'wowok.jpg'],
    ['oprec_andalas_sinematografi.jpg', 'oprec_andalas_sinematografi.jpg'],
    ['Poster_JA.jpg', 'Poster_JA.jpg'],
    ['ocneotelemetri.jpeg', 'ocneotelemetri.jpeg'],
    ['ocaiesec.jpeg', 'ocaiesec.jpeg'],
    ['mapala.jpeg', 'mapala.jpeg'],
  ];

  for (const [srcName, destName] of assetMappings) {
    const srcPath = path.join(flutterImagesDir, srcName);
    const destPath = path.join(publicImagesDir, destName);
    if (fs.existsSync(srcPath)) {
      fs.copyFileSync(srcPath, destPath);
    }
  }

  // Buat berkas PDF contoh minimal yang valid agar lampiran bisa diunduh
  const minimalPdf = Buffer.from(
    '%PDF-1.4\n1 0 obj<< /Type /Catalog /Pages 2 0 R >>endobj\n2 0 obj<< /Type /Pages /Kids [3 0 R] /Count 1 >>endobj\n3 0 obj<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] >>endobj\nxref\n0 4\n0000000000 65535 f \n0000000009 00000 n \n0000000058 00000 n \n0000000115 00000 n \ntrailer<< /Size 4 /Root 1 0 R >>\nstartxref\n190\n%%EOF\n',
    'utf8'
  );
  fs.writeFileSync(
    path.join(publicAttachmentsDir, 'panduan-workshop-flutter.pdf'),
    minimalPdf
  );
  fs.writeFileSync(
    path.join(publicAttachmentsDir, 'booklet-oprec-neo-telemetri.pdf'),
    minimalPdf
  );
}

async function runSeed() {
  preparePublicAssets();

  const passwordMahasiswaHash = await bcrypt.hash(process.env.SEED_PASSWORD || 'password123', 10);
  const passwordAdminHash = await bcrypt.hash(process.env.SEED_ADMIN_PASSWORD || 'admin12345', 10);

  // Waktu dinamis relatif terhadap saat seed dijalankan agar oprec selalu berstatus OPEN
  const now = new Date();
  const daysFromNow = (d) => new Date(now.getTime() + d * 86400000).toISOString();

  // 20 UKM dari lib/features/jelajahi_ukm/data/ukm_dummy_data.dart
  const ukmList = [
    {
      id: uUkm(1),
      name: 'UKPM Genta Andalas',
      description: 'Jurnalis kampus, nulis berita & liputan acara.',
      contact: 'gentaandalas@unand.ac.id',
      logo_url: null,
      banner_url: '/uploads/public/images/bemkm.jpg',
    },
    {
      id: uUkm(2),
      name: 'UKM Seni (UKS)',
      description:
        'Wadah seni dengan divisi vokal, teater, musik, tari, seni rupa.',
      contact: 'ukmseni@unand.ac.id',
      logo_url: null,
      banner_url: '/uploads/public/images/what-next.jpg',
    },
    {
      id: uUkm(3),
      name: 'FKI Rabbani',
      description: 'Dakwah Islam & kajian keagamaan kampus.',
      contact: 'fkrabbani@unand.ac.id',
      logo_url: null,
      banner_url: null,
    },
    {
      id: uUkm(4),
      name: 'UKM Olahraga (UKO)',
      description: 'Olahraga beragam: futsal, basket, voli, badminton, dll.',
      contact: 'uko@unand.ac.id',
      logo_url: null,
      banner_url: null,
    },
    {
      id: uUkm(5),
      name: 'AIESEC',
      description: "Peace and Fulfillment of Humankind's Potential.",
      contact: 'aiesec@unand.ac.id',
      logo_url: '/uploads/public/images/Logo_AIESEC.png',
      banner_url: '/uploads/public/images/fotoaiesec.jpg',
    },
    {
      id: uUkm(6),
      name: 'MAPALA UNAND',
      description: 'Pencinta alam, panjat tebing & aktivitas alam liar.',
      contact: 'mapala@unand.ac.id',
      logo_url: '/uploads/public/images/mapalalogo.png',
      banner_url: '/uploads/public/images/mapala.jpeg',
    },
    {
      id: uUkm(7),
      name: 'Neo Telemetri',
      description: 'IT, robotika, multimedia & teknologi informasi.',
      contact: 'neotelemetri@unand.ac.id',
      logo_url: '/uploads/public/images/logoneo.png',
      banner_url: '/uploads/public/images/firetech.jpeg',
    },
    {
      id: uUkm(8),
      name: 'Pandekar',
      description: 'Bela diri silat & kesenian tradisional Minangkabau.',
      contact: 'pandekar@unand.ac.id',
      logo_url: null,
      banner_url: null,
    },
    {
      id: uUkm(9),
      name: 'UKM PHP',
      description: 'Pengenalan hukum & politik, diskusi isu-isu aktual.',
      contact: 'ukmphp@unand.ac.id',
      logo_url: null,
      banner_url: null,
    },
    {
      id: uUkm(10),
      name: 'KSR PMI Unit UNAND',
      description: 'Relawan kesehatan & bantuan bencana kampus.',
      contact: 'ksr@unand.ac.id',
      logo_url: null,
      banner_url: null,
    },
    {
      id: uUkm(11),
      name: 'KOPMA',
      description: 'Koperasi mahasiswa, belajar wirausaha & manajemen bisnis.',
      contact: 'kopma@unand.ac.id',
      logo_url: null,
      banner_url: null,
    },
    {
      id: uUkm(12),
      name: 'Andalas Sinematografi',
      description: 'Produksi film, videografi & editing multimedia.',
      contact: 'sinematografi@unand.ac.id',
      logo_url: null,
      banner_url: null,
    },
    {
      id: uUkm(13),
      name: 'UKM Penalaran',
      description: 'Riset ilmiah, karya tulis & diskusi kritis.',
      contact: 'penalaran@unand.ac.id',
      logo_url: null,
      banner_url: null,
    },
    {
      id: uUkm(14),
      name: 'UKM PIKA',
      description: "Pengembangan ilmu Al-Qur'an, tahsin & tilawah.",
      contact: 'ukmpika@unand.ac.id',
      logo_url: null,
      banner_url: null,
    },
    {
      id: uUkm(15),
      name: 'PIKMAG',
      description: 'Konseling mahasiswa & layanan kesejahteraan kampus.',
      contact: 'pikmag@unand.ac.id',
      logo_url: null,
      banner_url: null,
    },
    {
      id: uUkm(16),
      name: 'HIPMI PT UNAND',
      description: 'Jaringan pengusaha muda & pengembangan wirausaha.',
      contact: 'hipmi@unand.ac.id',
      logo_url: null,
      banner_url: null,
    },
    {
      id: uUkm(17),
      name: 'Kosbema',
      description: 'Siaga bencana & penanggulangan bencana alam kampus.',
      contact: 'kosbema@unand.ac.id',
      logo_url: null,
      banner_url: null,
    },
    {
      id: uUkm(18),
      name: 'ADS (Andalas Debating Society)',
      description: 'Debat Bahasa Inggris & public speaking.',
      contact: 'ads@unand.ac.id',
      logo_url: null,
      banner_url: null,
    },
    {
      id: uUkm(19),
      name: 'Pramuka (Racana Swarnadwipa)',
      description:
          'Proses pendidikan di luar lingkungan melalui kegiatan yang beragam.',
      contact: 'pramuka@unand.ac.id',
      logo_url: null,
      banner_url: null,
    },
    {
      id: uUkm(20),
      name: 'Menwa (Resimen Mahasiswa)',
      description: 'Latihan disiplin militer & pengamanan kampus.',
      contact: 'menwa@unand.ac.id',
      logo_url: null,
      banner_url: null,
    },
  ];

  // 13 Postingan (12 dari post_dummy_data.dart + 1 Oprec AIESEC dari kDummyOprecPosts)
  const postsList = [
    {
      id: uPost(1),
      ukm_id: uUkm(7),
      created_by: uUser(3),
      category: 'event',
      badge: 'Workshop',
      title: 'Workshop Flutter & Dart 2026',
      description:
          'Workshop Flutter intensif dua hari untuk mahasiswa Unand. Kuota terbatas 40 orang.',
      content:
          'Neo Telemetri mengadakan workshop Flutter intensif selama dua hari. Peserta akan belajar state management, integrasi REST API, dan proses deployment aplikasi mobile.\n\nWorkshop terbuka untuk seluruh mahasiswa Universitas Andalas. Kuota terbatas 40 orang dan pendaftaran ditutup setelah kuota terpenuhi. Peserta yang menyelesaikan seluruh sesi akan mendapatkan sertifikat.',
      location: 'Gedung PKM Universitas Andalas',
      tags: ['#Flutter', '#Workshop', '#NeoTelemetri'],
      banner_url: '/uploads/public/images/firetech-neo.jpeg',
      published_at: daysFromNow(-1),
    },
    {
      id: uPost(2),
      ukm_id: uUkm(7),
      created_by: uUser(3),
      category: 'oprec',
      badge: 'Open Recruitment',
      title: 'Open Recruitment Anggota Baru Neo Telemetri',
      description:
          'Neo Telemetri membuka pendaftaran anggota baru divisi Programming, Multimedia, dan Jaringan.',
      content:
          'Hai mahasiswa Unand! Neo Telemetri membuka pendaftaran anggota baru divisi Programming, Multimedia, dan Jaringan. Syarat: mahasiswa aktif Unand, melampirkan CV atau portofolio.\n\nSeleksi terdiri dari tahap berkas dan wawancara. Informasi lengkap dapat dilihat pada booklet yang terlampir.',
      location: 'Sekretariat Neo Telemetri',
      tags: ['#Oprec', '#NeoTelemetri', '#MahasiswaUnand'],
      banner_url: '/uploads/public/images/hacker.jpg',
      published_at: daysFromNow(-2),
    },
    {
      id: uPost(13),
      ukm_id: uUkm(5),
      created_by: uUser(3),
      category: 'oprec',
      badge: 'Open Recruitment',
      title: 'Join AIESEC 2026',
      description:
          'Ayo Join AIESEC. Syarat: mahasiswa aktif Unand, melampirkan CV.',
      content:
          'Ayo Join AIESEC! Kembangkan potensi kepemimpinan internasionalmu bersama AIESEC in UNAND. Terbuka bagi mahasiswa aktif Universitas Andalas minimal semester 2 yang siap berkontribusi dalam proyek kepemudaan global.',
      location: 'Youth Hub AIESEC Unand',
      tags: ['#JoinAIESEC', '#AIESECUnand', '#Oprec2026'],
      banner_url: '/uploads/public/images/Poster_JA.jpg',
      published_at: daysFromNow(-3),
    },
    {
      id: uPost(3),
      ukm_id: uUkm(1),
      created_by: uUser(99),
      category: 'lomba',
      badge: 'Lomba Nasional',
      title: 'Lomba Jurnalistik Nasional 2026',
      description:
          'Delegasi UKPM Genta Andalas berangkat ke Jakarta untuk Lomba Jurnalistik Nasional.',
      content:
          'UKPM Genta Andalas mengirimkan delegasi ke Lomba Jurnalistik Nasional yang diselenggarakan di Jakarta. Tim akan mengikuti kategori liputan mendalam, fotografi jurnalistik, dan desain majalah.\n\nMari dukung perwakilan Universitas Andalas di kompetisi ini.',
      location: 'Jakarta',
      tags: ['#Jurnalistik', '#GentaAndalas', '#LombaNasional'],
      banner_url: null,
      published_at: daysFromNow(-4),
    },
    {
      id: uPost(4),
      ukm_id: uUkm(4),
      created_by: uUser(99),
      category: 'event',
      badge: 'Turnamen',
      title: 'Turnamen Futsal Antar Fakultas',
      description:
          'Turnamen futsal antar fakultas dengan total hadiah Rp5.000.000 untuk juara 1-3.',
      content:
          'UKO menyelenggarakan turnamen futsal antar fakultas. Setiap fakultas dapat mengirimkan maksimal dua tim.\n\nHadiah total Rp5.000.000 untuk juara 1-3. Pertandingan dilaksanakan di lapangan futsal kampus Limau Manis setiap akhir pekan.',
      location: 'Lapangan Futsal Limau Manis',
      tags: ['#Futsal', '#UKO', '#TurnamenKampus'],
      banner_url: null,
      published_at: daysFromNow(-5),
    },
    {
      id: uPost(5),
      ukm_id: uUkm(18),
      created_by: uUser(99),
      category: 'prestasi',
      badge: 'Prestasi',
      title: 'Juara 2 National University Debating Championship',
      description:
          'Tim ADS meraih Juara 2 di NUDC 2026 yang digelar di Universitas Gadjah Mada.',
      content:
          'Tim ADS berhasil meraih Juara 2 di National University Debating Championship (NUDC) 2026 yang diselenggarakan di Universitas Gadjah Mada.\n\nSelamat kepada seluruh anggota tim dan pelatih yang telah berlatih keras.',
      location: 'Universitas Gadjah Mada, Yogyakarta',
      tags: ['#Debat', '#NUDC2026', '#PrestasiUnand'],
      banner_url: null,
      published_at: daysFromNow(-6),
    },
    {
      id: uPost(6),
      ukm_id: uUkm(2),
      created_by: uUser(99),
      category: 'event',
      badge: 'Pentas Seni',
      title: 'Pentas Seni Akhir Tahun 2026',
      description:
          'Pertunjukan teater, tari, dan musik live dari mahasiswa Universitas Andalas.',
      content:
          'UKM Seni mengundang seluruh civitas akademika untuk hadir di Pentas Seni Akhir Tahun. Akan ada pertunjukan teater, tari, dan musik live dari divisi-divisi UKM Seni.',
      location: 'Auditorium Universitas Andalas',
      tags: ['#Seni', '#PentasSeni', '#UKMSeni'],
      banner_url: '/uploads/public/images/what-next.jpg',
      published_at: daysFromNow(-7),
    },
    {
      id: uPost(7),
      ukm_id: uUkm(6),
      created_by: uUser(99),
      category: 'pengumuman',
      badge: 'Pengumuman',
      title: 'Pendakian Gunung Marapi',
      description:
          'Pendakian rutin 5-7 November. Peserta wajib mengikuti briefing sebelum keberangkatan.',
      content:
          'Pendakian rutin MAPALA ke Gunung Marapi dijadwalkan selama tiga hari. Peserta wajib mengikuti briefing di Sekretariat MAPALA dan membawa perlengkapan standar pendakian.',
      location: 'Gunung Marapi, Sumatera Barat',
      tags: ['#Mapala', '#Pendakian', '#Marapi'],
      banner_url: '/uploads/public/images/karhutla.jpg',
      published_at: daysFromNow(-8),
    },
    {
      id: uPost(8),
      ukm_id: uUkm(3),
      created_by: uUser(99),
      category: 'event',
      badge: 'Kajian',
      title: 'Kajian Rutin: Fiqih Muamalah',
      description:
          'Kajian rutin bersama Ustadz Ahmad di Masjid Kampus, Jumat pukul 13.30 WIB.',
      content:
          "FKI Rabbani mengadakan kajian rutin dengan tema Fiqih Muamalah bersama Ustadz Ahmad di Masjid Kampus pada hari Jumat pukul 13.30 WIB. Peserta disarankan membawa Al-Qur'an dan buku catatan.",
      location: 'Masjid Kampus Universitas Andalas',
      tags: ['#Kajian', '#Rabbani', '#FiqihMuamalah'],
      banner_url: null,
      published_at: daysFromNow(-9),
    },
    {
      id: uPost(9),
      ukm_id: uUkm(12),
      created_by: uUser(99),
      category: 'oprec',
      badge: 'Open Recruitment',
      title: 'Open Recruitment Divisi Videografi',
      description:
          'Perekrutan khusus divisi Videografi untuk mahasiswa yang suka membuat konten video.',
      content:
          'Andalas Sinematografi membuka perekrutan khusus divisi Videografi. Kamu yang suka membuat konten video, menulis naskah, atau mengedit gambar bergerak, yuk gabung!',
      location: 'Sekretariat Andalas Sinematografi',
      tags: ['#Oprec', '#Videografi', '#Sinematografi'],
      banner_url: '/uploads/public/images/wowok.jpg',
      published_at: daysFromNow(-20),
    },
    {
      id: uPost(10),
      ukm_id: uUkm(10),
      created_by: uUser(99),
      category: 'event',
      badge: 'Sosial',
      title: 'Donor Darah Massal Kampus Unand',
      description:
          'Donor darah massal bersama PMI Kota Padang di Gedung PKM lantai 1.',
      content:
          'KSR PMI Unit UNAND bekerja sama dengan PMI Kota Padang mengadakan donor darah massal di Gedung PKM lantai 1 pukul 08.00-14.00 WIB.',
      location: 'Gedung PKM Lantai 1',
      tags: ['#DonorDarah', '#KSRPMI', '#Sosial'],
      banner_url: null,
      published_at: daysFromNow(-11),
    },
    {
      id: uPost(11),
      ukm_id: uUkm(5),
      created_by: uUser(3),
      category: 'event',
      badge: 'Festival Budaya',
      title: 'Global Village: Cultural Exchange Festival',
      description:
          'Festival pertukaran budaya dengan mahasiswa asing, booth makanan, dan talkshow.',
      content:
          'AIESEC Unand menghadirkan Global Village, festival pertukaran budaya dengan mahasiswa asing. Ada booth makanan, pertunjukan seni, dan talkshow tentang pengalaman pertukaran pelajar.',
      location: 'Lapangan Rektorat Universitas Andalas',
      tags: ['#GlobalVillage', '#AIESEC', '#CulturalExchange'],
      banner_url: '/uploads/public/images/aiesec.png',
      published_at: daysFromNow(-12),
    },
    {
      id: uPost(12),
      ukm_id: uUkm(13),
      created_by: uUser(99),
      category: 'prestasi',
      badge: 'Prestasi Nasional',
      title: 'Tim Unand Raih Emas di PIMNAS 2026',
      description:
          'Tim PKM dari UKM Penalaran meraih medali emas kategori PKM-KC di PIMNAS 2026.',
      content:
          'Tim PKM dari UKM Penalaran berhasil meraih medali emas di Pekan Ilmiah Mahasiswa Nasional (PIMNAS) 2026 untuk kategori PKM-KC.',
      location: 'PIMNAS 2026',
      tags: ['#PIMNAS2026', '#PKM', '#PrestasiUnand'],
      banner_url: '/uploads/public/images/Poster_JA.jpg',
      published_at: daysFromNow(-13),
    },
  ];

  await db.withTransaction(async (client) => {
    // Bersihkan isi tabel berurutan agar seed idempoten saat dijalankan ulang
    await client.query(`
      TRUNCATE TABLE
        notifications,
        oprec_status_history,
        oprec_registration_files,
        oprec_registrations,
        oprec_required_files,
        oprec_details,
        comment_reports,
        comment_likes,
        comments,
        post_likes,
        post_attachments,
        posts,
        follows,
        ukm_admins,
        ukm,
        users
      RESTART IDENTITY CASCADE;
    `);

    // 1. Users (3 akun tim + 1 superadmin)
    const users = [
      [
        uUser(1),
        '2411522013',
        'Aldo Septia Elvawan',
        'aldo@student.unand.ac.id',
        '081234567001',
        passwordMahasiswaHash,
        false,
      ],
      [
        uUser(2),
        '2411521002',
        'Farrel Ghufran Rahman',
        'farrel@student.unand.ac.id',
        '081234567002',
        passwordMahasiswaHash,
        false,
      ],
      [
        uUser(3),
        '2411522010',
        'Lutfi Hazel Muhammad',
        'lutfi@student.unand.ac.id',
        '081234567003',
        passwordMahasiswaHash,
        false,
      ],
      [
        uUser(99),
        '2400000001',
        'Superadmin UKM Hub',
        'superadmin@unand.ac.id',
        '081100000099',
        passwordAdminHash,
        true,
      ],
    ];

    for (const u of users) {
      await client.query(
        `INSERT INTO users (id, nim, nama, email, no_hp, password_hash, is_superadmin)
         VALUES ($1, $2, $3, $4, $5, $6, $7)`,
        u
      );
    }

    // 2. UKM (20 UKM)
    for (const ukm of ukmList) {
      await client.query(
        `INSERT INTO ukm (id, name, description, contact, logo_url, banner_url, is_verified)
         VALUES ($1, $2, $3, $4, $5, $6, true)`,
        [
          ukm.id,
          ukm.name,
          ukm.description,
          ukm.contact,
          ukm.logo_url,
          ukm.banner_url,
        ]
      );
    }

    // 3. ukm_admins (Lutfi mengelola AIESEC & Neo Telemetri)
    await client.query(
      `INSERT INTO ukm_admins (user_id, ukm_id) VALUES ($1, $2), ($1, $3)`,
      [uUser(3), uUkm(5), uUkm(7)]
    );

    // 4. follows (Aldo & Farrel mengikuti AIESEC & Neo Telemetri di awal)
    await client.query(
      `INSERT INTO follows (user_id, ukm_id)
       VALUES ($1, $3), ($1, $4), ($2, $3), ($2, $4)`,
      [uUser(1), uUser(2), uUkm(5), uUkm(7)]
    );

    // 5. Posts
    for (const p of postsList) {
      await client.query(
        `INSERT INTO posts
          (id, ukm_id, created_by, category, badge, title, description, content, location, tags, banner_url, published_at)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12)`,
        [
          p.id,
          p.ukm_id,
          p.created_by,
          p.category,
          p.badge,
          p.title,
          p.description,
          p.content,
          p.location,
          p.tags,
          p.banner_url,
          p.published_at,
        ]
      );
    }

    // 6. Post Attachments
    const attachments = [
      [
        uAtt(1),
        uPost(1),
        'document',
        'Panduan Workshop Flutter.pdf',
        '/uploads/public/attachments/panduan-workshop-flutter.pdf',
        245760,
      ],
      [
        uAtt(2),
        uPost(2),
        'document',
        'Booklet Oprec Neo Telemetri.pdf',
        '/uploads/public/attachments/booklet-oprec-neo-telemetri.pdf',
        1048576,
      ],
      [
        uAtt(3),
        uPost(11),
        'image',
        'Poster Global Village.png',
        '/uploads/public/images/aiesec.png',
        512000,
      ],
    ];
    for (const att of attachments) {
      await client.query(
        `INSERT INTO post_attachments (id, post_id, type, name, url, size_bytes)
         VALUES ($1, $2, $3, $4, $5, $6)`,
        att
      );
    }

    // 7. Oprec Details (Wajib ada untuk setiap post berkategori 'oprec')
    // - Oprec 1 (OPEN): Join AIESEC 2026 (uPost(13))
    await client.query(
      `INSERT INTO oprec_details (post_id, open_at, close_at, poster_url, requirements, terms)
       VALUES ($1, $2, $3, $4, $5, $6)`,
      [
        uPost(13),
        daysFromNow(-5),
        daysFromNow(14),
        '/uploads/public/images/Poster_JA.jpg',
        [
          'Mahasiswa aktif Universitas Andalas',
          'Minimal semester 2',
          'Mampu berkomunikasi dalam bahasa Inggris',
          'Bersedia mengikuti seluruh tahap seleksi',
        ],
        [
          'Seluruh anggota wajib hadir tepat waktu dalam setiap agenda.',
          'Data yang dikirim harus benar dan dapat dipertanggungjawabkan.',
          'Keputusan panitia seleksi tidak dapat diganggu gugat.',
          'Anggota wajib mengikuti seluruh rangkaian kaderisasi resmi.',
        ],
      ]
    );

    // - Oprec 2 (OPEN): Open Recruitment Neo Telemetri (uPost(2))
    await client.query(
      `INSERT INTO oprec_details (post_id, open_at, close_at, poster_url, requirements, terms)
       VALUES ($1, $2, $3, $4, $5, $6)`,
      [
        uPost(2),
        daysFromNow(-4),
        daysFromNow(18),
        '/uploads/public/images/ocneotelemetri.jpeg',
        [
          'Mahasiswa aktif Universitas Andalas',
          'Tertarik di bidang Programming, Multimedia, atau Jaringan',
        ],
        ['Anggota wajib mengikuti seluruh rangkaian kaderisasi resmi.'],
      ]
    );

    // - Oprec 3 (CLOSED untuk uji filter status=closed): Andalas Sinematografi (uPost(9))
    await client.query(
      `INSERT INTO oprec_details (post_id, open_at, close_at, poster_url, requirements, terms)
       VALUES ($1, $2, $3, $4, $5, $6)`,
      [
        uPost(9),
        daysFromNow(-25),
        daysFromNow(-5),
        '/uploads/public/images/oprec_andalas_sinematografi.jpg',
        ['Mahasiswa aktif Universitas Andalas', 'Menyukai produksi video'],
        ['Wajib mengikuti sesi hunting karya bersama.'],
      ]
    );

    // 8. Oprec Required Files (persis mengikuti kDummyOprecPosts di Flutter)
    const slots = [
      // Slot AIESEC
      [uSlot(1), uPost(13), 'Pas Foto', 'image', true, 0],
      [uSlot(2), uPost(13), 'KTM', 'pdf', true, 1],
      [uSlot(3), uPost(13), 'CV', 'pdf', true, 2],
      // Slot Neo Telemetri
      [uSlot(4), uPost(2), 'KTM', 'pdf', true, 0],
      [uSlot(5), uPost(2), 'CV atau Portofolio', 'any', true, 1],
      [uSlot(6), uPost(2), 'Dokumen Tambahan', 'pdf', false, 2],
      // Slot Andalas Sinematografi (closed)
      [uSlot(7), uPost(9), 'KTM', 'pdf', true, 0],
    ];
    for (const slot of slots) {
      await client.query(
        `INSERT INTO oprec_required_files (id, post_id, label, accept, is_required, sort_order)
         VALUES ($1, $2, $3, $4, $5, $6)`,
        slot
      );
    }

    // 9. Post Likes & Comments contoh (termasuk balasan pengurus UKM -> is_organizer = true)
    await client.query(
      `INSERT INTO post_likes (user_id, post_id)
       VALUES ($1, $3), ($2, $3), ($2, $4)`,
      [uUser(1), uUser(2), uPost(1), uPost(2)]
    );

    await client.query(
      `INSERT INTO comments (id, post_id, user_id, parent_id, reply_to_id, content, created_at)
       VALUES ($1, $2, $3, NULL, NULL, $4, $5)`,
      [
        uComment(1),
        uPost(1),
        uUser(2),
        'Apakah workshop ini boleh diikuti mahasiswa lintas fakultas dari semester awal, min?',
        daysFromNow(-0.5),
      ]
    );

    await client.query(
      `INSERT INTO comments (id, post_id, user_id, parent_id, reply_to_id, content, created_at)
       VALUES ($1, $2, $3, $4, $4, $5, $6)`,
      [
        uComment(2),
        uPost(1),
        uUser(3), // Lutfi adalah admin Neo Telemetri -> tampil sebagai is_organizer = true
        uComment(1),
        'Tentu boleh banget! Terbuka untuk seluruh mahasiswa aktif Universitas Andalas.',
        daysFromNow(-0.4),
      ]
    );

    // 10. Notifications contoh awal untuk Aldo (new_post dari UKM yang diikuti)
    await client.query(
      `INSERT INTO notifications (id, user_id, type, title, body, ref_id, post_id, is_read, created_at)
       VALUES
        ($1, $3, 'new_post', 'Neo Telemetri memposting kabar baru', 'Workshop Flutter & Dart 2026', $4, $4, false, $6),
        ($2, $3, 'new_post', 'AIESEC memposting kabar baru', 'Join AIESEC 2026', $5, $5, false, $7)`,
      [
        uNotif(1),
        uNotif(2),
        uUser(1),
        uPost(1),
        uPost(13),
        daysFromNow(-1),
        daysFromNow(-3),
      ]
    );
  });

  await db.pool.end();
  console.log(
    '[Seed] Data awal sukses diisi: 4 akun uji, 20 UKM, 13 postingan (2 oprec aktif + 1 oprec tutup), 7 slot berkas, komentar, dan notifikasi.'
  );
}

runSeed().catch((err) => {
  console.error('[Seed] Gagal mengisi seed data:', err);
  process.exitCode = 1;
});
