-- Tambahan FCM. Aman dijalankan berulang, juga pada database yang sudah berisi data.
-- DEFAULT now() sekali pakai: notifikasi lama dianggap sudah terkirim.
ALTER TABLE notifications ADD COLUMN IF NOT EXISTS pushed_at timestamptz DEFAULT now();
ALTER TABLE notifications ALTER COLUMN pushed_at DROP DEFAULT;
CREATE INDEX IF NOT EXISTS ix_notifications_unpushed ON notifications (created_at) WHERE pushed_at IS NULL;

CREATE TABLE IF NOT EXISTS device_tokens (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id    uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  fid        text NOT NULL UNIQUE,
  platform   text NOT NULL DEFAULT 'android',
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS ix_device_tokens_user ON device_tokens (user_id);
