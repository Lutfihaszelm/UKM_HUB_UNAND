const path = require('path');
require('dotenv').config({ path: path.resolve(__dirname, '../../.env') });

// Tanpa rahasia JWT sendiri, siapa pun yang membaca repo bisa memalsukan token.
// Lebih aman server gagal start daripada diam-diam memakai nilai bawaan.
if (!process.env.JWT_SECRET || process.env.JWT_SECRET.length < 32) {
  throw new Error(
    'JWT_SECRET di backend/.env wajib diisi (minimal 32 karakter). Salin .env.example lalu isi nilainya.'
  );
}

const env = {
  port: Number(process.env.PORT) || 3000,
  db: {
    host: process.env.DB_HOST || 'localhost',
    port: Number(process.env.DB_PORT) || 5432,
    database: process.env.DB_NAME || 'ukm_hub_unand',
    user: process.env.DB_USER || 'postgres',
    password: process.env.DB_PASSWORD || 'postgres',
  },
  jwtSecret: process.env.JWT_SECRET,
  jwtExpiresInSeconds: Number(process.env.JWT_EXPIRES_IN_SECONDS) || 604800,
  uploadsPublicDir: path.resolve(__dirname, '../../uploads/public'),
  uploadsPrivateDir: path.resolve(__dirname, '../../uploads/private'),
};

module.exports = env;
