-- FiberPatrol PostgreSQL Schema (Giai đoạn 1)

CREATE TABLE IF NOT EXISTS users (
  id TEXT PRIMARY KEY,
  username TEXT NOT NULL UNIQUE,
  email TEXT NOT NULL UNIQUE,
  password_hash TEXT NOT NULL,
  full_name TEXT NOT NULL,
  role TEXT NOT NULL CHECK (role IN ('admin', 'dispatcher', 'technician')),
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_users_role ON users (role);
CREATE INDEX IF NOT EXISTS idx_users_email_lower ON users (LOWER(email));
CREATE INDEX IF NOT EXISTS idx_users_username_lower ON users (LOWER(username));

CREATE TABLE IF NOT EXISTS refresh_tokens (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  token_hash TEXT NOT NULL UNIQUE,
  expires_at TIMESTAMPTZ NOT NULL,
  revoked_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_refresh_tokens_user_id ON refresh_tokens (user_id);

CREATE TABLE IF NOT EXISTS patrol_sessions (
  id TEXT PRIMARY KEY,
  technician_id TEXT NOT NULL REFERENCES users(id),
  technician_email TEXT NOT NULL,
  technician_name TEXT NOT NULL,
  route_code TEXT NOT NULL,
  patrol_name TEXT NOT NULL,
  status TEXT NOT NULL CHECK (status IN ('in_progress', 'paused', 'completed')),
  gps_interval_sec INTEGER NOT NULL CHECK (gps_interval_sec > 0),
  gps_distance_filter_m DOUBLE PRECISION NOT NULL CHECK (gps_distance_filter_m >= 0),
  started_at TIMESTAMPTZ NOT NULL,
  paused_at TIMESTAMPTZ,
  ended_at TIMESTAMPTZ,
  submitted_at TIMESTAMPTZ,
  active_duration_sec INTEGER NOT NULL DEFAULT 0 CHECK (active_duration_sec >= 0),
  total_distance_m DOUBLE PRECISION NOT NULL DEFAULT 0 CHECK (total_distance_m >= 0),
  current_segment_index INTEGER NOT NULL DEFAULT 0 CHECK (current_segment_index >= 0),
  initial_note TEXT,
  reference_route_name TEXT,
  summary_note TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_patrol_sessions_status ON patrol_sessions (status);
CREATE INDEX IF NOT EXISTS idx_patrol_sessions_tech_id ON patrol_sessions (technician_id);
CREATE INDEX IF NOT EXISTS idx_patrol_sessions_updated_at ON patrol_sessions (updated_at DESC);

CREATE TABLE IF NOT EXISTS gps_points (
  id TEXT PRIMARY KEY,
  patrol_id TEXT NOT NULL REFERENCES patrol_sessions(id) ON DELETE CASCADE,
  sequence_no INTEGER NOT NULL CHECK (sequence_no >= 1),
  segment_index INTEGER NOT NULL CHECK (segment_index >= 0),
  latitude DOUBLE PRECISION NOT NULL CHECK (latitude >= -90 AND latitude <= 90),
  longitude DOUBLE PRECISION NOT NULL CHECK (longitude >= -180 AND longitude <= 180),
  altitude DOUBLE PRECISION,
  accuracy DOUBLE PRECISION NOT NULL CHECK (accuracy >= 0),
  speed DOUBLE PRECISION NOT NULL CHECK (speed >= 0),
  recorded_at TIMESTAMPTZ NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_gps_points_patrol_seq
  ON gps_points (patrol_id, segment_index, sequence_no);

CREATE TABLE IF NOT EXISTS patrol_photos (
  id TEXT PRIMARY KEY,
  patrol_id TEXT NOT NULL REFERENCES patrol_sessions(id) ON DELETE CASCADE,
  technician_id TEXT NOT NULL REFERENCES users(id),
  file_name TEXT NOT NULL,
  file_size_bytes INTEGER NOT NULL CHECK (file_size_bytes > 0),
  file_sha256 TEXT NOT NULL,
  remote_storage_path TEXT NOT NULL,
  latitude DOUBLE PRECISION NOT NULL CHECK (latitude >= -90 AND latitude <= 90),
  longitude DOUBLE PRECISION NOT NULL CHECK (longitude >= -180 AND longitude <= 180),
  altitude DOUBLE PRECISION,
  captured_at TIMESTAMPTZ NOT NULL,
  watermark_text TEXT NOT NULL,
  exif_written BOOLEAN NOT NULL DEFAULT TRUE,
  note TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_patrol_photos_patrol_captured
  ON patrol_photos (patrol_id, captured_at ASC);

CREATE TABLE IF NOT EXISTS patrol_reports (
  id TEXT PRIMARY KEY,
  patrol_id TEXT NOT NULL UNIQUE REFERENCES patrol_sessions(id) ON DELETE CASCADE,
  technician_id TEXT NOT NULL REFERENCES users(id),
  server_report_code TEXT NOT NULL UNIQUE,
  gps_point_count INTEGER NOT NULL CHECK (gps_point_count >= 0),
  photo_count INTEGER NOT NULL CHECK (photo_count >= 0),
  active_duration_sec INTEGER NOT NULL DEFAULT 0,
  total_distance_m DOUBLE PRECISION NOT NULL DEFAULT 0,
  summary_note TEXT,
  started_at TIMESTAMPTZ,
  ended_at TIMESTAMPTZ,
  submitted_at TIMESTAMPTZ,
  ingested_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE SEQUENCE IF NOT EXISTS patrol_report_code_seq START 1;

CREATE TABLE IF NOT EXISTS webhook_events (
  webhook_id TEXT PRIMARY KEY,
  patrol_id TEXT NOT NULL,
  payload JSONB NOT NULL,
  received_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
