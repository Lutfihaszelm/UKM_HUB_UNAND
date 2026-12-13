-- Foto profil pengguna (13 Des 2026). Aman dijalankan berulang, juga pada
-- database yang sudah berisi data: user lama mendapat avatar_url NULL.
ALTER TABLE users ADD COLUMN IF NOT EXISTS avatar_url varchar(500);
