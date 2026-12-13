# Tài liệu 03: Hợp đồng Dữ liệu JSON, Luồng Webhook/Xóa Dữ liệu Tạm Supabase → Server Nội bộ & REST API `DirectServerSyncAdapter`

**Dự án:** FiberPatrol (Tuần tra cáp quang) — Ứng dụng di động đa nền tảng Flutter (Android & iOS)  
**Phiên bản đặc tả:** 1.0 (Giai đoạn Thiết kế Kiến trúc — R1, R2, R3)  
**Ngôn ngữ giao diện & thông báo người dùng:** 100% Tiếng Việt  
**Nguồn chân lý cục bộ (SSOT):** SQLite (`drift`) — đối chiếu 1-to-1 với Tài liệu 02 (`02_luoc_do_sqlite.md`)  
**Lớp trừu tượng đồng bộ:** `ISyncRepository` (`SupabaseStagingSyncAdapter` mặc định ↔ `DirectServerSyncAdapter` dự phòng)

---

## Mục lục

1. [Tổng quan Mô hình Dữ liệu & Cấu hình Mẫu/Giả lập (R1, R2)](#1-tổng-quan-mô-hình-dữ-liệu--cấu-hình-mẫugiả-lập-r1-r2)
2. [Ma trận Đối chiếu Trường Dữ liệu 1-to-1 (SQLite ↔ Supabase PostgreSQL ↔ Webhook JSON ↔ `DirectServerSyncAdapter` REST)](#2-ma-trận-đối-chiếu-trường-dữ-liệu-1-to-1)
3. [Đặc tả Adapter 1 (Mặc định): `SupabaseStagingSyncAdapter` (Bộ đệm Cloud trung gian)](#3-đặc-tả-adapter-1-mặc-định-supabasestagingsyncadapter-bộ-đệm-cloud-trung-gian)
4. [Luồng Database Webhook, Server Nội bộ Kéo Dữ liệu & API Xóa Sạch Dữ liệu Tạm trên Supabase](#4-luồng-database-webhook-server-nội-bộ-kéo-dữ-liệu--api-xóa-sạch-dữ-liệu-tạm-trên-supabase)
5. [Đặc tả Adapter 2 (Dự phòng): `DirectServerSyncAdapter` REST API (Base URL + Token)](#5-đặc-tả-adapter-2-dự-phòng-directserversyncadapter-rest-api-base-url--token)

---

## 1. Tổng quan Mô hình Dữ liệu & Cấu hình Mẫu/Giả lập (R1, R2)

### 1.1 Bối cảnh hạ tầng giả lập (R1)

Theo phạm vi thiết kế tại Yêu cầu R1 và R2:
- **Chưa có hạ tầng Supabase hoặc Server nội bộ trực tiếp** được cấp phát tại thời điểm lập tài liệu.
- Toàn bộ cấu hình kết nối, PostgreSQL DDL, RLS Policies, Storage Bucket, Database Webhook, Edge Function và REST API của Server nội bộ trong tài liệu này sử dụng **bộ thông số mẫu/giả lập** theo chuẩn triển khai thực tế.
- Mọi hợp đồng JSON và tên trường được thiết kế đồng nhất 1-to-1 với lược đồ SQLite (`drift`) để `ISyncRepository` có thể chuyển đổi qua lại giữa `SupabaseStagingSyncAdapter` (Cloud trung gian) và `DirectServerSyncAdapter` (bắn thẳng Server nội bộ) mà **không phải sửa bất kỳ logic nghiệp vụ nào** ở các tầng UseCase/UI (`features/auth`, `features/patrol`, `features/camera`, `features/report`).

### 1.2 Bộ cấu hình mẫu (`.env.example` & `--dart-define`)

#### A. Cấu hình phía Hạ tầng / Server Nội bộ / Edge Function (`.env.example`)

> ⚠️ **Nguyên tắc bảo mật bắt buộc:** `SUPABASE_SERVICE_ROLE_KEY` và `SUPABASE_WEBHOOK_SECRET` chỉ được lưu ở Server nội bộ và Supabase Edge Function secrets. **Tuyệt đối không** đưa các khóa này vào mã nguồn hoặc biến build của ứng dụng Flutter.

```dotenv
# ==============================================================================
# FiberPatrol — Cấu hình Mẫu Hạ tầng Supabase Staging & Server Nội bộ
# (Chỉ dùng cho Server nội bộ / Supabase Edge Function / CI, KHÔNG đưa vào App)
# ==============================================================================

# 1. Supabase Staging Project (Cloud trung gian)
SUPABASE_URL=https://staging-fiberpatrol-demo.supabase.co
SUPABASE_ANON_KEY=eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZS1kZW1vIiwicm9sZSI6ImFub24ifQ.SAMPLE_ANON_KEY
SUPABASE_SERVICE_ROLE_KEY=eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZS1kZW1vIiwicm9sZSI6InNlcnZpY2Vfcm9sZSJ9.SAMPLE_SERVICE_ROLE_KEY
SUPABASE_STORAGE_BUCKET=patrol-photos

# 2. Bảo mật Database Webhook (Supabase -> Server nội bộ)
SUPABASE_WEBHOOK_SECRET=whsec_sample_7f9a2b4c8d1e6f3a0b5c9d2e4f8a1b3c
INTERNAL_WEBHOOK_ENDPOINT=https://patrol-api.internal.vn/api/v1/webhooks/supabase/patrol-completed
CLEANUP_EDGE_FUNCTION_URL=https://staging-fiberpatrol-demo.supabase.co/functions/v1/cleanup-patrol
CLEANUP_WEBHOOK_SHARED_SECRET=cln_sample_9c8b7a6d5e4f3a2b1c0d9e8f7a6b5c4d

# 3. Server Quản lý Web Nội bộ (Kho lưu trữ chính thức & Direct REST API)
INTERNAL_SERVER_BASE_URL=https://patrol-api.internal.vn/api/v1
INTERNAL_DB_DSN=postgresql://fiberpatrol_svc:SAMPLE_PASSWORD@10.10.20.15:5432/fiberpatrol_prod
INTERNAL_MEDIA_ROOT=/mnt/nas/fiberpatrol/photos
CRON_SWEEP_INTERVAL_MINUTES=15
CRON_STALE_COMPLETED_MINUTES=5
```

#### B. Cấu hình Build Mẫu cho Ứng dụng Flutter (`--dart-define`)

Trên ứng dụng di động, các giá trị khởi tạo mặc định được truyền qua `--dart-define` (hoặc `--dart-define-from-file=env/staging.json`) và có thể chuyển đổi chế độ adapter runtime trong màn hình **Cài đặt** (lưu trong `app_settings` + `flutter_secure_storage`):

```bash
flutter run \
  --dart-define=APP_ENV=staging \
  --dart-define=DEFAULT_SYNC_ADAPTER=supabase_staging \
  --dart-define=SUPABASE_URL=https://staging-fiberpatrol-demo.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.SAMPLE_ANON_KEY \
  --dart-define=DIRECT_SERVER_BASE_URL=https://patrol-api.internal.vn/api/v1 \
  --dart-define=MAP_TILE_URL_TEMPLATE=https://tile.openstreetmap.org/{z}/{x}/{y}.png
```

Trong đó:
- `DEFAULT_SYNC_ADAPTER`: nhận `'supabase_staging'` (mặc định) hoặc `'direct_server'`.
- `DIRECT_SERVER_BASE_URL`: giá trị khởi tạo cho `app_settings.direct_server_base_url` (kỹ thuật viên/quản trị có thể sửa tại màn hình Cài đặt).
- `Bearer Token` của `DirectServerSyncAdapter` và JWT/Refresh Token của Supabase Auth được lưu an toàn trong `flutter_secure_storage`, **không** lưu dưới dạng plain-text trong SQLite.

### 1.3 Quy tắc Định dạng Chuẩn & Toàn vẹn Dữ liệu

| Hạng mục | Quy chuẩn bắt buộc | Quy tắc kiểm tra / Ghi chú |
|---|---|---|
| **Mốc thời gian (Timestamp)** | **UTC ISO-8601 mở rộng:** `YYYY-MM-DDTHH:MM:SS.sssZ` (ví dụ: `2026-11-29T07:15:30.123Z`) | Lưu đồng nhất dạng `TEXT` UTC trong SQLite, `timestamptz` trong PostgreSQL và chuỗi UTC `Z` trong mọi JSON payload. Khi hiển thị trên UI tiếng Việt hoặc in lên watermark ảnh mới chuyển sang múi giờ thiết bị/VN (`UTC+7`, `dd/MM/yyyy HH:mm:ss`). |
| **Định danh & Idempotency** | **UUID v4** (`xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx`, chữ thường) | Toàn bộ `id` của `patrol_sessions`, `gps_points` (`client_point_id`), `patrol_photos` (`client_photo_id`), `patrol_reports` được sinh tại Client ngay khi tạo dữ liệu ngoại tuyến. Đảm bảo `INSERT ... ON CONFLICT (id) DO NOTHING` / idempotent retry không tạo bản ghi trùng lặp khi mạng chập chờn. |
| **Checksum ảnh JPEG** | **SHA-256** (64 ký tự hex chữ thường, ví dụ `e3b0c442...`) | Tính trên file JPEG **cuối cùng** sau khi đã hoàn tất cả 2 bước: (1) in watermark góc ảnh **chỉ gồm Vĩ độ, Kinh độ và Ngày/Giờ**, (2) ghi thẻ EXIF (`GPSLatitude`, `GPSLongitude`, `DateTimeOriginal`). Server nội bộ bắt buộc kiểm tra khớp `file_sha256` và `file_size_bytes` trước khi commit. |
| **Hệ tọa độ & Đơn vị đo** | **WGS84 (`EPSG:4326`)**, đơn vị SI | `latitude` ∈ `[-90.0, 90.0]`, `longitude` ∈ `[-180.0, 180.0]`; `altitude` (`m`), `accuracy` (`m`), `speed` (`m/s`), `total_distance_m` (`m`), `gps_distance_filter_m` (`m`), `active_duration_sec` (`giây`), `gps_interval_sec` (`giây`). |
| **Mã hóa ký tự** | **UTF-8** | Hỗ trợ đầy đủ tiếng Việt có dấu cho `technician_name`, `patrol_name`, `initial_note`, `note`, `summary_note`, `watermark_text`. |

---

## 2. Ma trận Đối chiếu Trường Dữ liệu 1-to-1

Mọi tên cột và tên khóa JSON dưới đây được chuẩn hóa **khớp chính xác 1-to-1** giữa SQLite (`drift`), Supabase PostgreSQL (`public.*`), JSON Webhook và REST API của `DirectServerSyncAdapter`.

### 2.1 Bảng 1: `technician_sessions` (Định danh kỹ thuật viên — R3.A)

> Lưu ý: `technician_sessions` là bảng lưu trạng thái phiên đăng nhập cục bộ trên thiết bị để mở app không cần mạng. Ba trường định danh cốt lõi (`technician_id`, `technician_email`, `technician_name`) được tự động đóng dấu 1-to-1 vào mọi bản ghi `patrol_sessions`, `patrol_reports` và metadata gửi lên Server.

| Trường SQLite (`technician_sessions`) | Kiểu SQLite | Supabase Auth / PostgreSQL (`patrol_sessions`, `patrol_reports`) | Webhook JSON (`record.*`) | `DirectServerSyncAdapter` REST (`POST /auth/login` & payloads) | Ghi chú ánh xạ |
|---|---|---|---|---|---|
| `technician_id` | `TEXT PK` | `technician_id` (`uuid`, FK `auth.users.id`) | `record.technician_id` (`string` UUID) | `technician.technician_id` / `technician_id` (`string`) | User ID duy nhất; làm tiền tố thư mục Storage `<technician_id>/...` |
| `technician_email` | `TEXT NOT NULL` | `technician_email` (`text`) | `record.technician_email` (`string`) | `technician.technician_email` / `technician_email` (`string`) | Email đăng nhập kỹ thuật viên |
| `technician_name` | `TEXT NOT NULL` | `technician_name` (`text`) | `record.technician_name` (`string`) | `technician.technician_name` / `technician_name` (`string`) | Họ tên hiển thị tiếng Việt |
| `auth_provider` | `TEXT NOT NULL` | *(không đồng bộ)* | *(không đồng bộ)* | Xác định chế độ (`'supabase'` hoặc `'direct'`) | Cục bộ: `'supabase' \| 'direct'` |
| `token_expires_at` | `TEXT NULL` | Quản lý bởi Supabase Auth JWT | *(không đồng bộ)* | `expires_at` (trả về từ `/auth/login`, `/auth/refresh`) | ISO-8601 UTC |
| `last_online_auth_at` | `TEXT NOT NULL` | *(chỉ cục bộ)* | *(không đồng bộ)* | *(chỉ cục bộ)* | Mốc đăng nhập/refresh online gần nhất |
| `is_active` | `INTEGER NOT NULL` | *(chỉ cục bộ)* | *(không đồng bộ)* | *(chỉ cục bộ)* | `0 \| 1` — cho phép mở phiên ngoại tuyến |
| `created_at` | `TEXT NOT NULL` | *(chỉ cục bộ)* | *(không đồng bộ)* | *(chỉ cục bộ)* | ISO-8601 UTC |
| `updated_at` | `TEXT NOT NULL` | *(chỉ cục bộ)* | *(không đồng bộ)* | *(chỉ cục bộ)* | ISO-8601 UTC |

*(Access Token và Refresh Token nằm trong `flutter_secure_storage`, gắn theo khóa `technician_id`.)*

---

### 2.2 Bảng 2: `patrol_sessions` (Phiên tuần tra — R3.C, R3.E)

| Trường SQLite (`patrol_sessions`) | Kiểu SQLite | Supabase PostgreSQL (`public.patrol_sessions`) | Webhook JSON (`record.*`) | `DirectServerSyncAdapter` (`PUT /patrols/{patrol_id}` & `/submit`) | Ghi chú ánh xạ |
|---|---|---|---|---|---|
| `id` | `TEXT PK` | `id` (`uuid PK`) | `record.id` (`string` UUID) | Path `{patrol_id}` & body `id` | UUID v4 sinh ở Client (`patrol_id`) |
| `technician_id` | `TEXT NOT NULL` | `technician_id` (`uuid NOT NULL`) | `record.technician_id` | `technician_id` | R3.A tự động gắn từ `technician_sessions` |
| `technician_email` | `TEXT NOT NULL` | `technician_email` (`text NOT NULL`) | `record.technician_email` | `technician_email` | R3.A |
| `technician_name` | `TEXT NOT NULL` | `technician_name` (`text NOT NULL`) | `record.technician_name` | `technician_name` | R3.A |
| `route_code` | `TEXT NOT NULL` | `route_code` (`text NOT NULL`) | `record.route_code` | `route_code` | Mã tuyến cáp / mã đợt tuần tra |
| `patrol_name` | `TEXT NOT NULL` | `patrol_name` (`text NOT NULL`) | `record.patrol_name` | `patrol_name` | Tên đợt tuần tra |
| `initial_note` | `TEXT NULL` | `initial_note` (`text NULL`) | `record.initial_note` | `initial_note` | Ghi chú ban đầu khi xuất phát |
| `reference_route_id` | `TEXT NULL FK` | *(chỉ cục bộ)* | *(không đồng bộ)* | *(chỉ cục bộ)* | FK tới `reference_routes.id` trên máy |
| `reference_route_name` | `TEXT NULL` | `reference_route_name` (`text NULL`) | `record.reference_route_name` | `reference_route_name` | Snapshot tên tuyến tham chiếu |
| `status` | `TEXT NOT NULL` | `status` (`text NOT NULL`) | `record.status` (`'completed'`) | `status` (`'in_progress' \| 'paused' \| 'completed'`) | Xem bảng ánh xạ trạng thái mục 2.6 |
| `gps_interval_sec` | `INTEGER NOT NULL` | `gps_interval_sec` (`integer NOT NULL`) | `record.gps_interval_sec` | `gps_interval_sec` | Mặc định `10` giây |
| `gps_distance_filter_m` | `REAL NOT NULL` | `gps_distance_filter_m` (`double precision NOT NULL`) | `record.gps_distance_filter_m` | `gps_distance_filter_m` | Mặc định `15.0` mét |
| `started_at` | `TEXT NOT NULL` | `started_at` (`timestamptz NOT NULL`) | `record.started_at` | `started_at` | ISO-8601 UTC |
| `paused_at` | `TEXT NULL` | `paused_at` (`timestamptz NULL`) | `record.paused_at` | `paused_at` | Thời điểm tạm dừng gần nhất |
| `ended_at` | `TEXT NULL` | `ended_at` (`timestamptz NULL`) | `record.ended_at` | `ended_at` | Thời điểm bấm `"Kết thúc tuần tra"` |
| `active_duration_sec` | `INTEGER NOT NULL` | `active_duration_sec` (`integer NOT NULL`) | `record.active_duration_sec` | `active_duration_sec` | Tổng thời gian thực hiện (trừ lúc tạm dừng) |
| `total_distance_m` | `REAL NOT NULL` | `total_distance_m` (`double precision NOT NULL`) | `record.total_distance_m` | `total_distance_m` | Tổng quãng đường di chuyển (mét) |
| `current_segment_index` | `INTEGER NOT NULL` | `current_segment_index` (`integer NOT NULL`) | `record.current_segment_index` | `current_segment_index` | Chỉ số đoạn lộ trình (tăng khi Tiếp tục) |
| `summary_note` | `TEXT NULL` | `summary_note` (`text NULL`) | `record.summary_note` | `summary_note` | `"Ghi chú báo cáo tổng hợp"` (R3.E) |
| `submitted_at` | `TEXT NULL` | `submitted_at` (`timestamptz NULL`) | `record.submitted_at` | `submitted_at` | Thời điểm bấm `"Gửi báo cáo tuần tra"` |
| *(tính từ `gps_points`)* | *(COUNT)* | `gps_point_count` (`integer NOT NULL`) | `record.gps_point_count` | `gps_point_count` | Dùng đối soát toàn vẹn trước khi ingest |
| *(tính từ `patrol_photos`)* | *(COUNT)* | `photo_count` (`integer NOT NULL`) | `record.photo_count` | `photo_count` | Dùng đối soát toàn vẹn trước khi ingest |
| `sync_status` | `TEXT NOT NULL` | *(chỉ cục bộ)* | *(không đồng bộ)* | *(chỉ cục bộ)* | `'pending' \| 'syncing' \| 'synced' \| 'failed'` |
| `last_sync_error` | `TEXT NULL` | *(chỉ cục bộ)* | *(không đồng bộ)* | *(chỉ cục bộ)* | Thông báo lỗi đồng bộ gần nhất |
| `created_at` | `TEXT NOT NULL` | `created_at` (`timestamptz NOT NULL`) | `record.created_at` | `created_at` (tùy chọn) | ISO-8601 UTC |
| `updated_at` | `TEXT NOT NULL` | `updated_at` (`timestamptz NOT NULL`) | `record.updated_at` | `updated_at` (tùy chọn) | ISO-8601 UTC |

---

### 2.3 Bảng 3: `gps_points` (Hàng đợi tọa độ GPS chạy ngầm — R3.C)

> Khóa `timestamp` được giữ **giống hệt 1-to-1** ở cả SQLite (`gps_points.timestamp`), Supabase PostgreSQL (`public.gps_points.timestamp`) và REST API (`DirectServerSyncAdapter`). Trong PostgreSQL DDL, tên cột `timestamp` cần đặt trong ngoặc kép hoặc dùng kiểu `timestamptz` hợp lệ (khuyến nghị viết rõ `"timestamp"` trong DDL để không trùng từ khóa chuẩn SQL).

| Trường SQLite (`gps_points`) | Kiểu SQLite | Supabase PostgreSQL (`public.gps_points`) | Webhook / PostgREST Pull (`GET /rest/v1/gps_points`) | `DirectServerSyncAdapter` (`POST /patrols/{patrol_id}/gps-batch`) | Ghi chú ánh xạ |
|---|---|---|---|---|---|
| `id` | `TEXT PK` | `id` (`uuid PK`) | `id` (`string` UUID) | `points[].id` (`string` UUID) | `client_point_id` — khóa idempotency |
| `patrol_id` | `TEXT NOT NULL FK` | `patrol_id` (`uuid NOT NULL FK CASCADE`) | `patrol_id` | Path `{patrol_id}` & `patrol_id` | Tham chiếu `patrol_sessions.id` |
| *(từ `patrol_sessions`)* | *(N/A)* | `technician_id` (`uuid NOT NULL`) | `technician_id` | *(Suy ra từ token hoặc session)* | Phục vụ RLS `auth.uid() = technician_id` trên Supabase |
| `sequence_no` | `INTEGER NOT NULL` | `sequence_no` (`integer NOT NULL`) | `sequence_no` | `points[].sequence_no` | Thứ tự tăng dần `1, 2, 3...` trong phiên |
| `segment_index` | `INTEGER NOT NULL` | `segment_index` (`integer NOT NULL`) | `segment_index` | `points[].segment_index` | Nhóm đoạn lộ trình giữa các lần Tạm dừng/Tiếp tục |
| `latitude` | `REAL NOT NULL` | `latitude` (`double precision NOT NULL`) | `latitude` | `points[].latitude` | Vĩ độ WGS84 |
| `longitude` | `REAL NOT NULL` | `longitude` (`double precision NOT NULL`) | `longitude` | `points[].longitude` | Kinh độ WGS84 |
| `altitude` | `REAL NOT NULL` | `altitude` (`double precision NOT NULL`) | `altitude` | `points[].altitude` | Độ cao (m), mặc định `0.0` |
| `accuracy` | `REAL NOT NULL` | `accuracy` (`double precision NOT NULL`) | `accuracy` | `points[].accuracy` | Độ chính xác GPS (m), mặc định `0.0` |
| `speed` | `REAL NOT NULL` | `speed` (`double precision NOT NULL`) | `speed` | `points[].speed` | Vận tốc tức thời (m/s), mặc định `0.0` |
| `timestamp` | `TEXT NOT NULL` | `"timestamp"` (`timestamptz NOT NULL`) | `timestamp` (`ISO-8601 UTC`) | `points[].timestamp` (`ISO-8601 UTC`) | Thời điểm GPS ghi nhận tại thiết bị |
| `sync_status` | `TEXT NOT NULL` | *(chỉ cục bộ)* | *(không đồng bộ)* | *(chỉ cục bộ)* | `'pending' \| 'syncing' \| 'synced' \| 'failed'` |
| `synced_at` | `TEXT NULL` | *(chỉ cục bộ)* | *(không đồng bộ)* | *(chỉ cục bộ)* | Thời điểm đồng bộ thành công |
| `created_at` | `TEXT NOT NULL` | `created_at` (`timestamptz NOT NULL`) | `created_at` | `points[].created_at` (tùy chọn) | Thời điểm ghi vào SQLite |

---

### 2.4 Bảng 4: `patrol_photos` (Ảnh hiện trường gắn Watermark & EXIF — R3.D)

| Trường SQLite (`patrol_photos`) | Kiểu SQLite | Supabase PostgreSQL (`public.patrol_photos`) | PostgREST Pull (`GET /rest/v1/patrol_photos`) | `DirectServerSyncAdapter` (`POST .../photos` `metadata` & `/submit`) | Ghi chú ánh xạ |
|---|---|---|---|---|---|
| `id` | `TEXT PK` | `id` (`uuid PK`) | `id` (`string` UUID) | `metadata.id` & `photos[].id` | `client_photo_id` — khóa idempotency |
| `patrol_id` | `TEXT NOT NULL FK` | `patrol_id` (`uuid NOT NULL FK CASCADE`) | `patrol_id` | `metadata.patrol_id` | Tham chiếu `patrol_sessions.id` |
| *(từ `patrol_sessions`)* | *(N/A)* | `technician_id` (`uuid NOT NULL`) | `technician_id` | `metadata.technician_id` | Phục vụ RLS & phân thư mục Storage |
| `local_file_path` | `TEXT NOT NULL` | *(chỉ cục bộ — KHÔNG đồng bộ)* | *(không đồng bộ)* | *(chỉ cục bộ)* | Đường dẫn file gốc trên máy; **KHÔNG bao giờ tự xóa** |
| `local_file_deleted` | `INTEGER NOT NULL` | *(chỉ cục bộ — KHÔNG đồng bộ)* | *(không đồng bộ)* | *(chỉ cục bộ)* | `0` (còn trên máy) \| `1` (chỉ khi user tự xóa) |
| `file_name` | `TEXT NOT NULL` | `file_name` (`text NOT NULL`) | `file_name` | `metadata.file_name` | Tên file chuẩn `<id>.jpg` |
| `file_size_bytes` | `INTEGER NOT NULL` | `file_size_bytes` (`bigint NOT NULL`) | `file_size_bytes` | `metadata.file_size_bytes` | Kích thước file JPEG (bytes) |
| `file_sha256` | `TEXT NOT NULL` | `file_sha256` (`text NOT NULL`) | `file_sha256` | `metadata.file_sha256` | Checksum SHA-256 kiểm tra toàn vẹn |
| `remote_storage_path` | `TEXT NULL` | `remote_storage_path` (`text NOT NULL`) | `remote_storage_path` | Response `remote_storage_path` & `/submit` `photos[].remote_storage_path` | Supabase: `<technician_id>/<patrol_id>/<id>.jpg` (NULL trước khi tải lên) |
| `latitude` | `REAL NOT NULL` | `latitude` (`double precision NOT NULL`) | `latitude` | `metadata.latitude` & `photos[].latitude` | Vĩ độ tại thời điểm chụp |
| `longitude` | `REAL NOT NULL` | `longitude` (`double precision NOT NULL`) | `longitude` | `metadata.longitude` & `photos[].longitude` | Kinh độ tại thời điểm chụp |
| `altitude` | `REAL NULL` | `altitude` (`double precision NULL`) | `altitude` | `metadata.altitude` | Độ cao tại thời điểm chụp (m) |
| `captured_at` | `TEXT NOT NULL` | `captured_at` (`timestamptz NOT NULL`) | `captured_at` | `metadata.captured_at` & `photos[].captured_at` | Thời điểm chụp (UTC ISO-8601) |
| `watermark_text` | `TEXT NOT NULL` | `watermark_text` (`text NOT NULL`) | `watermark_text` | `metadata.watermark_text` | **Chỉ gồm Vĩ độ, Kinh độ và Ngày/Giờ** (R3.D) |
| `exif_written` | `INTEGER NOT NULL` | `exif_written` (`boolean NOT NULL`) | `exif_written` (`boolean`) | `metadata.exif_written` (`boolean`) | SQLite `0 \| 1` ↔ JSON/PG `false \| true` |
| `note` | `TEXT NULL` | `note` (`text NULL`) | `note` | `metadata.note` & `photos[].note` | Ghi chú ngắn ảnh (không in lên ảnh) |
| `sync_status` | `TEXT NOT NULL` | *(chỉ cục bộ)* | *(không đồng bộ)* | *(chỉ cục bộ)* | `'pending' \| 'syncing' \| 'synced' \| 'failed'` |
| `last_sync_error` | `TEXT NULL` | *(chỉ cục bộ)* | *(không đồng bộ)* | *(chỉ cục bộ)* | Lỗi tải lên gần nhất |
| `synced_at` | `TEXT NULL` | *(chỉ cục bộ)* | *(không đồng bộ)* | *(chỉ cục bộ)* | Thời điểm hoàn tất tải ảnh |
| `created_at` | `TEXT NOT NULL` | `created_at` (`timestamptz NOT NULL`) | `created_at` | `metadata.created_at` (tùy chọn) | ISO-8601 UTC |

---

### 2.5 Bảng 5: `patrol_reports` (Báo cáo tổng hợp kết thúc tuần tra — R3.E)

| Trường SQLite (`patrol_reports`) | Kiểu SQLite | Supabase PostgreSQL (`public.patrol_reports`) | PostgREST Pull (`GET /rest/v1/patrol_reports`) | `DirectServerSyncAdapter` (`POST /patrols/{patrol_id}/submit`) | Ghi chú ánh xạ |
|---|---|---|---|---|---|
| `id` | `TEXT PK` | `id` (`uuid PK`) | `id` (`string` UUID) | `id` (`string` UUID; Response: `report_id`) | UUID v4 sinh ở Client khi lập báo cáo |
| `patrol_id` | `TEXT NOT NULL UNIQUE FK` | `patrol_id` (`uuid NOT NULL UNIQUE FK CASCADE`) | `patrol_id` | Path `{patrol_id}` & `patrol_id` | 1-to-1 với `patrol_sessions.id` |
| `technician_id` | `TEXT NOT NULL` | `technician_id` (`uuid NOT NULL`) | `technician_id` | `technician_id` | R3.A, R3.E |
| `technician_email` | `TEXT NOT NULL` | `technician_email` (`text NOT NULL`) | `technician_email` | `technician_email` | R3.A, R3.E |
| `technician_name` | `TEXT NOT NULL` | `technician_name` (`text NOT NULL`) | `technician_name` | `technician_name` | R3.A, R3.E |
| `route_code` | `TEXT NOT NULL` | `route_code` (`text NOT NULL`) | `route_code` | `route_code` | Mã tuyến cáp |
| `patrol_name` | `TEXT NOT NULL` | `patrol_name` (`text NOT NULL`) | `patrol_name` | `patrol_name` | Tên đợt tuần tra |
| `initial_note` | `TEXT NULL` | `initial_note` (`text NULL`) | `initial_note` | `initial_note` | Ghi chú ban đầu |
| `reference_route_name` | `TEXT NULL` | `reference_route_name` (`text NULL`) | `reference_route_name` | `reference_route_name` | Tên tuyến tham chiếu |
| `started_at` | `TEXT NOT NULL` | `started_at` (`timestamptz NOT NULL`) | `started_at` | `started_at` | ISO-8601 UTC |
| `ended_at` | `TEXT NOT NULL` | `ended_at` (`timestamptz NOT NULL`) | `ended_at` | `ended_at` | ISO-8601 UTC |
| `active_duration_sec` | `INTEGER NOT NULL` | `active_duration_sec` (`integer NOT NULL`) | `active_duration_sec` | `active_duration_sec` | Thời gian thực hiện (giây) |
| `total_distance_m` | `REAL NOT NULL` | `total_distance_m` (`double precision NOT NULL`) | `total_distance_m` | `total_distance_m` | Tổng quãng đường (mét) |
| `gps_point_count` | `INTEGER NOT NULL` | `gps_point_count` (`integer NOT NULL`) | `gps_point_count` | `gps_point_count` | Tổng số điểm GPS đã ghi trong phiên |
| `photo_count` | `INTEGER NOT NULL` | `photo_count` (`integer NOT NULL`) | `photo_count` | `photo_count` | Tổng số ảnh đính kèm báo cáo |
| `summary_note` | `TEXT NULL` | `summary_note` (`text NULL`) | `summary_note` | `summary_note` | `"Ghi chú báo cáo tổng hợp"` |
| `submitted_at` | `TEXT NOT NULL` | `submitted_at` (`timestamptz NOT NULL`) | `submitted_at` | `submitted_at` | Thời điểm xác nhận gửi báo cáo |
| `server_report_code` | `TEXT NULL` | `server_report_code` (`text NULL`) | `server_report_code` | Response: `server_report_code` | Mã báo cáo do Server nội bộ cấp (vd `BC-20261129-0042`) |
| `sync_status` | `TEXT NOT NULL` | *(chỉ cục bộ)* | *(không đồng bộ)* | *(chỉ cục bộ)* | `'pending' \| 'syncing' \| 'synced' \| 'failed'` |
| `last_sync_error` | `TEXT NULL` | *(chỉ cục bộ)* | *(không đồng bộ)* | *(chỉ cục bộ)* | Lỗi gần nhất |
| `synced_at` | `TEXT NULL` | *(chỉ cục bộ)* | *(không đồng bộ)* | *(chỉ cục bộ)* | Thời điểm gửi thành công |
| `created_at` | `TEXT NOT NULL` | `created_at` (`timestamptz NOT NULL`) | `created_at` | `created_at` (tùy chọn) | ISO-8601 UTC |

---

### 2.6 Ánh xạ Trạng thái Phiên Tuần tra (`patrol_sessions.status`)

| Trạng thái SQLite (`patrol_sessions.status`) | Ý nghĩa nghiệp vụ trên thiết bị | Trạng thái Remote (Supabase PostgreSQL & Direct REST) | Hành vi đồng bộ & Kích hoạt Webhook |
|---|---|---|---|
| `'active'` | Đang tuần tra, GPS chạy ngầm đang ghi nhận tọa độ | `'in_progress'` | Đồng bộ header phiên (`in_progress`) và đẩy lô `gps_points` định kỳ khi có mạng. |
| `'paused'` | Kỹ thuật viên bấm `"Tạm dừng"`, ngừng ghi GPS tạm thời | `'paused'` | Cập nhật `status = 'paused'`, `paused_at`, `active_duration_sec` lên Remote. Khi bấm `"Tiếp tục"`, chuyển lại `'active'` ↔ `'in_progress'` và tăng `current_segment_index`. |
| `'ended_local'` | Kỹ thuật viên bấm `"Kết thúc tuần tra"`, đã dừng GPS và đang xem màn hình Tổng hợp để nhập `"Ghi chú báo cáo tổng hợp"` | Giữ nguyên `'in_progress'` hoặc `'paused'` (chưa chuyển `'completed'`) | **Chưa gửi báo cáo cuối cùng**, chưa kích hoạt Webhook trên Supabase. Bảo đảm không bao giờ bắn Webhook trước khi người dùng xác nhận `"Gửi báo cáo tuần tra"`. |
| `'completed'` | Kỹ thuật viên đã bấm `"Gửi báo cáo tuần tra"` (hoặc đã tạo `patrol_reports` chờ đồng bộ khi mất mạng) | `'completed'` *(ở Bước 1 sync vẫn kẹp tạm là `'in_progress'`; chỉ Bước 4 cập nhật `'completed'` khi toàn bộ GPS + Ảnh + `patrol_reports` đã lên đủ)* | Khi cập nhật `status = 'completed'` trên Supabase, PostgreSQL Trigger kích hoạt **Database Webhook** để Server nội bộ kéo dữ liệu về. |

---

## 3. Đặc tả Adapter 1 (Mặc định): `SupabaseStagingSyncAdapter` (Bộ đệm Cloud trung gian)

### 3.1 PostgreSQL Staging DDL Mẫu

Kịch bản SQL dưới đây tạo 4 bảng đệm trong schema `public` của Supabase PostgreSQL, khớp 1-to-1 với SQLite và sử dụng `ON DELETE CASCADE` để Server nội bộ chỉ cần xóa 1 dòng `public.patrol_sessions` là toàn bộ dữ liệu liên quan tự động được dọn sạch.

```sql
-- ==============================================================================
-- FiberPatrol — Supabase Staging PostgreSQL DDL (Schema: public)
-- Khớp 1-to-1 với SQLite SSOT (Tài liệu 02) & PROJECT.md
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
```

### 3.2 Storage Bucket `patrol-photos`

- **Tên bucket:** `patrol-photos`
- **Chế độ truy cập:** **Private Bucket (`public = false`)** — Không cấp Public URL; chỉ truy cập qua JWT của kỹ thuật viên sở hữu hoặc `service_role` của Server nội bộ.
- **MIME Type cho phép:** `image/jpeg` (từ chối mọi định dạng khác).
- **Giới hạn dung lượng mỗi ảnh:** `10 MB` (`10485760` bytes).
- **Quy ước đường dẫn đối tượng (`remote_storage_path`):**
  ```text
  <technician_id>/<patrol_id>/<photo_id>.jpg
  ```
  Ví dụ: `a1b2c3d4-1111-4222-8333-444455556666/550e8400-e29b-41d4-a716-446655440000/9b1deb4d-3b7d-4bad-9bdd-2b0d7b3dcb6d.jpg`

```sql
-- Tạo bucket private patrol-photos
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
```

### 3.3 Row Level Security (RLS) Policies

Quy tắc phân quyền chặt chẽ:
- Role `authenticated` (kỹ thuật viên trên Flutter App): chỉ được đọc/ghi dữ liệu thuộc đúng `auth.uid() = technician_id`, **không có quyền `DELETE`** trên các bảng PostgreSQL staging hoặc Storage object (tránh xóa nhầm dữ liệu đệm trước khi Server nội bộ kéo về).
- Role `service_role` (Server nội bộ & Edge Function cleanup): mặc định **bypass RLS** trên Supabase PostgreSQL và Storage để thực hiện kéo dữ liệu, tải ảnh và xóa sạch dữ liệu tạm sau khi xác nhận lưu thành công.

```sql
-- Bật RLS trên cả 4 bảng staging
ALTER TABLE public.patrol_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.gps_points      ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.patrol_photos   ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.patrol_reports  ENABLE ROW LEVEL SECURITY;

-- 1. Policies cho public.patrol_sessions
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
-- Bất biến 'completed': kỹ thuật viên không thể cập nhật hạ cấp phiên đã 'completed' về 'in_progress'/'paused' (tương đương 409 Conflict trên Direct Server). Chỉ service_role mới có quyền xóa khi cleanup.

-- 2. Policies cho public.gps_points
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

-- 3. Policies cho public.patrol_photos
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

-- 4. Policies cho public.patrol_reports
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

-- 5. Policies cho Storage Bucket 'patrol-photos' (storage.objects)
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
```

### 3.4 Trình tự Ghi Dữ liệu từ Flutter App lên Supabase Staging

`SupabaseStagingSyncAdapter` thực hiện ghi dữ liệu theo đúng **4 bước thứ tự phụ thuộc khóa ngoại**, bảo đảm trạng thái `'completed'` chỉ được ghi ở bước cuối cùng sau khi mọi tọa độ GPS, ảnh JPEG và báo cáo tổng hợp đã nằm an toàn trên Cloud đệm:

1. **Bước 1 — Upsert `public.patrol_sessions` (khởi tạo hoặc cập nhật `in_progress` / `paused`):**
   - `POST /rest/v1/patrol_sessions?on_conflict=id` với header `Prefer: resolution=merge-duplicates,return=minimal`.
   - **Quy tắc kẹp trạng thái (`SyncPayloadMapper`):** Khi tạo payload ở Bước 1, `SyncPayloadMapper` **luôn kẹp (clamp)** trạng thái cục bộ `'active' | 'ended_local' | 'completed'` → `'in_progress'` (riêng `'paused'` → `'paused'`). **CHỈ Bước 4 (`submitCompletedReport`)** mới được phép chuyển `status` trên Remote sang `'completed'` sau khi toàn bộ GPS và Ảnh đã lên đủ — nhờ vậy phiên được gửi báo cáo khi mất mạng không kích hoạt Webhook sớm và không bị chặn bởi `RLS status <> 'completed'` khi đẩy tiếp Bước 2–3.
2. **Bước 2 — Idempotent Batch Upsert `public.gps_points`:**
   - Khi mạng khả dụng (`connectivity_plus`) hoặc trước khi gửi báo cáo cuối, gom lô `100–200` điểm có `sync_status IN ('pending', 'failed')` sắp xếp theo `sequence_no ASC`.
   - Gửi `POST /rest/v1/gps_points?on_conflict=id` với header `Prefer: resolution=ignore-duplicates,return=minimal`.
   - Sau khi HTTP `201 Created` / `200 OK`, cập nhật SQLite `gps_points.sync_status = 'synced'`, `synced_at = <utc_now>`.
3. **Bước 3 — Upload JPEG lên Storage + Upsert `public.patrol_photos`:**
   - Áp dụng theo chế độ ảnh (`app_settings.photo_sync_mode`): `'auto'` (tải tự động khi có mạng) hoặc `'manual'` (bình thường chờ kỹ thuật viên bấm `"Đồng bộ ảnh ngay"`).
   - **Quy tắc tự xả ảnh khi đã chốt báo cáo ngoại tuyến (Chống deadlock `manual` mode):** Nếu phiên `patrol_id` đã có bản ghi `patrol_reports` hoặc tác vụ `patrol_complete` trong `sync_outbox` (do kỹ thuật viên đã xác nhận `"Gửi báo cáo tuần tra"` khi mất mạng dù đang bật `photo_sync_mode == 'manual'`), ngay khi có mạng trở lại `SyncCoordinator` **tự động xả (auto-flush)** toàn bộ ảnh `pending`/`failed` của riêng `patrol_id` đó trước khi sang Bước 4 để luồng giao báo cáo không bao giờ bị treo.
   - **3a.** Upload binary JPEG từ `local_file_path` lên `POST /storage/v1/object/patrol-photos/<technician_id>/<patrol_id>/<photo_id>.jpg` với header `x-upsert: true` và `Content-Type: image/jpeg`.
   - **3b.** Sau khi Storage trả về `200 OK`, ghi metadata vào `POST /rest/v1/patrol_photos?on_conflict=id` với header `Prefer: resolution=merge-duplicates,return=minimal` (kèm `remote_storage_path`, `watermark_text`, `exif_written`, `note`, `file_sha256`, `captured_at`, `latitude`, `longitude`).
   - **3c.** Cập nhật SQLite `patrol_photos.sync_status = 'synced'`, `remote_storage_path`, `synced_at`. **Tuyệt đối giữ nguyên file ảnh gốc trên điện thoại (`local_file_deleted = 0`).**
4. **Bước 4 — Insert `public.patrol_reports` & Chốt `patrol_sessions.status = 'completed'` (`submitCompletedReport`):**
   - **Điều kiện tiên quyết (Pre-flight Guard):** Xác nhận 0 dòng `gps_points` và 0 dòng `patrol_photos` của `patrol_id` còn ở trạng thái `'pending'` / `'failed'` (nếu còn ảnh ở chế độ `manual` cho phiên đã có `patrol_reports`/`patrol_complete`, `SyncCoordinator` tự động chạy Bước 3 xả ảnh của `patrol_id` đó trước). Đếm chính xác `gps_point_count` và `photo_count` đã đồng bộ.
   - **4a.** Upsert vào `POST /rest/v1/patrol_reports?on_conflict=patrol_id` với header `Prefer: resolution=merge-duplicates,return=minimal` (bảo đảm retry idempotent, không bị lỗi `409 Conflict` khi gửi lại) cùng đầy đủ dữ liệu báo cáo tổng hợp (`summary_note`, `gps_point_count`, `photo_count`, `submitted_at`, ...).
   - **4b.** Gọi `PATCH /rest/v1/patrol_sessions?id=eq.<patrol_id>` cập nhật:
     ```json
     {
       "status": "completed",
       "ended_at": "2026-11-29T09:15:30.000Z",
       "active_duration_sec": 7800,
       "total_distance_m": 6420.5,
       "summary_note": "Tuyến ổn định, cột số 14 hơi nghiêng nhẹ, đã chụp ảnh đối chiếu.",
       "submitted_at": "2026-11-29T09:16:10.123Z",
       "gps_point_count": 742,
       "photo_count": 5
     }
     ```
   - Chính thao tác `UPDATE status = 'completed'` này kích hoạt **Database Webhook** sang Server nội bộ.

---

## 4. Luồng Database Webhook, Server Nội bộ Kéo Dữ liệu & API Xóa Sạch Dữ liệu Tạm trên Supabase

### 4.1 Sơ đồ Tuần tự Toàn trình (12 Bước)

```mermaid
sequenceDiagram
    autonumber
    participant App as Flutter App<br/>(SupabaseStagingSyncAdapter)
    participant PG as Supabase PostgreSQL<br/>(Staging DB)
    participant ST as Supabase Storage<br/>(Bucket: patrol-photos)
    participant WH as Supabase DB Webhook<br/>(pg_net Trigger)
    participant SRV as Server Quản lý Web Nội bộ<br/>(Ingest Worker + DB/NAS)

    App->>PG: 1. Upsert patrol_sessions (status='in_progress' / 'paused')
    App->>PG: 2. Batch Upsert gps_points (on_conflict=id, ignore duplicates)
    App->>ST: 3. Upload JPEG -> patrol-photos/<tech_id>/<patrol_id>/<photo_id>.jpg
    App->>PG: 4. Upsert patrol_photos (remote_storage_path, file_sha256, watermark_text, exif_written, note)
    App->>PG: 5. Insert patrol_reports + PATCH patrol_sessions (status='completed', gps_point_count, photo_count)
    Note over App: App đánh dấu cục bộ "Đã gửi báo cáo" & "Đã đồng bộ".<br/>KHÔNG XÓA ảnh gốc trên điện thoại (R3.D).
    PG->>WH: 6. Trigger AFTER UPDATE (OLD.status IS DISTINCT FROM 'completed' AND NEW.status = 'completed')
    WH->>SRV: 7. HTTP POST Webhook JSON + X-Webhook-Signature (HMAC-SHA256) + X-Idempotency-Key
    SRV->>SRV: 8. Xác thực HMAC-SHA256 & kiểm tra idempotency (patrol_id đã ingest chưa), trả 202 Accepted
    SRV->>PG: 9. Kéo patrol_sessions, patrol_reports, phân trang gps_points (Range), patrol_photos & đối soát count
    SRV->>ST: 10. Tải từng JPEG (GET /storage/v1/object/patrol-photos/...) & kiểm tra SHA-256 == file_sha256
    SRV->>SRV: 11. Commit Transaction vào DB Nội bộ + lưu ảnh vĩnh viễn lên NAS/S3 Nội bộ
    Note over SRV,ST: Dọn dẹp bộ đệm Cloud: BẮT BUỘC xóa Storage trước, xóa PostgreSQL sau!
    SRV->>ST: 12a. DELETE /storage/v1/object/patrol-photos (xóa toàn bộ ảnh của patrol_id)
    SRV->>PG: 12b. DELETE /rest/v1/patrol_sessions?id=eq.<patrol_id> (ON DELETE CASCADE xóa gps_points, patrol_photos, patrol_reports)
```

### 4.2 Đặc tả Database Webhook Trigger & JSON Payload

#### A. Cấu hình trên Managed Supabase (Ưu tiên Database Webhooks UI / Supabase Vault) & `pg_net` Trigger An toàn Lỗi

Webhook chỉ được kích hoạt **duy nhất một lần** khi `patrol_sessions.status` chuyển từ trạng thái khác sang `'completed'`. Khi triển khai trên **Managed Supabase Cloud**, cần tuân thủ thứ tự ưu tiên sau để tránh lỗi `current_setting('app.settings.*')` trả về `NULL` (do không cấp quyền `ALTER DATABASE ... SET` ở cấp database):

1. **Ưu tiên 1 — Supabase Dashboard Database Webhooks (Không cần SQL tùy biến):** Vào **Supabase Dashboard → Database → Webhooks**, tạo webhook lắng nghe `UPDATE` trên `public.patrol_sessions` trỏ tới `INTERNAL_WEBHOOK_ENDPOINT` (hoặc lọc phía nhận / Edge Function trung gian khi `record.status == 'completed'`), đồng thời đính kèm header bí mật.
2. **Ưu tiên 2 — SQL Trigger `pg_net` lấy bí mật từ Supabase Vault (`vault.decrypted_secrets`):** Nếu dùng trigger SQL để tự ký `HMAC-SHA256` bằng `pgcrypto`, **bắt buộc lưu `internal_webhook_url` và `webhook_hmac_secret` trong Supabase Vault** (`vault.decrypted_secrets`, chỉ dùng `current_setting('app.settings.*', true)` như fallback trên môi trường Self-Hosted).
3. **Cô lập ngoại lệ (Non-blocking Exception Handler):** Toàn bộ khối ký HMAC và gọi `net.http_post` **phải nằm trong khối `BEGIN ... EXCEPTION WHEN OTHERS THEN RAISE WARNING ...; END;`** để lỗi cấu hình hoặc lỗi gửi `pg_net` **tuyệt đối không rollback** giao dịch `PATCH status = 'completed'` của kỹ thuật viên; tác vụ **Cron Sweep 15 phút** (Mục 4.4) sẽ tự động thu hồi mọi phiên `completed` chưa được ingest.

```sql
-- Bật extension pg_net & pgcrypto (trên Supabase Staging)
CREATE EXTENSION IF NOT EXISTS pg_net;
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- Tiền điều kiện khuyến nghị trên Managed Supabase Cloud:
-- Tạo 2 secret trong Supabase Vault (Dashboard -> Integrations -> Vault hoặc SQL):
--   SELECT vault.create_secret('https://patrol-api.internal.vn/api/v1/webhooks/supabase/patrol-completed', 'internal_webhook_url');
--   SELECT vault.create_secret('whsec_sample_7f9a2b4c8d1e6f3a0b5c9d2e4f8a1b3c', 'webhook_hmac_secret');

-- Hàm gửi Database Webhook kèm chữ ký HMAC-SHA256 (an toàn ngoại lệ, không làm rollback commit)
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

    v_endpoint := COALESCE(NULLIF(btrim(v_endpoint), ''), NULLIF(btrim(current_setting('app.settings.internal_webhook_url', true)), ''));
    v_secret   := COALESCE(NULLIF(btrim(v_secret), ''),   NULLIF(btrim(current_setting('app.settings.webhook_hmac_secret', true)), ''));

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
```

#### B. HTTP Headers Bảo mật gửi tới Server Nội bộ

| Header | Giá trị / Định dạng | Mục đích |
|---|---|---|
| `Content-Type` | `application/json; charset=utf-8` | Định dạng thân JSON |
| `X-Webhook-Signature` | `sha256=<hex_hmac_sha256(raw_body, SUPABASE_WEBHOOK_SECRET)>` | Xác thực nguồn gốc từ Supabase Staging, chống giả mạo request |
| `X-Webhook-Timestamp` | `YYYY-MM-DDTHH:MM:SS.sssZ` | Chống Replay Attack (Server từ chối nếu lệch quá 5 phút trừ khi từ luồng retry có kiểm soát) |
| `X-Idempotency-Key` | `<patrol_id>` (UUID v4) | Chống xử lý trùng lặp nếu webhook gửi lại |

#### C. JSON Payload Đầy đủ của Database Webhook

```json
{
  "event_type": "patrol.completed",
  "webhook_id": "wh_01jdxy8a9k2m3n4p5q6r7s8t9u",
  "sent_at": "2026-11-29T09:16:10.450Z",
  "schema": "public",
  "table": "patrol_sessions",
  "type": "UPDATE",
  "record": {
    "id": "550e8400-e29b-41d4-a716-446655440000",
    "technician_id": "a1b2c3d4-1111-4222-8333-444455556666",
    "technician_email": "kythuat01@company.vn",
    "technician_name": "Nguyễn Văn An",
    "route_code": "TUYEN-HN-HP-01",
    "patrol_name": "Tuần tra định kỳ tuyến HN-HP đoạn Km12-Km18",
    "initial_note": "Kiểm tra hành lang tuyến và măng xông số 04",
    "reference_route_name": "tuyen_hn_hp_km12_18.kml",
    "status": "completed",
    "gps_interval_sec": 10,
    "gps_distance_filter_m": 15.0,
    "started_at": "2026-11-29T07:00:00.000Z",
    "paused_at": "2026-11-29T08:10:00.000Z",
    "ended_at": "2026-11-29T09:15:30.000Z",
    "active_duration_sec": 7800,
    "total_distance_m": 6420.5,
    "current_segment_index": 1,
    "summary_note": "Tuyến ổn định, cột số 14 hơi nghiêng nhẹ, đã chụp ảnh đối chiếu.",
    "submitted_at": "2026-11-29T09:16:10.123Z",
    "gps_point_count": 742,
    "photo_count": 5,
    "created_at": "2026-11-29T07:00:01.200Z",
    "updated_at": "2026-11-29T09:16:10.410Z"
  },
  "old_record": {
    "id": "550e8400-e29b-41d4-a716-446655440000",
    "status": "in_progress"
  }
}
```

### 4.3 Trình tự Server Nội bộ Kéo Dữ liệu + Hình ảnh & Kiểm tra Toàn vẹn

Khi endpoint `POST /api/v1/webhooks/supabase/patrol-completed` trên Server nội bộ nhận được Webhook:

1. **Bước 1 — Xác thực HMAC & Idempotency:**
   - Tính `expected = "sha256=" + HMAC_SHA256(rawRequestBody, SUPABASE_WEBHOOK_SECRET)` và so sánh bằng hàm **constant-time (`crypto.timingSafeEqual`)** với header `X-Webhook-Signature`. Sai chữ ký → trả `401 Unauthorized`.
   - Kiểm tra `record.status == "completed"`.
   - Kiểm tra trong DB nội bộ xem `patrol_id = record.id` đã tồn tại với trạng thái `ingested` chưa:
     - Nếu **đã ingest thành công trước đó**: trả ngay `200 OK {"status": "already_ingested"}` và đưa tác vụ kiểm tra dọn dẹp (cleanup) lại Supabase nếu bản ghi vẫn còn sót.
     - Nếu **chưa ingest**: đưa `patrol_id` vào hàng đợi worker nội bộ và trả `202 Accepted {"status": "queued", "patrol_id": "..."}` (tránh giữ kết nối khiến `pg_net` timeout).

2. **Bước 2 — Kéo dữ liệu chi tiết qua PostgREST (dùng `SUPABASE_SERVICE_ROLE_KEY`):**
   Mọi truy vấn gửi kèm 2 header:
   - `Authorization: Bearer <SUPABASE_SERVICE_ROLE_KEY>`
   - `apikey: <SUPABASE_SERVICE_ROLE_KEY>`

   Các endpoint truy vấn tuần tự:
   - **Phiên tuần tra:**
     `GET /rest/v1/patrol_sessions?id=eq.<patrol_id>&select=*`
   - **Báo cáo tổng hợp:**
     `GET /rest/v1/patrol_reports?patrol_id=eq.<patrol_id>&select=*`
   - **Chuỗi tọa độ GPS (có phân trang `Range`):**
     `GET /rest/v1/gps_points?patrol_id=eq.<patrol_id>&order=sequence_no.asc`
     Với header:
     - `Range-Unit: items`
     - `Range: 0-999` (trang 1), sau đó `1000-1999`, `2000-2999`...
     - `Prefer: count=exact`
     Đọc header phản hồi `Content-Range: 0-741/742` (hoặc `*/0` nếu 0 điểm) để đảm bảo kéo đủ toàn bộ số trang không bỏ sót điểm nào khi phiên tuần tra kéo dài nhiều giờ (>1.000 điểm).
   - **Danh sách ảnh hiện trường:**
     `GET /rest/v1/patrol_photos?patrol_id=eq.<patrol_id>&order=captured_at.asc`

3. **Bước 3 — Kiểm tra đối soát số lượng (Completeness Check):**
   - Kiểm tra bắt buộc trước khi tải ảnh và commit:
     - `fetched_gps.length == patrol_sessions.gps_point_count` (và `== patrol_reports.gps_point_count`)
     - `fetched_photos.length == patrol_sessions.photo_count` (và `== patrol_reports.photo_count`)
   - Nếu số lượng chưa khớp (trường hợp hiếm do replica lag hoặc client gặp sự cố ngay trước lúc chốt), worker nội bộ thực hiện **exponential backoff retry** (`2s → 4s → 8s → 16s → 32s`, tối đa 5 lần). Sau 5 lần vẫn lệch → ghi nhận cảnh báo cho quản trị viên (Dead-Letter Queue), **TUYỆT ĐỐI KHÔNG** chạy bước xóa tạm trên Supabase.

4. **Bước 4 — Tải từng file JPEG từ Storage API & Đối chiếu Checksum SHA-256:**
   - Với mỗi bản ghi trong `fetched_photos`:
     ```http
     GET /storage/v1/object/patrol-photos/<remote_storage_path> HTTP/1.1
     Host: staging-fiberpatrol-demo.supabase.co
     Authorization: Bearer <SUPABASE_SERVICE_ROLE_KEY>
     apikey: <SUPABASE_SERVICE_ROLE_KEY>
     ```
   - Xác thực phản hồi `200 OK` và `Content-Type: image/jpeg`.
   - Kiểm tra hai điều kiện toàn vẹn:
     1. `downloadedBytes.length == photo.file_size_bytes`
     2. `SHA256(downloadedBytes) == photo.file_sha256`
   - Nếu có bất kỳ sai lệch nào → đánh dấu tải thất bại, retry tải file đó (tối đa 3 lần); nếu vẫn lỗi → hủy phiên ingest hiện tại để thử lại sau, **KHÔNG** xóa dữ liệu trên Supabase.

5. **Bước 5 — Ghi giao dịch nguyên tử (Atomic Commit) vào Hệ thống Nội bộ:**
   - Lưu toàn bộ file ảnh JPEG vào kho lưu trữ vĩnh viễn nội bộ (NAS/S3 nội bộ).
   - Mở transaction SQL trong DB quản lý web nội bộ: chèn `patrol_sessions`, `gps_points`, `patrol_photos`, `patrol_reports`, cấp mã `server_report_code` (ví dụ `BC-20261129-0042`), đánh dấu trạng thái nội bộ `ingested = true`.
   - Chỉ sau khi **Transaction DB nội bộ COMMIT thành công** mới được phép chuyển sang Bước 4.4 (Xóa sạch dữ liệu tạm trên Supabase).

### 4.4 Cơ chế & API Xóa Sạch Dữ liệu Tạm trên Supabase (Cloud Staging Cleanup)

> ⚠️ **Thứ tự bắt buộc:** **XÓA STORAGE OBJECT TRƯỚC — XÓA POSTGRESQL SAU.**  
> **Lý do kỹ thuật:** Nếu xóa dòng `public.patrol_sessions` trước, PostgreSQL `ON DELETE CASCADE` sẽ xóa luôn danh sách `remote_storage_path` trong `public.patrol_photos`. Nếu lệnh xóa file Storage ngay sau đó gặp lỗi mạng, các file ảnh JPEG trên Storage sẽ trở thành **dữ liệu mồ côi (orphan objects)** không còn metadata để truy vết và xóa. Ngược lại, khi xóa Storage trước, nếu DB xóa lỗi thì vẫn còn đủ dữ liệu để retry an toàn.

#### Phương án A: Gọi trực tiếp cặp REST API của Supabase (từ Server nội bộ với `service_role`)

**Bước 1 — Xóa toàn bộ file ảnh JPEG của `patrol_id` trên Storage Bucket `patrol-photos`:**

```http
DELETE /storage/v1/object/patrol-photos HTTP/1.1
Host: staging-fiberpatrol-demo.supabase.co
Authorization: Bearer <SUPABASE_SERVICE_ROLE_KEY>
apikey: <SUPABASE_SERVICE_ROLE_KEY>
Content-Type: application/json
```

Request JSON Body (liệt kê đầy đủ `remote_storage_path` đã tải về thành công; nếu `photo_count == 0` thì bỏ qua bước này):

```json
{
  "prefixes": [
    "a1b2c3d4-1111-4222-8333-444455556666/550e8400-e29b-41d4-a716-446655440000/9b1deb4d-3b7d-4bad-9bdd-2b0d7b3dcb6d.jpg",
    "a1b2c3d4-1111-4222-8333-444455556666/550e8400-e29b-41d4-a716-446655440000/1b9d6bcd-bbfd-4b2d-9b5d-ab8dfbbd4bed.jpg"
  ]
}
```

Response `200 OK`:

```json
[
  {
    "name": "a1b2c3d4-1111-4222-8333-444455556666/550e8400-e29b-41d4-a716-446655440000/9b1deb4d-3b7d-4bad-9bdd-2b0d7b3dcb6d.jpg",
    "id": "8e44c2d0-9c4f-41f8-8c2f-10a1a5e1d801"
  },
  {
    "name": "a1b2c3d4-1111-4222-8333-444455556666/550e8400-e29b-41d4-a716-446655440000/1b9d6bcd-bbfd-4b2d-9b5d-ab8dfbbd4bed.jpg",
    "id": "9f55d3e1-0d5a-42a9-9d3a-21b2b6f2e902"
  }
]
```

**Bước 2 — Xóa bản ghi `patrol_sessions` (tự động `ON DELETE CASCADE` sang `gps_points`, `patrol_photos`, `patrol_reports`):**

```http
DELETE /rest/v1/patrol_sessions?id=eq.550e8400-e29b-41d4-a716-446655440000 HTTP/1.1
Host: staging-fiberpatrol-demo.supabase.co
Authorization: Bearer <SUPABASE_SERVICE_ROLE_KEY>
apikey: <SUPABASE_SERVICE_ROLE_KEY>
Prefer: return=representation
```

Response `200 OK`: trả về mảng JSON chứa bản ghi `patrol_sessions` vừa xóa (xác nhận toàn bộ `gps_points`, `patrol_photos`, `patrol_reports` của phiên này đã bị cascade xóa sạch).

---

#### Phương án B (Tùy chọn khuyến nghị): Supabase Edge Function `POST /functions/v1/cleanup-patrol`

Để đơn giản hóa phía Server nội bộ thành **1 lời gọi API xác nhận duy nhất** (đóng gói đúng thứ tự xóa Storage trước → xóa PostgreSQL cascade sau và trả về thống kê đối soát), có thể triển khai Edge Function `cleanup-patrol`:

- **Endpoint:** `POST https://staging-fiberpatrol-demo.supabase.co/functions/v1/cleanup-patrol`
- **Headers:**
  - `Authorization: Bearer <SUPABASE_SERVICE_ROLE_KEY>`
  - `X-Cleanup-Secret: <CLEANUP_WEBHOOK_SHARED_SECRET>`
  - `Content-Type: application/json`

**Request JSON mẫu:**

```json
{
  "patrol_id": "550e8400-e29b-41d4-a716-446655440000",
  "technician_id": "a1b2c3d4-1111-4222-8333-444455556666",
  "internal_ingest_id": "ing_20261129_0042",
  "server_report_code": "BC-20261129-0042",
  "verified_gps_count": 742,
  "verified_photo_count": 5,
  "verified_at": "2026-11-29T09:16:28.500Z"
}
```

**Logic thực thi bên trong Edge Function `cleanup-patrol`:**
1. Kiểm tra `Authorization` là `service_role` và khớp `X-Cleanup-Secret`.
2. Truy vấn `patrol_sessions`, đếm `gps_points`, `patrol_photos`, `patrol_reports` hiện có trên Staging; đối chiếu `status == 'completed'`, `gps_count == verified_gps_count` và `photo_count == verified_photo_count` (nếu không khớp trả `409 Conflict` để tránh xóa nhầm dữ liệu mới phát sinh).
3. Liệt kê mọi file trong prefix `<technician_id>/<patrol_id>/` (kết hợp danh sách `remote_storage_path` từ `patrol_photos`) và gọi `supabaseAdmin.storage.from('patrol-photos').remove(paths)`. Nếu xóa Storage lỗi → dừng ngay, trả `502 Bad Gateway`, **không** xóa DB.
4. Gọi `supabaseAdmin.from('patrol_sessions').delete().eq('id', patrol_id)` → PostgreSQL tự động cascade xóa `gps_points`, `patrol_photos`, `patrol_reports`.

**Response JSON mẫu (`200 OK`):**

```json
{
  "success": true,
  "patrol_id": "550e8400-e29b-41d4-a716-446655440000",
  "server_report_code": "BC-20261129-0042",
  "deleted_storage_objects": 5,
  "deleted_gps_count": 742,
  "deleted_photo_count": 5,
  "deleted_report_count": 1,
  "cleaned_at": "2026-11-29T09:16:29.110Z"
}
```

**Response Lỗi mẫu (`409 Conflict` khi số lượng đối soát chưa khớp):**

```json
{
  "success": false,
  "error_code": "COUNT_MISMATCH",
  "message": "Số lượng bản ghi trên Supabase Staging không khớp với số lượng Server nội bộ xác nhận; hủy thao tác xóa.",
  "staging_counts": { "gps": 745, "photos": 5 },
  "verified_counts": { "gps": 742, "photos": 5 }
}
```

#### Cơ chế Fallback Cron Sweep (Chống rớt mạng Webhook)

Nếu Webhook từ Supabase sang Server nội bộ bị rớt do bảo trì mạng, lỗi TLS tạm thời hoặc timeout `pg_net`:
- Server nội bộ chạy một tác vụ định kỳ (**Cron Sweep mỗi 15 phút**):
  1. Truy vấn `GET /rest/v1/patrol_sessions?status=eq.completed&submitted_at=lt.<UTC_NOW_MINUS_5_MINUTES>&select=id,technician_id,submitted_at,gps_point_count,photo_count`.
  2. Với mỗi `patrol_id` trả về:
     - Nếu chưa có trong DB nội bộ → kích hoạt lại luồng kéo dữ liệu + ảnh + xác thực SHA-256 + commit (Bước 4.3) rồi gọi Cleanup (Bước 4.4).
     - Nếu đã `ingested` thành công trong DB nội bộ (tức là lần trước bị rớt ngay bước Cleanup) → gọi thẳng Cleanup (Bước 4.4) để dọn sạch phần đệm còn sót trên Supabase.

#### Chính sách Bảo toàn Ảnh gốc trên Thiết bị Kỹ thuật viên (R3.D)

> 🔒 **Cam kết bất biến theo Yêu cầu R3.D:**
> - Toàn bộ quy trình xóa dữ liệu ở Mục 4.4 **CHỈ xóa dữ liệu đệm tạm thời trên Supabase Cloud** (Storage bucket `patrol-photos` và các bảng `public.patrol_*`) sau khi Server quản lý web nội bộ đã nhận và lưu trữ an toàn.
> - Ứng dụng Flutter trên điện thoại kỹ thuật viên **TUYỆT ĐỐI KHÔNG tự động xóa file ảnh gốc** tại thư mục ứng dụng (`<ApplicationDocumentsDirectory>/patrol_photos/<patrol_id>/<photo_id>.jpg`).
> - Trên máy kỹ thuật viên, bản ghi `patrol_photos` giữ nguyên `local_file_deleted = 0` và hiển thị nhãn `"Đã đồng bộ"`. Ảnh trên điện thoại chỉ bị xóa khi kỹ thuật viên tự chọn ảnh và xác nhận thao tác xóa thủ công trong màn hình **Quản lý ảnh & Đồng bộ**.

---

## 5. Đặc tả Adapter 2 (Dự phòng): `DirectServerSyncAdapter` REST API (Base URL + Token)

Khi người dùng/quản trị viên chuyển `app_settings.sync_adapter_mode = 'direct_server'`, tầng `ISyncRepository` chuyển sang sử dụng `DirectServerSyncAdapter` (thư viện `dio`) kết nối trực tiếp tới REST API của Server nội bộ mà không đi qua Supabase Staging.

### 5.1 Cấu hình Kết nối, Headers & Timeout

- **Base URL:** Đọc từ `app_settings.direct_server_base_url` (ví dụ: `https://patrol-api.internal.vn/api/v1`), chuẩn hóa bỏ dấu `/` cuối. Bắt buộc sử dụng **HTTPS (TLS 1.2+)** trong môi trường vận hành thực tế.
- **Headers chuẩn trên mọi request (trừ `/auth/login` và `/health` không cần `Authorization`):**
  - `Authorization: Bearer <access_token>` (đọc từ `flutter_secure_storage`)
  - `X-Client-App: FiberPatrol/1.0`
  - `X-Idempotency-Key: <uuid_v4>` (gắn trên mọi request `PUT`/`POST` thay đổi trạng thái)
  - `Accept: application/json`
- **Timeout khuyến nghị trên `Dio`:**
  - `connectTimeout`: `15 giây`
  - `receiveTimeout`: `30 giây`
  - `sendTimeout`: `30 giây` (riêng `POST /patrols/{patrol_id}/photos` nâng lên `120 giây` để tải ảnh JPEG ở vùng sóng 3G/4G yếu)

### 5.2 Định dạng Envelope Lỗi Chuẩn (`ErrorResponse`)

Mọi mã lỗi `4xx` / `5xx` từ Server nội bộ trả về cùng một cấu trúc JSON để `SyncCoordinator` phân tích và hiển thị thông báo tiếng Việt thân thiện:

```json
{
  "error": {
    "code": "SHA256_MISMATCH",
    "message": "Mã kiểm tra SHA-256 của ảnh tải lên không khớp với dữ liệu nhị phân.",
    "details": {
      "photo_id": "9b1deb4d-3b7d-4bad-9bdd-2b0d7b3dcb6d",
      "expected_sha256": "e3b0c442...",
      "actual_sha256": "9a12bc34..."
    }
  },
  "request_id": "req_01jdxz550e8400",
  "timestamp": "2026-11-29T09:18:00.120Z"
}
```

### 5.3 Đặc tả Chi tiết Từng Endpoint REST API

#### 1. `GET /health` — Kiểm tra kết nối & độ sẵn sàng của Server nội bộ

Dùng cho nút `"Kiểm tra kết nối"` ở màn hình Cài đặt và hàm `ISyncRepository.pingServer()`.

- **Response `200 OK`:**
  ```json
  {
    "status": "ok",
    "service": "fiberpatrol-internal-api",
    "version": "1.0.0",
    "server_time": "2026-11-29T09:00:00.000Z"
  }
  ```
- **Lỗi có thể gặp:** `503 Service Unavailable` (Server đang bảo trì).

---

#### 2. `POST /auth/login` — Đăng nhập lấy Access/Refresh Token trực tiếp

- **Request Body (`application/json`):**
  ```json
  {
    "email": "kythuat01@company.vn",
    "password": "MatKhauBaoMat123!"
  }
  ```
- **Response `200 OK`:**
  ```json
  {
    "access_token": "eyJhbGciOiJSUzI1NiIs...",
    "refresh_token": "rt_01jdxz_sample_refresh_token",
    "token_type": "Bearer",
    "expires_at": "2026-11-29T17:00:00.000Z",
    "technician": {
      "technician_id": "a1b2c3d4-1111-4222-8333-444455556666",
      "technician_email": "kythuat01@company.vn",
      "technician_name": "Nguyễn Văn An"
    }
  }
  ```
- **Lỗi có thể gặp:** `400 Bad Request` (thiếu trường), `401 Unauthorized` (sai email/mật khẩu), `500`, `503`.

---

#### 3. `POST /auth/refresh` — Làm mới Access Token khi hết hạn

- **Request Body (`application/json`):**
  ```json
  {
    "refresh_token": "rt_01jdxz_sample_refresh_token"
  }
  ```
- **Response `200 OK`:**
  ```json
  {
    "access_token": "eyJhbGciOiJSUzI1NiIs_NEW...",
    "refresh_token": "rt_01jdxz_sample_refresh_token_NEW",
    "token_type": "Bearer",
    "expires_at": "2026-11-30T01:00:00.000Z"
  }
  ```
- **Lỗi có thể gặp:** `401 Unauthorized` (refresh token hết hạn hoặc bị thu hồi → giữ dữ liệu SQLite, hiển thị banner yêu cầu đăng nhập lại).

---

#### 4. `PUT /patrols/{patrol_id}` — Khởi tạo hoặc cập nhật trạng thái phiên tuần tra (Idempotent — Bước 1)

> **Quy tắc kẹp trạng thái ở Bước 1 (`SyncPayloadMapper`):** Khi gọi `PUT /patrols/{patrol_id}` ở Bước 1, `SyncPayloadMapper` luôn kẹp (clamp) trạng thái cục bộ `'active' | 'ended_local' | 'completed'` → `'in_progress'` (riêng `'paused'` → `'paused'`). **CHỈ Bước 4 (`submitCompletedReport` → `POST /patrols/{patrol_id}/submit`)** mới chuyển trạng thái phiên trên Server sang `'completed'` sau khi Bước 2 (`gps-batch`) và Bước 3 (`photos`) đã hoàn tất; nếu không kẹp ở Bước 1, các lệnh `POST /gps-batch` và `POST /photos` ngay sau đó sẽ bị từ chối với `409 Conflict` khi phiên đã được chốt ngoại tuyến.

- **Request Body (`application/json`):**
  ```json
  {
    "id": "550e8400-e29b-41d4-a716-446655440000",
    "technician_id": "a1b2c3d4-1111-4222-8333-444455556666",
    "technician_email": "kythuat01@company.vn",
    "technician_name": "Nguyễn Văn An",
    "route_code": "TUYEN-HN-HP-01",
    "patrol_name": "Tuần tra định kỳ tuyến HN-HP đoạn Km12-Km18",
    "initial_note": "Kiểm tra hành lang tuyến và măng xông số 04",
    "reference_route_name": "tuyen_hn_hp_km12_18.kml",
    "status": "in_progress",
    "gps_interval_sec": 10,
    "gps_distance_filter_m": 15.0,
    "started_at": "2026-11-29T07:00:00.000Z",
    "paused_at": null,
    "ended_at": null,
    "active_duration_sec": 0,
    "total_distance_m": 0.0,
    "current_segment_index": 0
  }
  ```
- **Response `200 OK` / `201 Created`:**
  ```json
  {
    "patrol_id": "550e8400-e29b-41d4-a716-446655440000",
    "status": "in_progress",
    "server_received_at": "2026-11-29T07:00:02.150Z"
  }
  ```
- **Lỗi có thể gặp:** `400`, `401`, `409 Conflict` (phiên này trên Server đã ở trạng thái `completed`, không cho ghi đè ngược về `in_progress`), `422 Unprocessable Entity` (sai định dạng thời gian hoặc tọa độ/tham số âm).

---

#### 5. `POST /patrols/{patrol_id}/gps-batch` — Đẩy hàng loạt tọa độ GPS ngoại tuyến (Idempotent)

- **Request Body (`application/json`):** Khuyến nghị `50–200` điểm/lần gửi.
  ```json
  {
    "patrol_id": "550e8400-e29b-41d4-a716-446655440000",
    "points": [
      {
        "id": "c7b8d9e0-1234-4567-89ab-012345678901",
        "sequence_no": 1,
        "segment_index": 0,
        "latitude": 21.028511,
        "longitude": 105.804817,
        "altitude": 14.2,
        "accuracy": 4.8,
        "speed": 5.2,
        "timestamp": "2026-11-29T07:00:10.000Z"
      },
      {
        "id": "d8c9e0f1-2345-4678-9abc-123456789012",
        "sequence_no": 2,
        "segment_index": 0,
        "latitude": 21.028655,
        "longitude": 105.804940,
        "altitude": 14.5,
        "accuracy": 4.2,
        "speed": 6.1,
        "timestamp": "2026-11-29T07:00:20.000Z"
      }
    ]
  }
  ```
- **Response `200 OK`:** Trả về rõ danh sách ID đã nhận mới (`accepted_ids`) và ID đã tồn tại trước đó (`duplicate_ids`) để App đánh dấu `sync_status = 'synced'` cho **cả 2 nhóm** trong SQLite.
  ```json
  {
    "patrol_id": "550e8400-e29b-41d4-a716-446655440000",
    "accepted_ids": [
      "c7b8d9e0-1234-4567-89ab-012345678901"
    ],
    "duplicate_ids": [
      "d8c9e0f1-2345-4678-9abc-123456789012"
    ],
    "server_received_at": "2026-11-29T07:05:12.040Z"
  }
  ```
- **Lỗi có thể gặp:** `400`, `401`, `409` (phiên đã `completed`), `413 Payload Too Large` (lô quá lớn → App tự chia nhỏ batch), `422` (tọa độ ngoài phạm vi WGS84).

---

#### 6. `POST /patrols/{patrol_id}/photos` — Tải lên ảnh hiện trường đã gắn Watermark & EXIF

- **Content-Type:** `multipart/form-data`
- **Form Parts:**
  1. `file`: Binary ảnh JPEG (`Content-Type: image/jpeg`, filename `<photo_id>.jpg`).
  2. `metadata`: Chuỗi JSON (`Content-Type: application/json`) chứa toàn bộ siêu dữ liệu khớp 1-to-1 với `patrol_photos`:
     ```json
     {
       "id": "9b1deb4d-3b7d-4bad-9bdd-2b0d7b3dcb6d",
       "patrol_id": "550e8400-e29b-41d4-a716-446655440000",
       "technician_id": "a1b2c3d4-1111-4222-8333-444455556666",
       "file_name": "9b1deb4d-3b7d-4bad-9bdd-2b0d7b3dcb6d.jpg",
       "file_size_bytes": 1482910,
       "file_sha256": "3a7bd3e2360a3d29eea436fcfb7e44c735d117c42d1c1835420b6b9942dd4f1b",
       "latitude": 21.029120,
       "longitude": 105.805310,
       "altitude": 15.0,
       "captured_at": "2026-11-29T07:22:15.000Z",
       "watermark_text": "Vĩ độ: 21.029120 | Kinh độ: 105.805310\n29/11/2026 14:22:15",
       "exif_written": true,
       "note": "Cột số 14 hơi nghiêng về phía lề đường"
     }
     ```
- **Response `200 OK` / `201 Created` (Idempotent theo `metadata.id`):**
  ```json
  {
    "photo_id": "9b1deb4d-3b7d-4bad-9bdd-2b0d7b3dcb6d",
    "patrol_id": "550e8400-e29b-41d4-a716-446655440000",
    "remote_storage_path": "2026/11/29/550e8400-e29b-41d4-a716-446655440000/9b1deb4d-3b7d-4bad-9bdd-2b0d7b3dcb6d.jpg",
    "status": "stored",
    "server_received_at": "2026-11-29T07:25:00.310Z"
  }
  ```
- **Chính sách sau khi nhận `200/201`:** App cập nhật `patrol_photos.remote_storage_path`, `sync_status = 'synced'` (`"Đã đồng bộ"`), và **KHÔNG tự động xóa file gốc trên điện thoại** (R3.D).
- **Lỗi có thể gặp:** `400`, `401`, `409`, `413 Payload Too Large` (ảnh vượt quá giới hạn dung lượng Server), `422 Unprocessable Entity` (sai `file_sha256` hoặc thiếu ảnh JPEG hợp lệ).

---

#### 7. `POST /patrols/{patrol_id}/submit` — Đóng gói Báo cáo Hoàn chỉnh & Chốt Phiên (`completed`)

Gọi sau khi đã đảm bảo toàn bộ `gps_points` và `patrol_photos` của phiên đã được tải lên thành công (nếu phiên đã chốt `patrol_reports` / `patrol_complete` khi ngoại tuyến trong chế độ `photo_sync_mode == 'manual'`, `SyncCoordinator` tự động xả ảnh của `patrol_id` đó ở Bước 3 trước khi gọi `/submit`). Server đối soát `gps_point_count` và `photo_count`, chuyển phiên sang `completed` và cấp `server_report_code`.

- **Request Body (`application/json`):** Khớp 1-to-1 với `patrol_reports` + danh sách tham chiếu ảnh:
  ```json
  {
    "id": "f47ac10b-58cc-4372-a567-0e02b2c3d479",
    "patrol_id": "550e8400-e29b-41d4-a716-446655440000",
    "technician_id": "a1b2c3d4-1111-4222-8333-444455556666",
    "technician_email": "kythuat01@company.vn",
    "technician_name": "Nguyễn Văn An",
    "route_code": "TUYEN-HN-HP-01",
    "patrol_name": "Tuần tra định kỳ tuyến HN-HP đoạn Km12-Km18",
    "initial_note": "Kiểm tra hành lang tuyến và măng xông số 04",
    "reference_route_name": "tuyen_hn_hp_km12_18.kml",
    "started_at": "2026-11-29T07:00:00.000Z",
    "ended_at": "2026-11-29T09:15:30.000Z",
    "active_duration_sec": 7800,
    "total_distance_m": 6420.5,
    "gps_point_count": 742,
    "photo_count": 5,
    "summary_note": "Tuyến ổn định, cột số 14 hơi nghiêng nhẹ, đã chụp ảnh đối chiếu.",
    "submitted_at": "2026-11-29T09:16:10.123Z",
    "photos": [
      {
        "id": "9b1deb4d-3b7d-4bad-9bdd-2b0d7b3dcb6d",
        "latitude": 21.029120,
        "longitude": 105.805310,
        "captured_at": "2026-11-29T07:22:15.000Z",
        "note": "Cột số 14 hơi nghiêng về phía lề đường",
        "remote_storage_path": "2026/11/29/550e8400-e29b-41d4-a716-446655440000/9b1deb4d-3b7d-4bad-9bdd-2b0d7b3dcb6d.jpg"
      }
    ]
  }
  ```
- **Response `200 OK`:**
  ```json
  {
    "patrol_id": "550e8400-e29b-41d4-a716-446655440000",
    "report_id": "f47ac10b-58cc-4372-a567-0e02b2c3d479",
    "status": "completed",
    "server_report_code": "BC-20261129-0042",
    "ingested_at": "2026-11-29T09:16:11.080Z"
  }
  ```
- **Hành động của App sau `200 OK`:** Lưu `server_report_code` vào `patrol_reports.server_report_code`, cập nhật `sync_status = 'synced'`, `patrol_sessions.status = 'completed'`, `patrol_sessions.sync_status = 'synced'`. **Giữ nguyên ảnh gốc trên máy.**

---

### 5.4 Chuẩn Mã Lỗi HTTP & Phản ứng của `SyncCoordinator` (Thông báo Tiếng Việt)

| Mã HTTP | Ý nghĩa kỹ thuật | Hành động của `SyncCoordinator` | Thông báo tiếng Việt hiển thị cho kỹ thuật viên |
|---|---|---|---|
| **`400` Bad Request** | JSON sai cú pháp hoặc thiếu trường bắt buộc | Đánh dấu item `sync_status = 'failed'`, ghi `last_sync_error`, không tự retry liên tục để tránh lặp vô hạn. | `"Dữ liệu gửi đi không đúng định dạng. Vui lòng kiểm tra lại hoặc liên hệ kỹ thuật hệ thống."` |
| **`401` Unauthorized** | Access Token hết hạn hoặc không hợp lệ | Tự động gọi `POST /auth/refresh` (tối đa 1 lần). Nếu refresh thành công → replay request. Nếu refresh cũng trả `401` → tạm dừng hàng đợi, **giữ nguyên toàn bộ dữ liệu SQLite**. | `"Phiên đăng nhập đã hết hạn. Dữ liệu tuần tra hiện tại vẫn an toàn trên máy; vui lòng đăng nhập lại để tiếp tục đồng bộ."` |
| **`409` Conflict** | Phiên trên Server đã chốt `completed` hoặc tài nguyên xung đột trạng thái | Kiểm tra lại trạng thái từ Server: nếu là báo cáo/lô đã gửi thành công trước đó do rớt mạng lúc nhận phản hồi → đồng bộ trạng thái `synced` cục bộ; ngược lại đánh dấu `failed` để tránh ghi đè sai. | `"Phiên tuần tra này đã được chốt trên máy chủ trước đó. Hệ thống đã đối chiếu và giữ an toàn dữ liệu trên máy."` |
| **`413` Payload Too Large** | Lô GPS quá lớn hoặc file ảnh vượt giới hạn dung lượng Server | Đối với `gps-batch`: tự động chia đôi kích thước lô (ví dụ `200 → 100 → 50`) và thử lại ngay. Đối với `photos`: đánh dấu `failed` và ghi dung lượng vượt ngưỡng. | - Lô GPS: *(tự chia nhỏ và thử lại ngầm)*<br>- Ảnh quá lớn: `"Ảnh vượt quá dung lượng tối đa máy chủ cho phép. Không thể tải ảnh này lên."` |
| **`422` Unprocessable Entity** | Dữ liệu sai quy tắc nghiệp vụ (tọa độ ngoài WGS84, lệch `file_sha256`, thiếu điểm GPS/ảnh khi `submit`) | Nếu lỗi ở `/submit` do thiếu GPS/ảnh trên Server → tự động kiểm tra và đẩy bù các GPS/ảnh còn thiếu rồi gọi `/submit` lại. Nếu do sai SHA-256 ảnh → thử tính lại SHA-256 & upload lại 1 lần; nếu vẫn lỗi → đánh dấu `failed`. | `"Dữ liệu đối soát chưa hợp lệ hoặc ảnh bị lỗi toàn vẹn khi truyền tải. Vui lòng kiểm tra hàng đợi và thử đồng bộ lại."` |
| **`500` Internal Server Error** | Lỗi xử lý nội bộ phía Server | Đưa `sync_outbox` vào chế độ **exponential backoff retry** (`30s → 2m → 5m → 15m`, tối đa 5 lần), không làm mất dữ liệu cục bộ. | `"Máy chủ nội bộ đang gặp sự cố tạm thời. Dữ liệu đã được lưu trên máy và sẽ tự động gửi lại sau."` |
| **`503` Service Unavailable** | Server nội bộ đang bảo trì hoặc quá tải | Tạm hoãn đồng bộ theo backoff (`60s → 5m → 15m`), tiếp tục cho phép kỹ thuật viên tuần tra ngoại tuyến bình thường. | `"Máy chủ đang bảo trì hoặc tạm thời quá tải. Ứng dụng sẽ tự động đồng bộ lại khi máy chủ sẵn sàng."` |
