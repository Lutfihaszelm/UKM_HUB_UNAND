const path = require('path');
require('dotenv').config({ path: path.resolve(__dirname, '../../.env') });

const env = {
  port: Number(process.env.PORT) || 3000,
  db: {
    host: process.env.DB_HOST || 'localhost',
    port: Number(process.env.DB_PORT) || 5432,
    database: process.env.DB_NAME || 'ukm_hub_unand',
    user: process.env.DB_USER || 'postgres',
    password: process.env.DB_PASSWORD || 'postgres',
  },
  jwtSecret:
    process.env.JWT_SECRET || 'ukm_hub_unand_kelompok2_jwt_secret_2026_dev',
  jwtExpiresInSeconds: Number(process.env.JWT_EXPIRES_IN_SECONDS) || 604800,
  uploadsPublicDir: path.resolve(__dirname, '../../uploads/public'),
  uploadsPrivateDir: path.resolve(__dirname, '../../uploads/private'),
};

module.exports = env;
