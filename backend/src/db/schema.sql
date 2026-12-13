-- =============================================================================
-- DDL PostgreSQL Resmi: UKM Hub Unand (5 ENUM + 16 Tabel)
-- Acuan: docs/api-contract.md (Pembaruan 6 Nov 2026)
-- =============================================================================

CREATE TYPE post_category AS ENUM ('event','lomba','prestasi','oprec','pengumuman');
CREATE TYPE attachment_type AS ENUM ('image','video','document');
CREATE TYPE registration_status AS ENUM
  ('menunggu','seleksi','wawancara','diterima','ditolak','dibatalkan');
CREATE TYPE file_accept AS ENUM ('image','pdf','any');
CREATE TYPE notification_type AS ENUM ('new_post','comment_reply','registration_status');

-- 1. Autentikasi
CREATE TABLE users (
  id            uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  nim           char(10) NOT NULL UNIQUE CHECK (nim ~ '^[0-9]{10}$'),
  nama          varchar(100) NOT NULL,
  email         varchar(150) NOT NULL,
  no_hp         varchar(20) NOT NULL,
  password_hash varchar(255) NOT NULL,
  avatar_url    varchar(500),
  is_superadmin boolean NOT NULL DEFAULT false,
  created_at    timestamptz NOT NULL DEFAULT now(),
  updated_at    timestamptz NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX uq_users_email ON users (lower(email));

-- 2–6. Modul 1: Direktori dan Feed UKM
CREATE TABLE ukm (
  id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name        varchar(100) NOT NULL UNIQUE,
  description text NOT NULL,
  contact     varchar(255),
  logo_url    varchar(500),
  banner_url  varchar(500),
  is_verified boolean NOT NULL DEFAULT true,
  created_at  timestamptz NOT NULL DEFAULT now(),
  updated_at  timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE ukm_admins (
  user_id    uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  ukm_id     uuid NOT NULL REFERENCES ukm(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, ukm_id)
);

CREATE TABLE follows (
  user_id     uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  ukm_id      uuid NOT NULL REFERENCES ukm(id) ON DELETE CASCADE,
  followed_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, ukm_id)
);
CREATE INDEX ix_follows_ukm ON follows (ukm_id);

CREATE TABLE posts (
  id           uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  ukm_id       uuid NOT NULL REFERENCES ukm(id) ON DELETE CASCADE,
  created_by   uuid REFERENCES users(id) ON DELETE SET NULL,
  category     post_category NOT NULL,
  badge        varchar(50),
  title        varchar(200) NOT NULL,
  description  varchar(500) NOT NULL,
  content      text NOT NULL,
  location     varchar(150),
  tags         text[] NOT NULL DEFAULT '{}',
  banner_url   varchar(500),
  published_at timestamptz NOT NULL DEFAULT now(),
  created_at   timestamptz NOT NULL DEFAULT now(),
  updated_at   timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ix_posts_feed ON posts (published_at DESC);
CREATE INDEX ix_posts_ukm ON posts (ukm_id, published_at DESC);
CREATE INDEX ix_posts_category ON posts (category, published_at DESC);

CREATE TABLE post_attachments (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  post_id    uuid NOT NULL REFERENCES posts(id) ON DELETE CASCADE,
  type       attachment_type NOT NULL,
  name       varchar(255) NOT NULL,
  url        varchar(500) NOT NULL,
  size_bytes integer NOT NULL CHECK (size_bytes >= 0),
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ix_attachments_post ON post_attachments (post_id);

-- 7–10. Modul 2: Interaksi Sosial
CREATE TABLE post_likes (
  user_id    uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  post_id    uuid NOT NULL REFERENCES posts(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, post_id)
);
CREATE INDEX ix_post_likes_post ON post_likes (post_id);

CREATE TABLE comments (
  id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  post_id     uuid NOT NULL REFERENCES posts(id) ON DELETE CASCADE,
  user_id     uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  parent_id   uuid REFERENCES comments(id) ON DELETE CASCADE,
  reply_to_id uuid REFERENCES comments(id) ON DELETE SET NULL,
  content     text NOT NULL CHECK (char_length(content) BETWEEN 3 AND 1000),
  edited_at   timestamptz,
  created_at  timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ix_comments_post ON comments (post_id, created_at);
CREATE INDEX ix_comments_parent ON comments (parent_id);

CREATE TABLE comment_likes (
  user_id    uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  comment_id uuid NOT NULL REFERENCES comments(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, comment_id)
);
CREATE INDEX ix_comment_likes_comment ON comment_likes (comment_id);

CREATE TABLE comment_reports (
  id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  comment_id  uuid NOT NULL REFERENCES comments(id) ON DELETE CASCADE,
  reporter_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  reason      varchar(20) NOT NULL
              CHECK (reason IN ('spam','kasar','tidak_relevan','lainnya')),
  resolved_at timestamptz,
  created_at  timestamptz NOT NULL DEFAULT now(),
  UNIQUE (comment_id, reporter_id)
);

-- 11–15. Modul 3: Open Recruitment
CREATE TABLE oprec_details (
  post_id      uuid PRIMARY KEY REFERENCES posts(id) ON DELETE CASCADE,
  open_at      timestamptz NOT NULL,
  close_at     timestamptz NOT NULL,
  poster_url   varchar(500),
  requirements text[] NOT NULL DEFAULT '{}',
  terms        text[] NOT NULL DEFAULT '{}',
  CHECK (close_at > open_at)
);

CREATE TABLE oprec_required_files (
  id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  post_id     uuid NOT NULL REFERENCES oprec_details(post_id) ON DELETE CASCADE,
  label       varchar(100) NOT NULL,
  accept      file_accept NOT NULL,
  is_required boolean NOT NULL DEFAULT true,
  sort_order  smallint NOT NULL DEFAULT 0
);
CREATE INDEX ix_required_files_post ON oprec_required_files (post_id, sort_order);

CREATE TABLE oprec_registrations (
  id              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id         uuid NOT NULL REFERENCES users(id),
  post_id         uuid NOT NULL REFERENCES posts(id),
  full_name       varchar(100) NOT NULL CHECK (char_length(full_name) >= 3),
  nim             char(10) NOT NULL CHECK (nim ~ '^[0-9]{10}$'),
  prodi           varchar(100) NOT NULL CHECK (char_length(prodi) >= 2),
  whatsapp        varchar(16) NOT NULL CHECK (whatsapp ~ '^(\+62|62|0)8[0-9]{8,11}$'),
  motivation      text NOT NULL CHECK (char_length(motivation) BETWEEN 20 AND 1000),
  status          registration_status NOT NULL DEFAULT 'menunggu',
  submitted_at    timestamptz NOT NULL DEFAULT now(),
  updated_at      timestamptz NOT NULL DEFAULT now(),
  cancelled_at    timestamptz
);
CREATE UNIQUE INDEX uq_active_registration
  ON oprec_registrations (user_id, post_id) WHERE status <> 'dibatalkan';
CREATE INDEX ix_registrations_user ON oprec_registrations (user_id, submitted_at DESC);
CREATE INDEX ix_registrations_post ON oprec_registrations (post_id, status);

CREATE TABLE oprec_registration_files (
  id               uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  registration_id  uuid NOT NULL REFERENCES oprec_registrations(id) ON DELETE CASCADE,
  required_file_id uuid NOT NULL REFERENCES oprec_required_files(id),
  file_name        varchar(255) NOT NULL,
  file_path        varchar(500) NOT NULL,
  file_size_bytes  integer NOT NULL CHECK (file_size_bytes <= 2097152),
  file_mime        varchar(100) NOT NULL
                   CHECK (file_mime IN ('application/pdf','image/jpeg','image/png')),
  uploaded_at      timestamptz NOT NULL DEFAULT now(),
  UNIQUE (registration_id, required_file_id)
);

CREATE TABLE oprec_status_history (
  id              bigserial PRIMARY KEY,
  registration_id uuid NOT NULL REFERENCES oprec_registrations(id) ON DELETE CASCADE,
  from_status     registration_status,
  to_status       registration_status NOT NULL,
  note            text,
  changed_by      varchar(20) NOT NULL CHECK (changed_by IN ('mahasiswa','admin')),
  changed_at      timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ix_history_registration ON oprec_status_history (registration_id, changed_at);

-- 16. Bersama: Notifikasi
CREATE TABLE notifications (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id    uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  type       notification_type NOT NULL,
  title      varchar(150) NOT NULL,
  body       varchar(300) NOT NULL,
  ref_id     uuid,
  post_id    uuid REFERENCES posts(id) ON DELETE CASCADE,
  is_read    boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now(),
  pushed_at  timestamptz
);
CREATE INDEX ix_notifications_user ON notifications (user_id, created_at DESC);
CREATE INDEX ix_notifications_unread ON notifications (user_id) WHERE is_read = false;
