-- ==============================================================================
-- FiberPatrol — Supabase Staging PostgreSQL DDL, Storage, RLS & Webhook Trigger
-- Khớp 1-to-1 với SQLite SSOT (Tài liệu 02), Tài liệu 03 & PROJECT.md
-- ==============================================================================

-- 0. Hàm trigger tự động cập nhật updated_at
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;

-- 1. Bảng public.patrol_sessions
CREATE TABLE IF NOT EXISTS public.patrol_sessions (
  id                     uuid PRIMARY KEY,
  technician_id          uuid NOT NULL REFERENCES auth.users(id) ON DELETE RESTRICT,
  technician_email       text NOT NULL,
  technician_name        text NOT NULL,
  route_code             text NOT NULL,
  patrol_name            text NOT NULL,
  initial_note           text NULL,
  reference_route_name   text NULL,
  status                 text NOT NULL DEFAULT 'in_progress'
                           CHECK (status IN ('in_progress', 'paused', 'completed')),
  gps_interval_sec       integer NOT NULL DEFAULT 10 CHECK (gps_interval_sec > 0),
  gps_distance_filter_m  double precision NOT NULL DEFAULT 15.0 CHECK (gps_distance_filter_m >= 0),
  started_at             timestamptz NOT NULL,
  paused_at              timestamptz NULL,
  ended_at               timestamptz NULL,
  active_duration_sec    integer NOT NULL DEFAULT 0 CHECK (active_duration_sec >= 0),
  total_distance_m       double precision NOT NULL DEFAULT 0.0 CHECK (total_distance_m >= 0),
  current_segment_index  integer NOT NULL DEFAULT 0 CHECK (current_segment_index >= 0),
  summary_note           text NULL,
  submitted_at           timestamptz NULL,
  gps_point_count        integer NOT NULL DEFAULT 0 CHECK (gps_point_count >= 0),
  photo_count            integer NOT NULL DEFAULT 0 CHECK (photo_count >= 0),
  created_at             timestamptz NOT NULL DEFAULT now(),
  updated_at             timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_sb_sessions_tech_status
  ON public.patrol_sessions (technician_id, status);

CREATE INDEX IF NOT EXISTS idx_sb_sessions_completed_submitted
  ON public.patrol_sessions (status, submitted_at)
  WHERE status = 'completed';

DROP TRIGGER IF EXISTS trg_patrol_sessions_updated_at ON public.patrol_sessions;
CREATE TRIGGER trg_patrol_sessions_updated_at
  BEFORE UPDATE ON public.patrol_sessions
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- 2. Bảng public.gps_points
CREATE TABLE IF NOT EXISTS public.gps_points (
  id              uuid PRIMARY KEY, -- client_point_id (idempotency key)
  patrol_id       uuid NOT NULL REFERENCES public.patrol_sessions(id) ON DELETE CASCADE,
  technician_id   uuid NOT NULL REFERENCES auth.users(id) ON DELETE RESTRICT,
  sequence_no     integer NOT NULL CHECK (sequence_no >= 1),
  segment_index   integer NOT NULL DEFAULT 0 CHECK (segment_index >= 0),
  latitude        double precision NOT NULL CHECK (latitude BETWEEN -90.0 AND 90.0),
  longitude       double precision NOT NULL CHECK (longitude BETWEEN -180.0 AND 180.0),
  altitude        double precision NOT NULL DEFAULT 0.0,
  accuracy        double precision NOT NULL DEFAULT 0.0 CHECK (accuracy >= 0.0),
  speed           double precision NOT NULL DEFAULT 0.0 CHECK (speed >= 0.0),
  "timestamp"     timestamptz NOT NULL, -- 1-to-1 với SQLite gps_points.timestamp
  created_at      timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_sb_gps_patrol_seq
  ON public.gps_points (patrol_id, sequence_no);

CREATE INDEX IF NOT EXISTS idx_sb_gps_technician
  ON public.gps_points (technician_id);

-- 3. Bảng public.patrol_photos
CREATE TABLE IF NOT EXISTS public.patrol_photos (
  id                   uuid PRIMARY KEY, -- client_photo_id (idempotency key)
  patrol_id            uuid NOT NULL REFERENCES public.patrol_sessions(id) ON DELETE CASCADE,
  technician_id        uuid NOT NULL REFERENCES auth.users(id) ON DELETE RESTRICT,
  file_name            text NOT NULL,
  file_size_bytes      bigint NOT NULL CHECK (file_size_bytes > 0),
  file_sha256          text NOT NULL CHECK (char_length(file_sha256) = 64),
  remote_storage_path  text NOT NULL, -- <technician_id>/<patrol_id>/<id>.jpg
  latitude             double precision NOT NULL CHECK (latitude BETWEEN -90.0 AND 90.0),
  longitude            double precision NOT NULL CHECK (longitude BETWEEN -180.0 AND 180.0),
  altitude             double precision NULL,
  captured_at          timestamptz NOT NULL,
  watermark_text       text NOT NULL, -- CHỈ chứa Vĩ độ, Kinh độ và Ngày/Giờ
  exif_written         boolean NOT NULL DEFAULT true,
  note                 text NULL,
  created_at           timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_sb_photos_patrol_captured
  ON public.patrol_photos (patrol_id, captured_at);

-- 4. Bảng public.patrol_reports
CREATE TABLE IF NOT EXISTS public.patrol_reports (
  id                    uuid PRIMARY KEY,
  patrol_id             uuid NOT NULL UNIQUE REFERENCES public.patrol_sessions(id) ON DELETE CASCADE,
  technician_id         uuid NOT NULL REFERENCES auth.users(id) ON DELETE RESTRICT,
  technician_email      text NOT NULL,
  technician_name       text NOT NULL,
  route_code            text NOT NULL,
  patrol_name           text NOT NULL,
  initial_note          text NULL,
  reference_route_name  text NULL,
  started_at            timestamptz NOT NULL,
  ended_at              timestamptz NOT NULL,
  active_duration_sec   integer NOT NULL CHECK (active_duration_sec >= 0),
  total_distance_m      double precision NOT NULL CHECK (total_distance_m >= 0),
  gps_point_count       integer NOT NULL CHECK (gps_point_count >= 0),
  photo_count           integer NOT NULL CHECK (photo_count >= 0),
  summary_note          text NULL,
  submitted_at          timestamptz NOT NULL,
  server_report_code    text NULL,
  created_at            timestamptz NOT NULL DEFAULT now()
);

-- ==============================================================================
-- Storage Bucket private 'patrol-photos' (10 MB limit, image/jpeg only)
-- ==============================================================================
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'patrol-photos',
  'patrol-photos',
  false,
  10485760,
  ARRAY['image/jpeg']
)
ON CONFLICT (id) DO UPDATE SET
  public = EXCLUDED.public,
  file_size_limit = EXCLUDED.file_size_limit,
  allowed_mime_types = EXCLUDED.allowed_mime_types;

-- ==============================================================================
-- Row Level Security (RLS) Policies — 14 policies, ZERO DELETE for authenticated
-- ==============================================================================
ALTER TABLE public.patrol_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.gps_points      ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.patrol_photos   ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.patrol_reports  ENABLE ROW LEVEL SECURITY;

-- 1. Policies cho public.patrol_sessions (3 policies, no DELETE)
CREATE POLICY "tech_select_own_sessions" ON public.patrol_sessions
  FOR SELECT TO authenticated
  USING (auth.uid() = technician_id);

CREATE POLICY "tech_insert_own_sessions" ON public.patrol_sessions
  FOR INSERT TO authenticated
  WITH CHECK (auth.uid() = technician_id);

CREATE POLICY "tech_update_own_sessions" ON public.patrol_sessions
  FOR UPDATE TO authenticated
  USING (auth.uid() = technician_id AND status <> 'completed')
  WITH CHECK (auth.uid() = technician_id);

-- 2. Policies cho public.gps_points (2 policies, no DELETE)
CREATE POLICY "tech_select_own_gps" ON public.gps_points
  FOR SELECT TO authenticated
  USING (auth.uid() = technician_id);

CREATE POLICY "tech_insert_own_gps" ON public.gps_points
  FOR INSERT TO authenticated
  WITH CHECK (
    auth.uid() = technician_id
    AND EXISTS (
      SELECT 1 FROM public.patrol_sessions s
      WHERE s.id = patrol_id AND s.technician_id = auth.uid()
    )
  );

-- 3. Policies cho public.patrol_photos (3 policies, no DELETE)
CREATE POLICY "tech_select_own_photos" ON public.patrol_photos
  FOR SELECT TO authenticated
  USING (auth.uid() = technician_id);

CREATE POLICY "tech_insert_own_photos" ON public.patrol_photos
  FOR INSERT TO authenticated
  WITH CHECK (
    auth.uid() = technician_id
    AND EXISTS (
      SELECT 1 FROM public.patrol_sessions s
      WHERE s.id = patrol_id AND s.technician_id = auth.uid()
    )
  );

CREATE POLICY "tech_update_own_photos" ON public.patrol_photos
  FOR UPDATE TO authenticated
  USING (auth.uid() = technician_id)
  WITH CHECK (auth.uid() = technician_id);

-- 4. Policies cho public.patrol_reports (3 policies, no DELETE)
CREATE POLICY "tech_select_own_reports" ON public.patrol_reports
  FOR SELECT TO authenticated
  USING (auth.uid() = technician_id);

CREATE POLICY "tech_insert_own_reports" ON public.patrol_reports
  FOR INSERT TO authenticated
  WITH CHECK (
    auth.uid() = technician_id
    AND EXISTS (
      SELECT 1 FROM public.patrol_sessions s
      WHERE s.id = patrol_id AND s.technician_id = auth.uid()
    )
  );

CREATE POLICY "tech_update_own_reports" ON public.patrol_reports
  FOR UPDATE TO authenticated
  USING (auth.uid() = technician_id)
  WITH CHECK (auth.uid() = technician_id);

-- 5. Policies cho Storage Bucket 'patrol-photos' (3 policies, no DELETE)
CREATE POLICY "tech_upload_own_patrol_photos" ON storage.objects
  FOR INSERT TO authenticated
  WITH CHECK (
    bucket_id = 'patrol-photos'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

CREATE POLICY "tech_read_own_patrol_photos" ON storage.objects
  FOR SELECT TO authenticated
  USING (
    bucket_id = 'patrol-photos'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

CREATE POLICY "tech_update_own_patrol_photos" ON storage.objects
  FOR UPDATE TO authenticated
  USING (
    bucket_id = 'patrol-photos'
    AND (storage.foldername(name))[1] = auth.uid()::text
  )
  WITH CHECK (
    bucket_id = 'patrol-photos'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

-- ==============================================================================
-- Database Webhook Trigger (pg_net + pgcrypto + Vault-first secret lookup)
-- ==============================================================================
CREATE EXTENSION IF NOT EXISTS pg_net;
CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE OR REPLACE FUNCTION public.notify_internal_server_patrol_completed()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions, vault
AS $$
DECLARE
  v_endpoint text;
  v_secret   text;
  v_payload  jsonb;
  v_body     text;
  v_sig      text;
  v_headers  jsonb;
BEGIN
  BEGIN
    -- Ưu tiên đọc từ Supabase Vault; fallback sang current_setting chỉ cho Self-Hosted
    SELECT decrypted_secret INTO v_endpoint
    FROM vault.decrypted_secrets
    WHERE name = 'internal_webhook_url'
    LIMIT 1;

    SELECT decrypted_secret INTO v_secret
    FROM vault.decrypted_secrets
    WHERE name = 'webhook_hmac_secret'
    LIMIT 1;

    v_endpoint := COALESCE(
      NULLIF(btrim(v_endpoint), ''),
      NULLIF(btrim(current_setting('app.settings.internal_webhook_url', true)), '')
    );
    v_secret := COALESCE(
      NULLIF(btrim(v_secret), ''),
      NULLIF(btrim(current_setting('app.settings.webhook_hmac_secret', true)), '')
    );

    IF v_endpoint IS NULL OR v_secret IS NULL THEN
      RAISE WARNING '[FiberPatrol] Thiếu secret internal_webhook_url hoặc webhook_hmac_secret trong Vault; bỏ qua pg_net cho patrol_id=% (Cron Sweep 15 phút sẽ thu hồi).', NEW.id;
      RETURN NEW;
    END IF;

    v_payload := jsonb_build_object(
      'event_type', 'patrol.completed',
      'webhook_id', 'wh_' || replace(gen_random_uuid()::text, '-', ''),
      'sent_at',    to_char(now() AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.MS"Z"'),
      'schema',     TG_TABLE_SCHEMA,
      'table',      TG_TABLE_NAME,
      'type',       TG_OP,
      'record',     to_jsonb(NEW),
      'old_record', jsonb_build_object('id', OLD.id, 'status', OLD.status)
    );

    v_body := v_payload::text;
    v_sig  := 'sha256=' || encode(hmac(convert_to(v_body, 'UTF8'), convert_to(v_secret, 'UTF8'), 'sha256'), 'hex');

    v_headers := jsonb_build_object(
      'Content-Type',        'application/json',
      'X-Webhook-Signature', v_sig,
      'X-Webhook-Timestamp', to_char(now() AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.MS"Z"'),
      'X-Idempotency-Key',   NEW.id::text
    );

    PERFORM net.http_post(
      url     := v_endpoint,
      headers := v_headers,
      body    := v_payload,
      timeout_milliseconds := 10000
    );
  EXCEPTION
    WHEN OTHERS THEN
      -- Không bao giờ làm rollback commit status = 'completed' của App; Cron Sweep 15 phút sẽ thu hồi
      RAISE WARNING '[FiberPatrol] Lỗi gửi webhook pg_net cho patrol_id=%: % (Cron Sweep 15 phút sẽ thu hồi).', NEW.id, SQLERRM;
  END;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_patrol_completed_webhook ON public.patrol_sessions;
CREATE TRIGGER trg_patrol_completed_webhook
  AFTER UPDATE ON public.patrol_sessions
  FOR EACH ROW
  WHEN (OLD.status IS DISTINCT FROM 'completed' AND NEW.status = 'completed')
  EXECUTE FUNCTION public.notify_internal_server_patrol_completed();
