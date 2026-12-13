# Lược đồ cơ sở dữ liệu SQLite — FiberPatrol (Tuần tra cáp quang)

**Phiên bản thiết kế:** `1.0` (`schemaVersion = 1`)  
**Trạng thái:** Tài liệu thiết kế chuẩn hóa (chưa khởi tạo mã nguồn Flutter)  
**Đối chiếu chuẩn:** Khớp 1-1 với `PROJECT.md` và bộ Hợp đồng dữ liệu JSON / Webhook (`03_hop_dong_json_va_luong_webhook.md`).

---

## 1. Nguyên tắc thiết kế Offline-First & Lựa chọn `drift` (`^2.35.3` + `drift_flutter`)

### 1.1 SQLite là Nguồn sự thật duy nhất (Single Source of Truth — SSOT)
Trong điều kiện tuần tra tuyến cáp quang thực tế (vùng sâu, hầm cáp, vùng mất sóng di động 4G/5G kéo dài), ứng dụng **FiberPatrol** áp dụng triệt để kiến trúc **Offline-First SSOT**:

1. **Giao diện luôn đọc từ SQLite qua Stream phản ứng (`.watch()`):**
   - Toàn bộ màn hình Flutter/Riverpod không bao giờ giữ trạng thái nghiệp vụ chỉ trong RAM hay chờ phản hồi API từ Server mới cập nhật UI.
   - Các DAO của `drift` phát ra `Stream<T>` thông qua `.watch()` / `.watchSingle()`. Bất kỳ thay đổi nào từ Main UI Isolate (tạo phiên tuần tra, tạm dừng, lưu ảnh watermark, bấm xóa ảnh thủ công) hoặc từ Background GPS Isolate (ghi thêm điểm tọa độ mới) đều tự động đẩy dữ liệu mới lên giao diện ngay lập tức.
2. **Mọi ghi nhận hiện trường đều ghi SQLite trước (`Write-Local-First`):**
   - Phiên đăng nhập ngoại tuyến (`technician_sessions`), tuyến cáp tham chiếu đã phân tích (`reference_routes`, `reference_waypoints`), phiên tuần tra (`patrol_sessions`), tọa độ GPS thô (`gps_points`), ảnh hiện trường gắn watermark (`patrol_photos`), và báo cáo kết thúc (`patrol_reports`) **luôn được ghi xuống SQLite trước** với trạng thái `sync_status = 'pending'`.
   - Tầng điều phối đồng bộ (`SyncCoordinator` -> `ISyncRepository`) chỉ đóng vai trò đồng bộ nền bất đồng bộ khi có kết nối mạng (`connectivity_plus`) hoặc khi người dùng bấm `"Đồng bộ ảnh ngay"` / `"Gửi báo cáo tuần tra"`.

### 1.2 Lý do lựa chọn `drift` (`^2.35.3` + `drift_flutter`) thay cho `sqflite`

| Tiêu chí đánh giá | `drift` (`^2.35.3` + `drift_flutter` + `drift_dev`) | `sqflite` |
|---|---|---|
| **An toàn kiểu dữ liệu (Type Safety)** | Kiểm tra câu lệnh SQL, tên cột, kiểu dữ liệu và `Companion` ngay tại thời điểm biên dịch (compile-time). | Chuỗi SQL thô và `Map<String, Object?>`, dễ sai sót chính tả tên cột khi có 9 bảng / 120+ cột. |
| **Tích hợp Riverpod 3.x** | Hỗ trợ gốc `.watch()` / `.watchSingle()` tạo `Stream` phản ứng theo từng bảng/truy vấn. | Không có reactive stream gốc; phải tự xây `StreamController` và phát sự kiện thủ công. |
| **Ghi đồng thời từ Background Isolate** | Hỗ trợ gốc **`DriftIsolate`** + `NativeDatabase.createInBackground` + truyền `SendPort` giữa Main UI Isolate và `flutter_foreground_task` Isolate. | Giao tiếp qua MethodChannel gắn với engine chính; isolate chạy ngầm mở kết nối riêng dễ dính lỗi `SQLITE_BUSY (database is locked)`. |
| **Quản lý Migration** | Có `MigrationStrategy`, `stepByStep`, và công cụ kiểm chứng schema tự động qua `drift_dev`. | Tự viết `onUpgrade(db, old, new)` bằng SQL thô và tự kiểm chứng thủ công. |

### 1.3 Quy ước toàn cục & Bảo mật dữ liệu nhạy cảm

1. **Khóa chính UUID v4 sinh phía client (`TEXT`):**
   - Tất cả các bảng nghiệp vụ sử dụng UUID v4 dạng chuỗi `TEXT` (36 ký tự chuẩn RFC 4122, ví dụ `550e8400-e29b-41d4-a716-446655440000`) do thiết bị tự sinh bằng gói `uuid` khi ngoại tuyến.
   - Khóa chính này đồng thời là khóa chống trùng lặp (**Idempotency Key**) khi đồng bộ lên Supabase hoặc Server nội bộ (`patrol_id`, `client_point_id = gps_points.id`, `client_photo_id = patrol_photos.id`).
2. **Định dạng thời gian chuẩn UTC ISO-8601 (`TEXT`):**
   - Mọi cột thời gian lưu dạng chuỗi `TEXT` theo chuẩn UTC ISO-8601 chính xác đến mili-giây: `YYYY-MM-DDTHH:MM:SS.sssZ` (ví dụ `2026-11-29T07:15:30.125Z`).
   - Định dạng này vừa sắp xếp tăng/giảm chính xác theo thứ tự từ điển (`ORDER BY timestamp ASC` trong SQLite), vừa khớp 1-1 với kiểu `timestamptz` của PostgreSQL và JSON payload. Khi hiển thị lên UI tiếng Việt hoặc in watermark, tầng trình bày chuyển đổi sang giờ địa phương (`dd/MM/yyyy HH:mm:ss`).
3. **Cấu hình SQLite PRAGMA bắt buộc khi mở kết nối (`beforeOpen`):**
   ```sql
   PRAGMA foreign_keys = ON;
   PRAGMA journal_mode = WAL;
   PRAGMA synchronous = NORMAL;
   PRAGMA busy_timeout = 5000;
   PRAGMA temp_store = MEMORY;
   ```
   - `foreign_keys = ON`: Bắt buộc để các ràng buộc `ON DELETE CASCADE` / `ON DELETE SET NULL` có hiệu lực trong SQLite.
   - `journal_mode = WAL` (Write-Ahead Logging): Cho phép Main UI Isolate đọc liên tục (`.watch()`) trong khi Background GPS Isolate ghi tọa độ mà không chặn lẫn nhau.
   - `busy_timeout = 5000`: Đợi tối đa 5.000 ms trước khi báo lỗi bận nếu hai kết nối cùng ghi đồng thời.
4. **Phân tách thông tin nhạy cảm sang `flutter_secure_storage` (`^10.2.0`):**
   - SQLite **KHÔNG** lưu mật khẩu, `access_token`, `refresh_token` của Supabase Auth, hay `Bearer Token` của `DirectServerSyncAdapter`.
   - Toàn bộ token xác thực được mã hóa và lưu trữ riêng trong **`flutter_secure_storage`** (iOS Keychain / Android Keystore):
     - `auth_access_token`
     - `auth_refresh_token`
     - `direct_server_bearer_token`
   - Bảng `technician_sessions` trong SQLite chỉ lưu thông tin định danh không nhạy cảm (`technician_id`, `technician_email`, `technician_name`) và mốc thời gian (`token_expires_at`, `last_online_auth_at`, `is_active`) để kỹ thuật viên vẫn mở app và tuần tra hoàn toàn khi mất sóng.

---

## 2. Sơ đồ quan hệ thực thể (ERD — Mermaid `erDiagram`)

Lược đồ SQLite cục bộ gồm **9 bảng chuẩn**, bao phủ trọn vẹn các chức năng từ Đăng nhập ngoại tuyến (A), Tuyến cáp tham chiếu (B), Phiên tuần tra & Hàng đợi GPS chạy ngầm (C), Chụp ảnh Watermark/EXIF & Lưu giữ cục bộ (D), đến Báo cáo tổng hợp & Hàng đợi đồng bộ (E):

```mermaid
erDiagram
    technician_sessions {
        TEXT technician_id PK
        TEXT technician_email
        TEXT technician_name
        TEXT auth_provider
        TEXT token_expires_at
        TEXT last_online_auth_at
        INTEGER is_active
        TEXT created_at
        TEXT updated_at
    }

    app_settings {
        INTEGER id PK
        TEXT sync_adapter_mode
        TEXT direct_server_base_url
        INTEGER gps_interval_sec
        REAL gps_distance_filter_m
        TEXT photo_sync_mode
        TEXT updated_at
    }

    reference_routes {
        TEXT id PK
        TEXT name
        TEXT source_format
        TEXT original_file_name
        TEXT polylines_json
        INTEGER waypoint_count
        REAL min_lat
        REAL max_lat
        REAL min_lng
        REAL max_lng
        TEXT imported_at
    }

    reference_waypoints {
        TEXT id PK
        TEXT route_id FK
        INTEGER sequence_no
        TEXT name
        TEXT waypoint_type
        TEXT note
        REAL latitude
        REAL longitude
        REAL altitude
    }

    patrol_sessions {
        TEXT id PK
        TEXT technician_id
        TEXT technician_email
        TEXT technician_name
        TEXT route_code
        TEXT patrol_name
        TEXT initial_note
        TEXT reference_route_id FK
        TEXT reference_route_name
        TEXT status
        INTEGER gps_interval_sec
        REAL gps_distance_filter_m
        TEXT started_at
        TEXT paused_at
        TEXT ended_at
        INTEGER active_duration_sec
        REAL total_distance_m
        INTEGER current_segment_index
        TEXT summary_note
        TEXT submitted_at
        TEXT sync_status
        TEXT last_sync_error
        TEXT created_at
        TEXT updated_at
    }

    gps_points {
        TEXT id PK
        TEXT patrol_id FK
        INTEGER sequence_no
        INTEGER segment_index
        REAL latitude
        REAL longitude
        REAL altitude
        REAL accuracy
        REAL speed
        TEXT timestamp
        TEXT sync_status
        TEXT synced_at
        TEXT created_at
    }

    patrol_photos {
        TEXT id PK
        TEXT patrol_id FK
        TEXT local_file_path
        INTEGER local_file_deleted
        TEXT file_name
        INTEGER file_size_bytes
        TEXT file_sha256
        TEXT remote_storage_path
        REAL latitude
        REAL longitude
        REAL altitude
        TEXT captured_at
        TEXT watermark_text
        INTEGER exif_written
        TEXT note
        TEXT sync_status
        TEXT last_sync_error
        TEXT synced_at
        TEXT created_at
    }

    patrol_reports {
        TEXT id PK
        TEXT patrol_id FK
        TEXT technician_id
        TEXT technician_email
        TEXT technician_name
        TEXT route_code
        TEXT patrol_name
        TEXT initial_note
        TEXT reference_route_name
        TEXT started_at
        TEXT ended_at
        INTEGER active_duration_sec
        REAL total_distance_m
        INTEGER gps_point_count
        INTEGER photo_count
        TEXT summary_note
        TEXT submitted_at
        TEXT server_report_code
        TEXT sync_status
        TEXT last_sync_error
        TEXT synced_at
        TEXT created_at
    }

    sync_outbox {
        TEXT id PK
        TEXT entity_type
        TEXT entity_id
        TEXT patrol_id FK
        INTEGER retry_count
        TEXT next_retry_at
        TEXT status
        TEXT last_error
        TEXT created_at
        TEXT updated_at
    }

    reference_routes ||--o{ reference_waypoints : "chứa các điểm mốc (CASCADE)"
    reference_routes |o--o{ patrol_sessions : "tham chiếu tùy chọn (SET NULL)"
    patrol_sessions ||--o{ gps_points : "ghi nhận tọa độ GPS (CASCADE)"
    patrol_sessions ||--o{ patrol_photos : "chứa ảnh hiện trường (CASCADE)"
    patrol_sessions ||--o| patrol_reports : "tổng hợp 1-1 (CASCADE)"
    patrol_sessions ||--o{ sync_outbox : "điều phối thứ tự đồng bộ (CASCADE)"
    technician_sessions ||..o{ patrol_sessions : "gắn định danh kỹ thuật viên"
```

> **Ghi chú thiết kế quan hệ:**
> - Giữa `technician_sessions` và `patrol_sessions` dùng tham chiếu logic (không đặt `FOREIGN KEY` cứng) để nếu kỹ thuật viên đăng xuất/đăng nhập lại hoặc làm mới định danh, các dữ liệu tuần tra cũ vẫn giữ nguyên ảnh chụp `technician_id`, `technician_email`, `technician_name` (denormalized snapshot) phục vụ truy vết và gửi báo cáo không mất mát.
> - Tương tự, `patrol_sessions.reference_route_id` dùng `ON DELETE SET NULL` kèm cột `reference_route_name` lưu bản sao tên tuyến để dù người dùng xóa file tuyến tham chiếu khỏi máy sau này, lịch sử và báo cáo tuần tra vẫn bảo toàn tên tuyến gốc.

---

## 3. Đặc tả chi tiết từng bảng & Câu lệnh SQLite DDL hoàn chỉnh

### Bảng 1: `technician_sessions`
Lưu thông tin định danh kỹ thuật viên và trạng thái phiên đăng nhập cục bộ để mở ứng dụng và thực hiện tuần tra hoàn toàn khi mất sóng (Chức năng A). Token bí mật (`access_token`, `refresh_token`) được lưu trong `flutter_secure_storage`, không lưu trong bảng này.

| Tên cột | Kiểu SQLite | Kiểu Drift / Dart | Ràng buộc (PK/FK/CHECK/NOT NULL/DEFAULT) | Ý nghĩa & Đối chiếu JSON |
|---|---|---|---|---|
| `technician_id` | `TEXT` | `TextColumn` / `String` | `PRIMARY KEY NOT NULL` | UUID tài khoản kỹ thuật viên (`auth.users.id` của Supabase hoặc User ID của Direct Server). Khớp `technician_id` trong JSON. |
| `technician_email` | `TEXT` | `TextColumn` / `String` | `NOT NULL` | Email đăng nhập kỹ thuật viên. Khớp `technician_email` trong JSON. |
| `technician_name` | `TEXT` | `TextColumn` / `String` | `NOT NULL` | Họ tên hiển thị kỹ thuật viên. Khớp `technician_name` trong JSON. |
| `auth_provider` | `TEXT` | `TextColumn` / `String` | `NOT NULL DEFAULT 'supabase' CHECK (auth_provider IN ('supabase', 'direct'))` | Nguồn xác thực đang dùng (`supabase` hoặc `direct`). |
| `token_expires_at` | `TEXT` | `TextColumn` / `String?` | `NULL` | Thời điểm hết hạn dự kiến của access token (UTC ISO-8601) để kích hoạt silent refresh khi có mạng; nếu hết hạn khi offline vẫn không chặn tuần tra. |
| `last_online_auth_at` | `TEXT` | `TextColumn` / `String` | `NOT NULL` | Thời điểm xác thực online thành công gần nhất (UTC ISO-8601). |
| `is_active` | `INTEGER` | `IntColumn` / `int` | `NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1))` | Cờ phiên hiện hành (`1`: đang đăng nhập/mở khóa offline; `0`: đã đăng xuất). |
| `created_at` | `TEXT` | `TextColumn` / `String` | `NOT NULL` | Thời điểm tạo bản ghi cục bộ (UTC ISO-8601). |
| `updated_at` | `TEXT` | `TextColumn` / `String` | `NOT NULL` | Thời điểm cập nhật gần nhất (UTC ISO-8601). |

**Chỉ mục & DDL SQLite 3 (`technician_sessions`):**
```sql
CREATE TABLE IF NOT EXISTS technician_sessions (
    technician_id       TEXT PRIMARY KEY NOT NULL,
    technician_email    TEXT NOT NULL,
    technician_name     TEXT NOT NULL,
    auth_provider       TEXT NOT NULL DEFAULT 'supabase'
                        CHECK (auth_provider IN ('supabase', 'direct')),
    token_expires_at    TEXT NULL,
    last_online_auth_at TEXT NOT NULL,
    is_active           INTEGER NOT NULL DEFAULT 1
                        CHECK (is_active IN (0, 1)),
    created_at          TEXT NOT NULL,
    updated_at          TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_tech_sessions_active
    ON technician_sessions(is_active);
```

**Định nghĩa Drift Table (`technician_sessions_table.dart`):**
```dart
@TableIndex(name: 'idx_tech_sessions_active', columns: {#isActive})
class TechnicianSessions extends Table {
  TextColumn get technicianId => text()();
  TextColumn get technicianEmail => text()();
  TextColumn get technicianName => text()();
  TextColumn get authProvider => text()
      .withDefault(const Constant('supabase'))
      .check(authProvider.isIn(['supabase', 'direct']))();
  TextColumn get tokenExpiresAt => text().nullable()();
  TextColumn get lastOnlineAuthAt => text()();
  IntColumn get isActive => integer()
      .withDefault(const Constant(1))
      .check(isActive.isIn([0, 1]))();
  TextColumn get createdAt => text()();
  TextColumn get updatedAt => text()();

  @override
  Set<Column> get primaryKey => {technicianId};
}
```

---

### Bảng 2: `app_settings`
Lưu cấu hình vận hành đơn dòng (`id = 1`) trên thiết bị: chế độ adapter đồng bộ (`SupabaseStagingSyncAdapter` vs `DirectServerSyncAdapter`), Base URL Server nội bộ, chu kỳ ghi GPS (`10s` / `15m`), và chế độ đồng bộ ảnh (`auto` / `manual`).

| Tên cột | Kiểu SQLite | Kiểu Drift / Dart | Ràng buộc (PK/FK/CHECK/NOT NULL/DEFAULT) | Ý nghĩa & Đối chiếu JSON |
|---|---|---|---|---|
| `id` | `INTEGER` | `IntColumn` / `int` | `PRIMARY KEY NOT NULL DEFAULT 1 CHECK (id = 1)` | Khóa đơn dòng cố định bằng `1` (Single-row configuration table). |
| `sync_adapter_mode` | `TEXT` | `TextColumn` / `String` | `NOT NULL DEFAULT 'supabase_staging' CHECK (sync_adapter_mode IN ('supabase_staging', 'direct_server'))` | Chọn triển khai `ISyncRepository` đang kích hoạt (`supabase_staging` mặc định hoặc `direct_server`). |
| `direct_server_base_url` | `TEXT` | `TextColumn` / `String?` | `NULL` | Base URL của REST API Server nội bộ khi dùng `DirectServerSyncAdapter` (Bearer Token nằm ở `flutter_secure_storage`). |
| `gps_interval_sec` | `INTEGER` | `IntColumn` / `int` | `NOT NULL DEFAULT 10 CHECK (gps_interval_sec >= 1)` | Chu kỳ thời gian ghi GPS mặc định (`10` giây). |
| `gps_distance_filter_m` | `REAL` | `RealColumn` / `double` | `NOT NULL DEFAULT 15.0 CHECK (gps_distance_filter_m >= 0.0)` | Ngưỡng khoảng cách tối thiểu ghi GPS mặc định (`15.0` mét). |
| `photo_sync_mode` | `TEXT` | `TextColumn` / `String` | `NOT NULL DEFAULT 'auto' CHECK (photo_sync_mode IN ('auto', 'manual'))` | Chế độ đồng bộ ảnh hiện trường: `'auto'` (tự động khi có mạng) hoặc `'manual'` (chờ bấm `"Đồng bộ ảnh ngay"`). |
| `updated_at` | `TEXT` | `TextColumn` / `String` | `NOT NULL` | Thời điểm thay đổi cấu hình gần nhất (UTC ISO-8601). |

**Chỉ mục & DDL SQLite 3 (`app_settings`):**
```sql
CREATE TABLE IF NOT EXISTS app_settings (
    id                     INTEGER PRIMARY KEY NOT NULL DEFAULT 1
                           CHECK (id = 1),
    sync_adapter_mode      TEXT NOT NULL DEFAULT 'supabase_staging'
                           CHECK (sync_adapter_mode IN ('supabase_staging', 'direct_server')),
    direct_server_base_url TEXT NULL,
    gps_interval_sec       INTEGER NOT NULL DEFAULT 10
                           CHECK (gps_interval_sec >= 1),
    gps_distance_filter_m  REAL NOT NULL DEFAULT 15.0
                           CHECK (gps_distance_filter_m >= 0.0),
    photo_sync_mode        TEXT NOT NULL DEFAULT 'auto'
                           CHECK (photo_sync_mode IN ('auto', 'manual')),
    updated_at             TEXT NOT NULL
);
```

**Định nghĩa Drift Table (`app_settings_table.dart`):**
```dart
class AppSettings extends Table {
  IntColumn get id => integer()
      .withDefault(const Constant(1))
      .check(id.equals(1))();
  TextColumn get syncAdapterMode => text()
      .withDefault(const Constant('supabase_staging'))
      .check(syncAdapterMode.isIn(['supabase_staging', 'direct_server']))();
  TextColumn get directServerBaseUrl => text().nullable()();
  IntColumn get gpsIntervalSec => integer()
      .withDefault(const Constant(10))
      .check(gpsIntervalSec.isBiggerOrEqualValue(1))();
  RealColumn get gpsDistanceFilterM => real()
      .withDefault(const Constant(15.0))
      .check(gpsDistanceFilterM.isBiggerOrEqualValue(0.0))();
  TextColumn get photoSyncMode => text()
      .withDefault(const Constant('auto'))
      .check(photoSyncMode.isIn(['auto', 'manual']))();
  TextColumn get updatedAt => text()();

  @override
  Set<Column> get primaryKey => {id};
}
```

---

### Bảng 3: `reference_routes`
Lưu bộ nhớ đệm ngoại tuyến (cache) các tuyến cáp tham chiếu đã nạp từ thiết bị (`.kml`, `.geojson`, `.csv`) để kỹ thuật viên bám tuyến trên bản đồ ngay cả khi không có kết nối mạng (Chức năng B).

| Tên cột | Kiểu SQLite | Kiểu Drift / Dart | Ràng buộc (PK/FK/CHECK/NOT NULL/DEFAULT) | Ý nghĩa & Đối chiếu JSON |
|---|---|---|---|---|
| `id` | `TEXT` | `TextColumn` / `String` | `PRIMARY KEY NOT NULL` | UUID v4 của tuyến tham chiếu được lưu cục bộ. |
| `name` | `TEXT` | `TextColumn` / `String` | `NOT NULL` | Tên hiển thị của tuyến (từ `<Document><name>` của KML, `name` của GeoJSON hoặc tên file gốc). Gắn vào `patrol_sessions.reference_route_name`. |
| `source_format` | `TEXT` | `TextColumn` / `String` | `NOT NULL CHECK (source_format IN ('kml', 'geojson', 'csv'))` | Định dạng file nguồn đã phân tích. |
| `original_file_name` | `TEXT` | `TextColumn` / `String` | `NOT NULL` | Tên file gốc người dùng chọn (ví dụ `tuyen_hn_hp.kml`). |
| `polylines_json` | `TEXT` | `TextColumn` / `String` | `NOT NULL` | Mảng chuỗi tọa độ đã chuẩn hóa `[latitude, longitude]` dạng JSON (`[[[lat, lng], ...], ...]`), hỗ trợ nhiều nhánh (`MultiLineString`, nhiều `<LineString>`, hoặc chuỗi điểm CSV đã sắp theo `stt`). |
| `waypoint_count` | `INTEGER` | `IntColumn` / `int` | `NOT NULL DEFAULT 0 CHECK (waypoint_count >= 0)` | Tổng số điểm mốc (cột, măng xông, trạm, điểm CSV) trong bảng `reference_waypoints`. |
| `min_lat` | `REAL` | `RealColumn` / `double` | `NOT NULL` | Vĩ độ nhỏ nhất (bounding box) để tự động zoom bản đồ vừa toàn tuyến (`fitBounds`). |
| `max_lat` | `REAL` | `RealColumn` / `double` | `NOT NULL` | Vĩ độ lớn nhất (bounding box). |
| `min_lng` | `REAL` | `RealColumn` / `double` | `NOT NULL` | Kinh độ nhỏ nhất (bounding box). |
| `max_lng` | `REAL` | `RealColumn` / `double` | `NOT NULL` | Kinh độ lớn nhất (bounding box). |
| `imported_at` | `TEXT` | `TextColumn` / `String` | `NOT NULL` | Thời điểm nạp file vào cache cục bộ (UTC ISO-8601). |

**Chỉ mục & DDL SQLite 3 (`reference_routes`):**
```sql
CREATE TABLE IF NOT EXISTS reference_routes (
    id                 TEXT PRIMARY KEY NOT NULL,
    name               TEXT NOT NULL,
    source_format      TEXT NOT NULL
                       CHECK (source_format IN ('kml', 'geojson', 'csv')),
    original_file_name TEXT NOT NULL,
    polylines_json     TEXT NOT NULL,
    waypoint_count     INTEGER NOT NULL DEFAULT 0
                       CHECK (waypoint_count >= 0),
    min_lat            REAL NOT NULL,
    max_lat            REAL NOT NULL,
    min_lng            REAL NOT NULL,
    max_lng            REAL NOT NULL,
    imported_at        TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_ref_routes_imported
    ON reference_routes(imported_at DESC);
```

**Định nghĩa Drift Table (`reference_routes_table.dart`):**
```dart
@TableIndex(name: 'idx_ref_routes_imported', columns: {#importedAt})
class ReferenceRoutes extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get sourceFormat => text()
      .check(sourceFormat.isIn(['kml', 'geojson', 'csv']))();
  TextColumn get originalFileName => text()();
  TextColumn get polylinesJson => text()();
  IntColumn get waypointCount => integer()
      .withDefault(const Constant(0))
      .check(waypointCount.isBiggerOrEqualValue(0))();
  RealColumn get minLat => real()();
  RealColumn get maxLat => real()();
  RealColumn get minLng => real()();
  RealColumn get maxLng => real()();
  TextColumn get importedAt => text()();

  @override
  Set<Column> get primaryKey => {id};
}
```

---

### Bảng 4: `reference_waypoints`
Lưu chi tiết các điểm mốc tham chiếu thuộc `reference_routes` (cột, măng xông, trạm từ `<Placemark>`/`Point` hoặc từng dòng tọa độ `.csv` theo thứ tự `sequence_no`).

| Tên cột | Kiểu SQLite | Kiểu Drift / Dart | Ràng buộc (PK/FK/CHECK/NOT NULL/DEFAULT) | Ý nghĩa & Đối chiếu JSON |
|---|---|---|---|---|
| `id` | `TEXT` | `TextColumn` / `String` | `PRIMARY KEY NOT NULL` | UUID v4 của điểm mốc tham chiếu. |
| `route_id` | `TEXT` | `TextColumn` / `String` | `NOT NULL REFERENCES reference_routes(id) ON DELETE CASCADE` | Khóa ngoại trỏ về tuyến tham chiếu cha; xóa tuyến sẽ tự động xóa sạch các điểm mốc con. |
| `sequence_no` | `INTEGER` | `IntColumn` / `int` | `NOT NULL CHECK (sequence_no >= 0)` | Số thứ tự điểm trên tuyến (lấy từ cột `stt` của CSV nếu có hoặc theo thứ tự dòng/thẻ đọc được). |
| `name` | `TEXT` | `TextColumn` / `String?` | `NULL` | Tên điểm mốc (ví dụ `"Cột 14"`, `"MX-02"`, `"Trạm B"`). |
| `waypoint_type` | `TEXT` | `TextColumn` / `String` | `NOT NULL DEFAULT 'waypoint' CHECK (waypoint_type IN ('pole', 'splice_closure', 'station', 'waypoint'))` | Phân loại marker hiển thị icon tương ứng trên bản đồ: `'pole'` (cột), `'splice_closure'` (măng xông), `'station'` (trạm), `'waypoint'` (điểm tuyến chung). |
| `note` | `TEXT` | `TextColumn` / `String?` | `NULL` | Mô tả/ghi chú đọc từ `<description>` (KML), `properties.note` (GeoJSON) hoặc cột `note` (CSV). |
| `latitude` | `REAL` | `RealColumn` / `double` | `NOT NULL CHECK (latitude >= -90.0 AND latitude <= 90.0)` | Vĩ độ chuẩn hóa WGS84. |
| `longitude` | `REAL` | `RealColumn` / `double` | `NOT NULL CHECK (longitude >= -180.0 AND longitude <= 180.0)` | Kinh độ chuẩn hóa WGS84. |
| `altitude` | `REAL` | `RealColumn` / `double?` | `NULL` | Cao độ tùy chọn nếu file KML/GeoJSON có thành phần thứ 3. |

**Chỉ mục & DDL SQLite 3 (`reference_waypoints`):**
```sql
CREATE TABLE IF NOT EXISTS reference_waypoints (
    id            TEXT PRIMARY KEY NOT NULL,
    route_id      TEXT NOT NULL
                  REFERENCES reference_routes(id) ON DELETE CASCADE,
    sequence_no   INTEGER NOT NULL
                  CHECK (sequence_no >= 0),
    name          TEXT NULL,
    waypoint_type TEXT NOT NULL DEFAULT 'waypoint'
                  CHECK (waypoint_type IN ('pole', 'splice_closure', 'station', 'waypoint')),
    note          TEXT NULL,
    latitude      REAL NOT NULL
                  CHECK (latitude >= -90.0 AND latitude <= 90.0),
    longitude     REAL NOT NULL
                  CHECK (longitude >= -180.0 AND longitude <= 180.0),
    altitude      REAL NULL
);

CREATE INDEX IF NOT EXISTS idx_ref_waypoints_route_seq
    ON reference_waypoints(route_id, sequence_no);
```

**Định nghĩa Drift Table (`reference_waypoints_table.dart`):**
```dart
@TableIndex(name: 'idx_ref_waypoints_route_seq', columns: {#routeId, #sequenceNo})
class ReferenceWaypoints extends Table {
  TextColumn get id => text()();
  TextColumn get routeId => text()
      .references(ReferenceRoutes, #id, onDelete: KeyAction.cascade)();
  IntColumn get sequenceNo => integer()
      .check(sequenceNo.isBiggerOrEqualValue(0))();
  TextColumn get name => text().nullable()();
  TextColumn get waypointType => text()
      .withDefault(const Constant('waypoint'))
      .check(waypointType.isIn(['pole', 'splice_closure', 'station', 'waypoint']))();
  TextColumn get note => text().nullable()();
  RealColumn get latitude => real()
      .check(latitude.isBetweenValues(-90.0, 90.0))();
  RealColumn get longitude => real()
      .check(longitude.isBetweenValues(-180.0, 180.0))();
  RealColumn get altitude => real().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}
```

---

### Bảng 5: `patrol_sessions`
Bảng trung tâm quản lý toàn bộ vòng đời phiên tuần tra (`active -> paused -> ended_local -> completed`) và trạng thái đồng bộ với máy chủ. Khớp 1-1 với `public.patrol_sessions` trên Supabase và payload `PUT /patrols/{patrol_id}` của `DirectServerSyncAdapter`.

| Tên cột | Kiểu SQLite | Kiểu Drift / Dart | Ràng buộc (PK/FK/CHECK/NOT NULL/DEFAULT) | Ý nghĩa & Đối chiếu JSON |
|---|---|---|---|---|
| `id` | `TEXT` | `TextColumn` / `String` | `PRIMARY KEY NOT NULL` | UUID v4 sinh phía client; dùng làm `patrol_id` xuyên suốt SQLite, Supabase và Server nội bộ. |
| `technician_id` | `TEXT` | `TextColumn` / `String` | `NOT NULL` | UUID kỹ thuật viên (tự động gắn từ `technician_sessions`). Khớp `technician_id` trong JSON. |
| `technician_email` | `TEXT` | `TextColumn` / `String` | `NOT NULL` | Email kỹ thuật viên. Khớp `technician_email` trong JSON. |
| `technician_name` | `TEXT` | `TextColumn` / `String` | `NOT NULL` | Tên kỹ thuật viên. Khớp `technician_name` trong JSON. |
| `route_code` | `TEXT` | `TextColumn` / `String` | `NOT NULL` | Mã tuyến / tên đợt tuần tra kỹ thuật viên nhập khi bắt đầu. Khớp `route_code` trong JSON. |
| `patrol_name` | `TEXT` | `TextColumn` / `String` | `NOT NULL` | Tên hiển thị đợt tuần tra (có thể giống `route_code` hoặc nhập riêng). Khớp `patrol_name` trong JSON. |
| `initial_note` | `TEXT` | `TextColumn` / `String?` | `NULL` | Ghi chú ban đầu khi xuất phát. Khớp `initial_note` trong JSON. |
| `reference_route_id` | `TEXT` | `TextColumn` / `String?` | `NULL REFERENCES reference_routes(id) ON DELETE SET NULL` | Khóa ngoại trỏ tới tuyến tham chiếu cục bộ đã chọn (chỉ dùng nội bộ trên app). |
| `reference_route_name` | `TEXT` | `TextColumn` / `String?` | `NULL` | Tên tuyến tham chiếu (denormalized snapshot để giữ lịch sử và gửi lên JSON `reference_route_name`). |
| `status` | `TEXT` | `TextColumn` / `String` | `NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'paused', 'ended_local', 'completed'))` | Trạng thái vòng đời: `'active'` (đang ghi GPS), `'paused'` (tạm dừng), `'ended_local'` (đã bấm Kết thúc, đang xem màn hình Tổng hợp), `'completed'` (đã xác nhận Gửi báo cáo). **Quy tắc kẹp trạng thái ở Bước 1 (`SyncCoordinator` / `upsertPatrolSession`):** các trạng thái local `'active' \| 'ended_local' \| 'completed'` BẮT BUỘC phải kẹp thành `'in_progress'` (và `'paused'` → `'paused'`); **CHỈ** Bước 4 (`submitCompletedReport`) mới được đặt remote `status = 'completed'` sau khi toàn bộ GPS & ảnh đã đồng bộ. |
| `gps_interval_sec` | `INTEGER` | `IntColumn` / `int` | `NOT NULL DEFAULT 10 CHECK (gps_interval_sec > 0)` | Chu kỳ thời gian áp dụng cho phiên này (sao chép từ `app_settings` lúc bắt đầu). Khớp `gps_interval_sec`. |
| `gps_distance_filter_m` | `REAL` | `RealColumn` / `double` | `NOT NULL DEFAULT 15.0 CHECK (gps_distance_filter_m >= 0.0)` | Ngưỡng khoảng cách áp dụng cho phiên này (mét). Khớp `gps_distance_filter_m`. |
| `started_at` | `TEXT` | `TextColumn` / `String` | `NOT NULL` | Thời điểm bắt đầu tuần tra (UTC ISO-8601). Khớp `started_at`. |
| `paused_at` | `TEXT` | `TextColumn` / `String?` | `NULL` | Mốc bắt đầu khoảng tạm dừng hiện tại (nếu `status = 'paused'`, dùng tính `active_duration_sec`). |
| `ended_at` | `TEXT` | `TextColumn` / `String?` | `NULL` | Thời điểm bấm Kết thúc tuần tra (UTC ISO-8601). Khớp `ended_at`. |
| `active_duration_sec` | `INTEGER` | `IntColumn` / `int` | `NOT NULL DEFAULT 0 CHECK (active_duration_sec >= 0)` | Tổng thời gian tuần tra thực tế tính bằng giây (không tính thời gian tạm dừng). Khớp `active_duration_sec`. |
| `total_distance_m` | `REAL` | `RealColumn` / `double` | `NOT NULL DEFAULT 0.0 CHECK (total_distance_m >= 0.0)` | Tổng quãng đường di chuyển tích lũy (mét) tính theo từng `segment_index`. Khớp `total_distance_m`. |
| `current_segment_index` | `INTEGER` | `IntColumn` / `int` | `NOT NULL DEFAULT 0 CHECK (current_segment_index >= 0)` | Chỉ số đoạn hành trình hiện tại (tăng `+1` mỗi lần bấm `Tiếp tục` sau `Tạm dừng` để tránh nối đường thẳng qua quãng nghỉ). |
| `summary_note` | `TEXT` | `TextColumn` / `String?` | `NULL` | Ô nhập `"Ghi chú báo cáo tổng hợp"` ở màn hình kết thúc. Khớp `summary_note`. |
| `submitted_at` | `TEXT` | `TextColumn` / `String?` | `NULL` | Thời điểm kỹ thuật viên bấm `"Gửi báo cáo tuần tra"` (UTC ISO-8601). Khớp `submitted_at`. |
| `sync_status` | `TEXT` | `TextColumn` / `String` | `NOT NULL DEFAULT 'pending' CHECK (sync_status IN ('pending', 'syncing', 'synced', 'failed'))` | Trạng thái đồng bộ header phiên lên Cloud/Server. |
| `last_sync_error` | `TEXT` | `TextColumn` / `String?` | `NULL` | Thông báo lỗi gần nhất nếu đồng bộ thất bại (phục vụ chẩn đoán & thử lại). |
| `created_at` | `TEXT` | `TextColumn` / `String` | `NOT NULL` | Thời điểm tạo bản ghi (UTC ISO-8601). |
| `updated_at` | `TEXT` | `TextColumn` / `String` | `NOT NULL` | Thời điểm cập nhật bản ghi gần nhất (UTC ISO-8601). |

**Chỉ mục & DDL SQLite 3 (`patrol_sessions`):**
```sql
CREATE TABLE IF NOT EXISTS patrol_sessions (
    id                    TEXT PRIMARY KEY NOT NULL,
    technician_id         TEXT NOT NULL,
    technician_email      TEXT NOT NULL,
    technician_name       TEXT NOT NULL,
    route_code            TEXT NOT NULL,
    patrol_name           TEXT NOT NULL,
    initial_note          TEXT NULL,
    reference_route_id    TEXT NULL
                          REFERENCES reference_routes(id) ON DELETE SET NULL,
    reference_route_name  TEXT NULL,
    status                TEXT NOT NULL DEFAULT 'active'
                          CHECK (status IN ('active', 'paused', 'ended_local', 'completed')),
    gps_interval_sec      INTEGER NOT NULL DEFAULT 10
                          CHECK (gps_interval_sec > 0),
    gps_distance_filter_m REAL NOT NULL DEFAULT 15.0
                          CHECK (gps_distance_filter_m >= 0.0),
    started_at            TEXT NOT NULL,
    paused_at             TEXT NULL,
    ended_at              TEXT NULL,
    active_duration_sec   INTEGER NOT NULL DEFAULT 0
                          CHECK (active_duration_sec >= 0),
    total_distance_m      REAL NOT NULL DEFAULT 0.0
                          CHECK (total_distance_m >= 0.0),
    current_segment_index INTEGER NOT NULL DEFAULT 0
                          CHECK (current_segment_index >= 0),
    summary_note          TEXT NULL,
    submitted_at          TEXT NULL,
    sync_status           TEXT NOT NULL DEFAULT 'pending'
                          CHECK (sync_status IN ('pending', 'syncing', 'synced', 'failed')),
    last_sync_error       TEXT NULL,
    created_at            TEXT NOT NULL,
    updated_at            TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_patrol_status
    ON patrol_sessions(status);

CREATE INDEX IF NOT EXISTS idx_patrol_sync
    ON patrol_sessions(sync_status, updated_at);

CREATE INDEX IF NOT EXISTS idx_patrol_tech_started
    ON patrol_sessions(technician_id, started_at DESC);
```

**Định nghĩa Drift Table (`patrol_sessions_table.dart`):**
```dart
@TableIndex(name: 'idx_patrol_status', columns: {#status})
@TableIndex(name: 'idx_patrol_sync', columns: {#syncStatus, #updatedAt})
@TableIndex(name: 'idx_patrol_tech_started', columns: {#technicianId, #startedAt})
class PatrolSessions extends Table {
  TextColumn get id => text()();
  TextColumn get technicianId => text()();
  TextColumn get technicianEmail => text()();
  TextColumn get technicianName => text()();
  TextColumn get routeCode => text()();
  TextColumn get patrolName => text()();
  TextColumn get initialNote => text().nullable()();
  TextColumn get referenceRouteId => text()
      .nullable()
      .references(ReferenceRoutes, #id, onDelete: KeyAction.setNull)();
  TextColumn get referenceRouteName => text().nullable()();
  TextColumn get status => text()
      .withDefault(const Constant('active'))
      .check(status.isIn(['active', 'paused', 'ended_local', 'completed']))();
  IntColumn get gpsIntervalSec => integer()
      .withDefault(const Constant(10))
      .check(gpsIntervalSec.isBiggerThanValue(0))();
  RealColumn get gpsDistanceFilterM => real()
      .withDefault(const Constant(15.0))
      .check(gpsDistanceFilterM.isBiggerOrEqualValue(0.0))();
  TextColumn get startedAt => text()();
  TextColumn get pausedAt => text().nullable()();
  TextColumn get endedAt => text().nullable()();
  IntColumn get activeDurationSec => integer()
      .withDefault(const Constant(0))
      .check(activeDurationSec.isBiggerOrEqualValue(0))();
  RealColumn get totalDistanceM => real()
      .withDefault(const Constant(0.0))
      .check(totalDistanceM.isBiggerOrEqualValue(0.0))();
  IntColumn get currentSegmentIndex => integer()
      .withDefault(const Constant(0))
      .check(currentSegmentIndex.isBiggerOrEqualValue(0))();
  TextColumn get summaryNote => text().nullable()();
  TextColumn get submittedAt => text().nullable()();
  TextColumn get syncStatus => text()
      .withDefault(const Constant('pending'))
      .check(syncStatus.isIn(['pending', 'syncing', 'synced', 'failed']))();
  TextColumn get lastSyncError => text().nullable()();
  TextColumn get createdAt => text()();
  TextColumn get updatedAt => text()();

  @override
  Set<Column> get primaryKey => {id};
}
```

---

### Bảng 6: `gps_points`
Hàng đợi dữ liệu tọa độ GPS thô tần suất cao (mặc định `10 giây` hoặc `15 mét`). Tên toàn bộ các cột nghiệp vụ khớp 100% 1-1 với Supabase `public.gps_points` và `DirectServerSyncAdapter` (bao gồm cột `timestamp`).

| Tên cột | Kiểu SQLite | Kiểu Drift / Dart | Ràng buộc (PK/FK/CHECK/NOT NULL/DEFAULT) | Ý nghĩa & Đối chiếu JSON |
|---|---|---|---|---|
| `id` | `TEXT` | `TextColumn` / `String` | `PRIMARY KEY NOT NULL` | UUID v4 sinh tại client, đóng vai trò `client_point_id` chống ghi trùng khi đồng bộ lại. |
| `patrol_id` | `TEXT` | `TextColumn` / `String` | `NOT NULL REFERENCES patrol_sessions(id) ON DELETE CASCADE` | Khóa ngoại trỏ tới `patrol_sessions.id`. |
| `sequence_no` | `INTEGER` | `IntColumn` / `int` | `NOT NULL CHECK (sequence_no >= 1)` | Thứ tự tăng dần liên tục (`1, 2, 3...`) trong phạm vi một `patrol_id`. Đảm bảo vẽ polyline chính xác kể cả khi nhiều điểm có cùng giây. |
| `segment_index` | `INTEGER` | `IntColumn` / `int` | `NOT NULL DEFAULT 0 CHECK (segment_index >= 0)` | Chỉ số phân đoạn liên tục giữa các lần `Tạm dừng` / `Tiếp tục`; bản đồ chỉ nối dây giữa các điểm có cùng `segment_index`. |
| `latitude` | `REAL` | `RealColumn` / `double` | `NOT NULL CHECK (latitude >= -90.0 AND latitude <= 90.0)` | Vĩ độ thô WGS84 từ `geolocator`. Khớp `latitude` trong JSON. |
| `longitude` | `REAL` | `RealColumn` / `double` | `NOT NULL CHECK (longitude >= -180.0 AND longitude <= 180.0)` | Kinh độ thô WGS84 từ `geolocator`. Khớp `longitude` trong JSON. |
| `altitude` | `REAL` | `RealColumn` / `double` | `NOT NULL DEFAULT 0.0` | Độ cao (mét) từ cảm biến GPS. Khớp `altitude` trong JSON. |
| `accuracy` | `REAL` | `RealColumn` / `double` | `NOT NULL DEFAULT 0.0 CHECK (accuracy >= 0.0)` | Bán kính sai số ngang (mét). Khớp `accuracy` trong JSON. |
| `speed` | `REAL` | `RealColumn` / `double` | `NOT NULL DEFAULT 0.0 CHECK (speed >= 0.0)` | Vận tốc di chuyển (m/s). Khớp `speed` trong JSON. |
| `timestamp` | `TEXT` | `TextColumn` / `String` | `NOT NULL` | Thời điểm ghi nhận GPS thực tế từ vệ tinh/OS (UTC ISO-8601). Khớp trực tiếp 1-1 với trường `timestamp` trong JSON & PostgreSQL. |
| `sync_status` | `TEXT` | `TextColumn` / `String` | `NOT NULL DEFAULT 'pending' CHECK (sync_status IN ('pending', 'syncing', 'synced', 'failed'))` | Trạng thái hàng đợi đồng bộ (`pending` khi mất sóng). |
| `synced_at` | `TEXT` | `TextColumn` / `String?` | `NULL` | Thời điểm điểm GPS này được Server/Cloud xác nhận đã nhận thành công (UTC ISO-8601). |
| `created_at` | `TEXT` | `TextColumn` / `String` | `NOT NULL` | Thời điểm chèn bản ghi vào SQLite (UTC ISO-8601). |

**Chỉ mục & DDL SQLite 3 (`gps_points`):**
- `uq_gps_patrol_seq`: Bảo đảm duy nhất `(patrol_id, sequence_no)` và tối ưu hóa vẽ lộ trình bản đồ theo thứ tự.
- `idx_gps_sync_queue`: Tối ưu truy vấn hàng đợi `WHERE sync_status = 'pending' ORDER BY patrol_id, sequence_no LIMIT 100`.
- `idx_gps_patrol_seg`: Tối ưu vẽ từng đoạn polyline tách biệt sau khi tạm dừng/tiếp tục.

```sql
CREATE TABLE IF NOT EXISTS gps_points (
    id            TEXT PRIMARY KEY NOT NULL,
    patrol_id     TEXT NOT NULL
                  REFERENCES patrol_sessions(id) ON DELETE CASCADE,
    sequence_no   INTEGER NOT NULL
                  CHECK (sequence_no >= 1),
    segment_index INTEGER NOT NULL DEFAULT 0
                  CHECK (segment_index >= 0),
    latitude      REAL NOT NULL
                  CHECK (latitude >= -90.0 AND latitude <= 90.0),
    longitude     REAL NOT NULL
                  CHECK (longitude >= -180.0 AND longitude <= 180.0),
    altitude      REAL NOT NULL DEFAULT 0.0,
    accuracy      REAL NOT NULL DEFAULT 0.0
                  CHECK (accuracy >= 0.0),
    speed         REAL NOT NULL DEFAULT 0.0
                  CHECK (speed >= 0.0),
    timestamp     TEXT NOT NULL,
    sync_status   TEXT NOT NULL DEFAULT 'pending'
                  CHECK (sync_status IN ('pending', 'syncing', 'synced', 'failed')),
    synced_at     TEXT NULL,
    created_at    TEXT NOT NULL
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_gps_patrol_seq
    ON gps_points(patrol_id, sequence_no);

CREATE INDEX IF NOT EXISTS idx_gps_sync_queue
    ON gps_points(sync_status, patrol_id, sequence_no);

CREATE INDEX IF NOT EXISTS idx_gps_patrol_seg
    ON gps_points(patrol_id, segment_index, sequence_no);
```

**Định nghĩa Drift Table (`gps_points_table.dart`):**
```dart
@TableIndex(name: 'uq_gps_patrol_seq', columns: {#patrolId, #sequenceNo}, unique: true)
@TableIndex(name: 'idx_gps_sync_queue', columns: {#syncStatus, #patrolId, #sequenceNo})
@TableIndex(name: 'idx_gps_patrol_seg', columns: {#patrolId, #segmentIndex, #sequenceNo})
class GpsPoints extends Table {
  TextColumn get id => text()();
  TextColumn get patrolId => text()
      .references(PatrolSessions, #id, onDelete: KeyAction.cascade)();
  IntColumn get sequenceNo => integer()
      .check(sequenceNo.isBiggerOrEqualValue(1))();
  IntColumn get segmentIndex => integer()
      .withDefault(const Constant(0))
      .check(segmentIndex.isBiggerOrEqualValue(0))();
  RealColumn get latitude => real()
      .check(latitude.isBetweenValues(-90.0, 90.0))();
  RealColumn get longitude => real()
      .check(longitude.isBetweenValues(-180.0, 180.0))();
  RealColumn get altitude => real().withDefault(const Constant(0.0))();
  RealColumn get accuracy => real()
      .withDefault(const Constant(0.0))
      .check(accuracy.isBiggerOrEqualValue(0.0))();
  RealColumn get speed => real()
      .withDefault(const Constant(0.0))
      .check(speed.isBiggerOrEqualValue(0.0))();
  TextColumn get timestamp => text()();
  TextColumn get syncStatus => text()
      .withDefault(const Constant('pending'))
      .check(syncStatus.isIn(['pending', 'syncing', 'synced', 'failed']))();
  TextColumn get syncedAt => text().nullable()();
  TextColumn get createdAt => text()();

  @override
  Set<Column> get primaryKey => {id};
}
```

---

### Bảng 7: `patrol_photos`
Lưu metadata ảnh hiện trường đã gắn watermark JPEG và ghi thẻ EXIF, cùng trạng thái lưu giữ tệp gốc bền vững trong `Documents/patrol_photos/`. Đảm bảo quy tắc: **Watermark chỉ gồm Vĩ độ/Kinh độ và Ngày/Giờ** (không in tên tuyến/nhãn sự cố), **không tự động xóa ảnh gốc** sau khi đồng bộ thành công.

| Tên cột | Kiểu SQLite | Kiểu Drift / Dart | Ràng buộc (PK/FK/CHECK/NOT NULL/DEFAULT) | Ý nghĩa & Đối chiếu JSON |
|---|---|---|---|---|
| `id` | `TEXT` | `TextColumn` / `String` | `PRIMARY KEY NOT NULL` | UUID v4 sinh tại client, đóng vai trò `client_photo_id` chống trùng lặp. |
| `patrol_id` | `TEXT` | `TextColumn` / `String` | `NOT NULL REFERENCES patrol_sessions(id) ON DELETE CASCADE` | Khóa ngoại trỏ tới `patrol_sessions.id`. |
| `local_file_path` | `TEXT` | `TextColumn` / `String` | `NOT NULL` | Đường dẫn tuyệt đối bền vững: `<appDocDir>/patrol_photos/<patrol_id>/<id>.jpg` (tuyệt đối không lưu ở cache/temp; không tự động xóa). |
| `local_file_deleted` | `INTEGER` | `IntColumn` / `int` | `NOT NULL DEFAULT 0 CHECK (local_file_deleted IN (0, 1))` | `0`: ảnh gốc còn trên máy; chỉ đổi thành `1` khi người dùng xác nhận xóa thủ công trong hộp thoại xác nhận. |
| `file_name` | `TEXT` | `TextColumn` / `String` | `NOT NULL` | Tên tệp ảnh (`<id>.jpg`). Khớp `file_name` trong JSON. |
| `file_size_bytes` | `INTEGER` | `IntColumn` / `int` | `NOT NULL CHECK (file_size_bytes > 0)` | Dung lượng tệp JPEG sau watermark + EXIF (byte). Khớp `file_size_bytes`. |
| `file_sha256` | `TEXT` | `TextColumn` / `String` | `NOT NULL CHECK (length(file_sha256) = 64)` | Mã băm SHA-256 dạng hex (64 ký tự) của tệp JPEG để Server nội bộ đối soát toàn vẹn sau khi tải về từ Supabase/App. Khớp `file_sha256` (và `char_length(file_sha256) = 64` trên PostgreSQL). |
| `remote_storage_path` | `TEXT` | `TextColumn` / `String?` | `NULL` | Đường dẫn lưu trữ sau khi tải lên thành công: `<technician_id>/<patrol_id>/<id>.jpg` (Supabase bucket `patrol-photos` hoặc đường dẫn từ Direct Server). Khớp `remote_storage_path`. |
| `latitude` | `REAL` | `RealColumn` / `double` | `NOT NULL CHECK (latitude >= -90.0 AND latitude <= 90.0)` | Vĩ độ gắn lên watermark & EXIF. Khớp `latitude`. |
| `longitude` | `REAL` | `RealColumn` / `double` | `NOT NULL CHECK (longitude >= -180.0 AND longitude <= 180.0)` | Kinh độ gắn lên watermark & EXIF. Khớp `longitude`. |
| `altitude` | `REAL` | `RealColumn` / `double?` | `NULL` | Độ cao tùy chọn ghi vào EXIF (`GPSAltitude`). Khớp `altitude`. |
| `captured_at` | `TEXT` | `TextColumn` / `String` | `NOT NULL` | Thời điểm bấm máy chụp ảnh (UTC ISO-8601). Khớp `captured_at`. |
| `watermark_text` | `TEXT` | `TextColumn` / `String` | `NOT NULL` | Chuỗi watermark chính xác đã in chìm lên góc ảnh JPEG — **CHỈ** chứa Vĩ độ/Kinh độ và Ngày/Giờ (ví dụ: `"Vĩ độ: 21.028511 | Kinh độ: 105.804817\n29/11/2026 14:46:05"`), **KHÔNG** chứa tên tuyến hay nhãn sự cố. |
| `exif_written` | `INTEGER` | `IntColumn` / `int` | `NOT NULL DEFAULT 1 CHECK (exif_written IN (0, 1))` | Cờ xác nhận đã ghi `GPSLatitude`, `GPSLongitude`, `DateTimeOriginal` vào EXIF (`1` = thành công). Ánh xạ thành `boolean` trong JSON. |
| `note` | `TEXT` | `TextColumn` / `String?` | `NULL` | Ghi chú ngắn do kỹ thuật viên nhập kèm ảnh (lưu metadata & JSON `note`, không in lên ảnh). |
| `sync_status` | `TEXT` | `TextColumn` / `String` | `NOT NULL DEFAULT 'pending' CHECK (sync_status IN ('pending', 'syncing', 'synced', 'failed'))` | Trạng thái đồng bộ ảnh (`'pending'` khi mất mạng hoặc đang bật chế độ Đồng bộ thủ công; `'synced'` hiển thị `"Đã đồng bộ"`). |
| `last_sync_error` | `TEXT` | `TextColumn` / `String?` | `NULL` | Mô tả lỗi gần nhất khi upload ảnh thất bại. |
| `synced_at` | `TEXT` | `TextColumn` / `String?` | `NULL` | Thời điểm ảnh được upload và xác nhận hoàn tất (UTC ISO-8601). |
| `created_at` | `TEXT` | `TextColumn` / `String` | `NOT NULL` | Thời điểm tạo bản ghi ảnh trong SQLite (UTC ISO-8601). |

**Chỉ mục & DDL SQLite 3 (`patrol_photos`):**
```sql
CREATE TABLE IF NOT EXISTS patrol_photos (
    id                  TEXT PRIMARY KEY NOT NULL,
    patrol_id           TEXT NOT NULL
                        REFERENCES patrol_sessions(id) ON DELETE CASCADE,
    local_file_path     TEXT NOT NULL,
    local_file_deleted  INTEGER NOT NULL DEFAULT 0
                        CHECK (local_file_deleted IN (0, 1)),
    file_name           TEXT NOT NULL,
    file_size_bytes     INTEGER NOT NULL
                        CHECK (file_size_bytes > 0),
    file_sha256         TEXT NOT NULL
                        CHECK (length(file_sha256) = 64),
    remote_storage_path TEXT NULL,
    latitude            REAL NOT NULL
                        CHECK (latitude >= -90.0 AND latitude <= 90.0),
    longitude           REAL NOT NULL
                        CHECK (longitude >= -180.0 AND longitude <= 180.0),
    altitude            REAL NULL,
    captured_at         TEXT NOT NULL,
    watermark_text      TEXT NOT NULL,
    exif_written        INTEGER NOT NULL DEFAULT 1
                        CHECK (exif_written IN (0, 1)),
    note                TEXT NULL,
    sync_status         TEXT NOT NULL DEFAULT 'pending'
                        CHECK (sync_status IN ('pending', 'syncing', 'synced', 'failed')),
    last_sync_error     TEXT NULL,
    synced_at           TEXT NULL,
    created_at          TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_photos_patrol_captured
    ON patrol_photos(patrol_id, captured_at);

CREATE INDEX IF NOT EXISTS idx_photos_sync_queue
    ON patrol_photos(sync_status, created_at);

CREATE INDEX IF NOT EXISTS idx_photos_retention
    ON patrol_photos(sync_status, local_file_deleted);
```

**Định nghĩa Drift Table (`patrol_photos_table.dart`):**
```dart
@TableIndex(name: 'idx_photos_patrol_captured', columns: {#patrolId, #capturedAt})
@TableIndex(name: 'idx_photos_sync_queue', columns: {#syncStatus, #createdAt})
@TableIndex(name: 'idx_photos_retention', columns: {#syncStatus, #localFileDeleted})
class PatrolPhotos extends Table {
  TextColumn get id => text()();
  TextColumn get patrolId => text()
      .references(PatrolSessions, #id, onDelete: KeyAction.cascade)();
  TextColumn get localFilePath => text()();
  IntColumn get localFileDeleted => integer()
      .withDefault(const Constant(0))
      .check(localFileDeleted.isIn([0, 1]))();
  TextColumn get fileName => text()();
  IntColumn get fileSizeBytes => integer()
      .check(fileSizeBytes.isBiggerThanValue(0))();
  TextColumn get fileSha256 => text()
      .check(fileSha256.length.equals(64))(); // Khớp CHECK (length(file_sha256) = 64)
  TextColumn get remoteStoragePath => text().nullable()();
  RealColumn get latitude => real()
      .check(latitude.isBetweenValues(-90.0, 90.0))();
  RealColumn get longitude => real()
      .check(longitude.isBetweenValues(-180.0, 180.0))();
  RealColumn get altitude => real().nullable()();
  TextColumn get capturedAt => text()();
  TextColumn get watermarkText => text()();
  IntColumn get exifWritten => integer()
      .withDefault(const Constant(1))
      .check(exifWritten.isIn([0, 1]))();
  TextColumn get note => text().nullable()();
  TextColumn get syncStatus => text()
      .withDefault(const Constant('pending'))
      .check(syncStatus.isIn(['pending', 'syncing', 'synced', 'failed']))();
  TextColumn get lastSyncError => text().nullable()();
  TextColumn get syncedAt => text().nullable()();
  TextColumn get createdAt => text()();

  @override
  Set<Column> get primaryKey => {id};
}
```

---

### Bảng 8: `patrol_reports`
Liên kết **1-1** với `patrol_sessions(id)` (qua ràng buộc `UNIQUE` trên `patrol_id`), lưu ảnh chụp tổng hợp bất biến khi kỹ thuật viên bấm `"Gửi báo cáo tuần tra"` ở Chức năng E (thông tin kỹ thuật viên, quãng đường, thời gian thực hiện, tổng số điểm GPS, tổng số ảnh, ghi chú báo cáo tổng hợp, mã báo cáo trả về từ Server).

| Tên cột | Kiểu SQLite | Kiểu Drift / Dart | Ràng buộc (PK/FK/CHECK/NOT NULL/DEFAULT) | Ý nghĩa & Đối chiếu JSON |
|---|---|---|---|---|
| `id` | `TEXT` | `TextColumn` / `String` | `PRIMARY KEY NOT NULL` | UUID v4 của báo cáo tuần tra. |
| `patrol_id` | `TEXT` | `TextColumn` / `String` | `NOT NULL UNIQUE REFERENCES patrol_sessions(id) ON DELETE CASCADE` | Khóa ngoại duy nhất (quan hệ 1-1) trỏ tới `patrol_sessions.id`. |
| `technician_id` | `TEXT` | `TextColumn` / `String` | `NOT NULL` | UUID kỹ thuật viên thực hiện báo cáo. Khớp `technician_id`. |
| `technician_email` | `TEXT` | `TextColumn` / `String` | `NOT NULL` | Email kỹ thuật viên. Khớp `technician_email`. |
| `technician_name` | `TEXT` | `TextColumn` / `String` | `NOT NULL` | Tên kỹ thuật viên. Khớp `technician_name`. |
| `route_code` | `TEXT` | `TextColumn` / `String` | `NOT NULL` | Mã tuyến / đợt tuần tra. Khớp `route_code`. |
| `patrol_name` | `TEXT` | `TextColumn` / `String` | `NOT NULL` | Tên đợt tuần tra. Khớp `patrol_name`. |
| `initial_note` | `TEXT` | `TextColumn` / `String?` | `NULL` | Ghi chú ban đầu. Khớp `initial_note`. |
| `reference_route_name` | `TEXT` | `TextColumn` / `String?` | `NULL` | Tên tuyến cáp tham chiếu (nếu có). Khớp `reference_route_name`. |
| `started_at` | `TEXT` | `TextColumn` / `String` | `NOT NULL` | Thời điểm bắt đầu (UTC ISO-8601). Khớp `started_at`. |
| `ended_at` | `TEXT` | `TextColumn` / `String` | `NOT NULL` | Thời điểm kết thúc tuần tra (UTC ISO-8601). Khớp `ended_at`. |
| `active_duration_sec` | `INTEGER` | `IntColumn` / `int` | `NOT NULL DEFAULT 0 CHECK (active_duration_sec >= 0)` | Tổng thời gian tuần tra hợp lệ (giây). Khớp `active_duration_sec`. |
| `total_distance_m` | `REAL` | `RealColumn` / `double` | `NOT NULL DEFAULT 0.0 CHECK (total_distance_m >= 0.0)` | Tổng quãng đường (mét). Khớp `total_distance_m`. |
| `gps_point_count` | `INTEGER` | `IntColumn` / `int` | `NOT NULL DEFAULT 0 CHECK (gps_point_count >= 0)` | Tổng số tọa độ GPS đã ghi nhận trong phiên (Server dùng đối chiếu toàn vẹn trước khi thu dọn staging). Khớp `gps_point_count`. |
| `photo_count` | `INTEGER` | `IntColumn` / `int` | `NOT NULL DEFAULT 0 CHECK (photo_count >= 0)` | Tổng số ảnh đã chụp trong phiên (Server dùng đối chiếu toàn vẹn). Khớp `photo_count`. |
| `summary_note` | `TEXT` | `TextColumn` / `String?` | `NULL` | Ghi chú báo cáo tổng hợp do kỹ thuật viên nhập trước khi gửi. Khớp `summary_note`. |
| `submitted_at` | `TEXT` | `TextColumn` / `String` | `NOT NULL` | Thời điểm xác nhận `"Gửi báo cáo tuần tra"` (UTC ISO-8601). Khớp `submitted_at`. |
| `server_report_code` | `TEXT` | `TextColumn` / `String?` | `NULL` | Mã báo cáo do Server nội bộ hoặc Supabase trả về sau khi tiếp nhận (ví dụ `BC-20261129-0042`). |
| `sync_status` | `TEXT` | `TextColumn` / `String` | `NOT NULL DEFAULT 'pending' CHECK (sync_status IN ('pending', 'syncing', 'synced', 'failed'))` | Trạng thái gửi báo cáo tổng hợp (`pending` nếu xác nhận gửi khi mất sóng, tự gửi ngay khi có mạng). |
| `last_sync_error` | `TEXT` | `TextColumn` / `String?` | `NULL` | Thông báo lỗi gửi báo cáo gần nhất (nếu có). |
| `synced_at` | `TEXT` | `TextColumn` / `String?` | `NULL` | Thời điểm Server/Cloud xác nhận đã nhận báo cáo hoàn chỉnh (UTC ISO-8601). |
| `created_at` | `TEXT` | `TextColumn` / `String` | `NOT NULL` | Thời điểm tạo bản ghi báo cáo cục bộ (UTC ISO-8601). |

**Chỉ mục & DDL SQLite 3 (`patrol_reports`):**
```sql
CREATE TABLE IF NOT EXISTS patrol_reports (
    id                   TEXT PRIMARY KEY NOT NULL,
    patrol_id            TEXT NOT NULL UNIQUE
                         REFERENCES patrol_sessions(id) ON DELETE CASCADE,
    technician_id        TEXT NOT NULL,
    technician_email     TEXT NOT NULL,
    technician_name      TEXT NOT NULL,
    route_code           TEXT NOT NULL,
    patrol_name          TEXT NOT NULL,
    initial_note         TEXT NULL,
    reference_route_name TEXT NULL,
    started_at           TEXT NOT NULL,
    ended_at             TEXT NOT NULL,
    active_duration_sec  INTEGER NOT NULL DEFAULT 0
                         CHECK (active_duration_sec >= 0),
    total_distance_m     REAL NOT NULL DEFAULT 0.0
                         CHECK (total_distance_m >= 0.0),
    gps_point_count      INTEGER NOT NULL DEFAULT 0
                         CHECK (gps_point_count >= 0),
    photo_count          INTEGER NOT NULL DEFAULT 0
                         CHECK (photo_count >= 0),
    summary_note         TEXT NULL,
    submitted_at         TEXT NOT NULL,
    server_report_code   TEXT NULL,
    sync_status          TEXT NOT NULL DEFAULT 'pending'
                         CHECK (sync_status IN ('pending', 'syncing', 'synced', 'failed')),
    last_sync_error      TEXT NULL,
    synced_at            TEXT NULL,
    created_at           TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_reports_sync_queue
    ON patrol_reports(sync_status, submitted_at);

CREATE INDEX IF NOT EXISTS idx_reports_tech_submitted
    ON patrol_reports(technician_id, submitted_at DESC);
```

**Định nghĩa Drift Table (`patrol_reports_table.dart`):**
```dart
@TableIndex(name: 'idx_reports_sync_queue', columns: {#syncStatus, #submittedAt})
@TableIndex(name: 'idx_reports_tech_submitted', columns: {#technicianId, #submittedAt})
class PatrolReports extends Table {
  TextColumn get id => text()();
  TextColumn get patrolId => text()
      .unique()
      .references(PatrolSessions, #id, onDelete: KeyAction.cascade)();
  TextColumn get technicianId => text()();
  TextColumn get technicianEmail => text()();
  TextColumn get technicianName => text()();
  TextColumn get routeCode => text()();
  TextColumn get patrolName => text()();
  TextColumn get initialNote => text().nullable()();
  TextColumn get referenceRouteName => text().nullable()();
  TextColumn get startedAt => text()();
  TextColumn get endedAt => text()();
  IntColumn get activeDurationSec => integer()
      .withDefault(const Constant(0))
      .check(activeDurationSec.isBiggerOrEqualValue(0))();
  RealColumn get totalDistanceM => real()
      .withDefault(const Constant(0.0))
      .check(totalDistanceM.isBiggerOrEqualValue(0.0))();
  IntColumn get gpsPointCount => integer()
      .withDefault(const Constant(0))
      .check(gpsPointCount.isBiggerOrEqualValue(0))();
  IntColumn get photoCount => integer()
      .withDefault(const Constant(0))
      .check(photoCount.isBiggerOrEqualValue(0))();
  TextColumn get summaryNote => text().nullable()();
  TextColumn get submittedAt => text()();
  TextColumn get serverReportCode => text().nullable()();
  TextColumn get syncStatus => text()
      .withDefault(const Constant('pending'))
      .check(syncStatus.isIn(['pending', 'syncing', 'synced', 'failed']))();
  TextColumn get lastSyncError => text().nullable()();
  TextColumn get syncedAt => text().nullable()();
  TextColumn get createdAt => text()();

  @override
  Set<Column> get primaryKey => {id};
}
```

---

### Bảng 9: `sync_outbox`
Hàng đợi điều phối thứ tự đồng bộ (`patrol_start` -> `gps_batch` -> `photo` -> `patrol_complete`) và lịch thử lại theo exponential backoff (`retry_count`, `next_retry_at`). Đảm bảo `patrol_sessions` luôn được tạo trên Supabase / Server trước khi đẩy `gps_points` và `patrol_photos`, và chỉ đánh dấu `completed` (kích hoạt Webhook) sau khi toàn bộ GPS & ảnh của phiên đã đồng bộ xong.

| Tên cột | Kiểu SQLite | Kiểu Drift / Dart | Ràng buộc (PK/FK/CHECK/NOT NULL/DEFAULT) | Ý nghĩa & Đối chiếu JSON |
|---|---|---|---|---|
| `id` | `TEXT` | `TextColumn` / `String` | `PRIMARY KEY NOT NULL` | UUID v4 của tác vụ đồng bộ trong hàng đợi. |
| `entity_type` | `TEXT` | `TextColumn` / `String` | `NOT NULL CHECK (entity_type IN ('patrol_start', 'gps_batch', 'photo', 'patrol_complete'))` | Loại tác vụ cần thực thi theo thứ tự phụ thuộc. |
| `entity_id` | `TEXT` | `TextColumn` / `String` | `NOT NULL` | ID đối tượng đích (`patrol_id`, `photo_id`, hoặc `report_id`). |
| `patrol_id` | `TEXT` | `TextColumn` / `String` | `NOT NULL REFERENCES patrol_sessions(id) ON DELETE CASCADE` | Khóa ngoại gắn tác vụ với phiên tuần tra; cho phép kiểm tra mọi tác vụ tồn đọng trước khi chuyển `status = 'completed'`. |
| `retry_count` | `INTEGER` | `IntColumn` / `int` | `NOT NULL DEFAULT 0 CHECK (retry_count >= 0)` | Số lần đã thử đồng bộ thất bại để tính thời gian chờ lũy thừa (backoff). |
| `next_retry_at` | `TEXT` | `TextColumn` / `String?` | `NULL` | Thời điểm sớm nhất được phép thử lại (UTC ISO-8601); `NULL` nghĩa là thực thi ngay lập tức. |
| `status` | `TEXT` | `TextColumn` / `String` | `NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'in_progress', 'done', 'failed'))` | Trạng thái tác vụ trong hàng đợi outbox. |
| `last_error` | `TEXT` | `TextColumn` / `String?` | `NULL` | Thông báo lỗi HTTP/Supabase của lần thử gần nhất. |
| `created_at` | `TEXT` | `TextColumn` / `String` | `NOT NULL` | Thời điểm đưa tác vụ vào hàng đợi (UTC ISO-8601). |
| `updated_at` | `TEXT` | `TextColumn` / `String` | `NOT NULL` | Thời điểm cập nhật trạng thái outbox gần nhất (UTC ISO-8601). |

**Chỉ mục & DDL SQLite 3 (`sync_outbox`):**
```sql
CREATE TABLE IF NOT EXISTS sync_outbox (
    id            TEXT PRIMARY KEY NOT NULL,
    entity_type   TEXT NOT NULL
                  CHECK (entity_type IN ('patrol_start', 'gps_batch', 'photo', 'patrol_complete')),
    entity_id     TEXT NOT NULL,
    patrol_id     TEXT NOT NULL
                  REFERENCES patrol_sessions(id) ON DELETE CASCADE,
    retry_count   INTEGER NOT NULL DEFAULT 0
                  CHECK (retry_count >= 0),
    next_retry_at TEXT NULL,
    status        TEXT NOT NULL DEFAULT 'pending'
                  CHECK (status IN ('pending', 'in_progress', 'done', 'failed')),
    last_error    TEXT NULL,
    created_at    TEXT NOT NULL,
    updated_at    TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_outbox_dispatch
    ON sync_outbox(status, next_retry_at, created_at);

CREATE INDEX IF NOT EXISTS idx_outbox_patrol
    ON sync_outbox(patrol_id, entity_type, status);
```

**Định nghĩa Drift Table (`sync_outbox_table.dart`):**
```dart
@TableIndex(name: 'idx_outbox_dispatch', columns: {#status, #nextRetryAt, #createdAt})
@TableIndex(name: 'idx_outbox_patrol', columns: {#patrolId, #entityType, #status})
class SyncOutbox extends Table {
  TextColumn get id => text()();
  TextColumn get entityType => text()
      .check(entityType.isIn(['patrol_start', 'gps_batch', 'photo', 'patrol_complete']))();
  TextColumn get entityId => text()();
  TextColumn get patrolId => text()
      .references(PatrolSessions, #id, onDelete: KeyAction.cascade)();
  IntColumn get retryCount => integer()
      .withDefault(const Constant(0))
      .check(retryCount.isBiggerOrEqualValue(0))();
  TextColumn get nextRetryAt => text().nullable()();
  TextColumn get status => text()
      .withDefault(const Constant('pending'))
      .check(status.isIn(['pending', 'in_progress', 'done', 'failed']))();
  TextColumn get lastError => text().nullable()();
  TextColumn get createdAt => text()();
  TextColumn get updatedAt => text()();

  @override
  Set<Column> get primaryKey => {id};
}
```

### Bảng đối chiếu nhất quán 1-1 giữa SQLite, Supabase Staging & Direct REST API

| Bảng / Nhóm trường | SQLite (SSOT) | Supabase Staging (`public.*`) | `DirectServerSyncAdapter` (JSON) | Ghi chú ánh xạ (`SyncPayloadMapper`) |
|---|---|---|---|---|
| **Định danh KTV** | `technician_id`, `technician_email`, `technician_name` | `technician_id`, `technician_email`, `technician_name` | `technician_id`, `technician_email`, `technician_name` | Khớp 1-1 tuyệt đối trên mọi bảng & payload. |
| **Phiên tuần tra** | `patrol_sessions.id`, `route_code`, `patrol_name`, `initial_note`, `reference_route_name`, `status`, `gps_interval_sec`, `gps_distance_filter_m`, `started_at`, `ended_at`, `active_duration_sec`, `total_distance_m`, `summary_note`, `submitted_at` | `public.patrol_sessions` (cùng tên 100%) | `PUT /patrols/{patrol_id}` & `POST /patrols/{patrol_id}/submit` | **Kẹp trạng thái ở Bước 1 (`SyncCoordinator` / `upsertPatrolSession`):** local `'active' \| 'ended_local' \| 'completed'` BẮT BUỘC phải kẹp thành `'in_progress'` (và `'paused'` → `'paused'`). **CHỈ Bước 4** (`submitCompletedReport`, sau khi toàn bộ `gps_points` & `patrol_photos` đã `'synced'`) mới được đặt remote `status = 'completed'` để kích hoạt Webhook. |
| **Điểm GPS** | `gps_points`: `id`, `patrol_id`, `sequence_no`, `segment_index`, `latitude`, `longitude`, `altitude`, `accuracy`, `speed`, `timestamp` | `public.gps_points` (cùng tên 100%) | `POST /patrols/{patrol_id}/gps-batch` (cùng tên 100%) | `gps_points.id` = `client_point_id`; `gps_points.timestamp` khớp 1-1 không cần đổi tên cột. |
| **Ảnh hiện trường** | `patrol_photos`: `id`, `patrol_id`, `file_name`, `file_size_bytes`, `file_sha256`, `remote_storage_path`, `latitude`, `longitude`, `altitude`, `captured_at`, `watermark_text`, `exif_written`, `note` | `public.patrol_photos` (cùng tên 100%) + bucket `patrol-photos` | `POST /patrols/{patrol_id}/photos` (cùng tên 100%) | `exif_written`: `0\|1` (SQLite) ↔ `boolean` (PG/JSON). `remote_storage_path`: `<technician_id>/<patrol_id>/<id>.jpg`. |
| **Báo cáo tổng hợp** | `patrol_reports`: `id`, `patrol_id`, `gps_point_count`, `photo_count`, `summary_note`, `submitted_at`, `server_report_code` | `public.patrol_reports` + cập nhật tổng hợp trên `public.patrol_sessions` | `POST /patrols/{patrol_id}/submit` | `patrol_reports` bảo đảm 1-1 với `patrol_sessions` qua `UNIQUE(patrol_id)`. |

---

## 4. Truy vấn đồng thời giữa Main UI Isolate và Background GPS Isolate (`DriftIsolate` + WAL)

### 4.1 Kiến trúc kết nối `DriftIsolate` / `SendPort` với `flutter_foreground_task`

Khi kỹ thuật viên khóa màn hình hoặc đưa ứng dụng xuống nền, `flutter_foreground_task` (`^11.0.2`) khởi chạy một **Background Dart Isolate** độc lập để lắng nghe `geolocator` (`^14.1.2`). Nếu Main UI Isolate và Background GPS Isolate cùng mở hai đối tượng `NativeDatabase` riêng rẽ trực tiếp vào cùng một tệp `.sqlite`, mỗi isolate sẽ giữ một kết nối độc lập — không chia sẻ bộ nhớ đệm thông báo bảng của `drift`, dẫn đến giao diện **không tự cập nhật `.watch()`** và tăng nguy cơ tranh chấp khóa ghi.

```text
+-----------------------------------+       +----------------------------------------+
|         Main UI Isolate           |       |    Background GPS Isolate              |
|  (Riverpod + Drift AppDatabase)   |       |    (flutter_foreground_task handler)    |
+-----------------+-----------------+       +-------------------+--------------------+
                  |                                             |
                  |  Stream .watch()                            |  SendPort (qua IsolateNameServer)
                  |  & Ghi ảnh / Báo cáo                        |  Gửi lệnh ghi batch GPS
                  v                                             v
+------------------------------------------------------------------------------------+
|                       Dedicated Drift Background Isolate                           |
|             (DriftIsolate.spawn + NativeDatabase + PRAGMA journal_mode=WAL)        |
|                                                                                    |
|   - Hàng đợi ghi tuần tự (Single writer executor) -> Loại bỏ hoàn toàn SQLITE_BUSY |
|   - Phát thông báo thay đổi bảng (TableUpdate) về TẤT CẢ client đang kết nối       |
|   - Main UI Isolate tự động kích hoạt .watch() ngay khi GPS Isolate vừa ghi điểm!   |
+------------------------------------------------------------------------------------+
                                         |
                                         v
                         [ fiber_patrol.sqlite + -wal + -shm ]
```

**Cơ chế thiết lập kết nối an toàn & Gia cố khôi phục `SendPort` chết / `db_path`:**
1. **Khởi tạo `DriftIsolate` duy nhất & Lưu bền `db_path`:** Khi `bootstrap.dart` chạy ở Main Isolate (hoặc trước khi mở phiên tuần tra), giải quyết đường dẫn tuyệt đối `dbPath = p.join((await getApplicationDocumentsDirectory()).path, 'fiber_patrol.sqlite')` và khởi tạo `DriftIsolate.spawn(...)` với các `PRAGMA` chuẩn (`journal_mode = WAL`, `foreign_keys = ON`, `busy_timeout = 5000`). Ngay khi bắt đầu phiên tuần tra (trước khi `FlutterForegroundTask.startService`), **bắt buộc lưu `dbPath`** qua `await FlutterForegroundTask.saveData(key: 'db_path', value: dbPath);` để Background GPS Isolate luôn có đường dẫn DB hợp lệ mà không phụ thuộc UI Isolate.
2. **Đăng ký `SendPort` qua `IsolateNameServer`:** Đăng ký `driftIsolate.connectPort` dưới tên định danh cố định `'fiber_patrol_db_port'`.
3. **Background GPS Isolate kết nối an toàn với Timeout ngắn (`1s`):** Trong `TaskHandler.onStart()` của `flutter_foreground_task`:
   - Gọi `DartPluginRegistrant.ensureInitialized();` ở dòng đầu tiên để bảo đảm các plugin nền tảng (như `path_provider`, `flutter_foreground_task`) hoạt động trong Background Isolate.
   - Đọc `final savedDbPath = await FlutterForegroundTask.getData<String>(key: 'db_path');` (nếu `null`, fallback sau khi đã `ensureInitialized()` sang `getApplicationDocumentsDirectory()`).
   - Tra cứu `final port = IsolateNameServer.lookupPortByName('fiber_patrol_db_port');`. Nếu `port != null`, gọi `await DriftIsolate.fromConnectPort(port).connect().timeout(const Duration(seconds: 1))` trong khối `try/catch` để lấy `DatabaseConnection` dùng chung `AppDatabase`.
4. **Dọn `SendPort` chết & Mở kết nối dự phòng khi OS giết UI Isolate:** Khi Android OS giải phóng UI Isolate mà không kịp hủy đăng ký port, `lookupPortByName('fiber_patrol_db_port')` có thể trả về một **`SendPort` đã chết (stale port)** khiến `.connect()` bị treo vô hạn nếu không có timeout. Do đó, bất cứ khi nào `port == null`, hết thời gian chờ `1s` (`TimeoutException`), hoặc `.connect()` ném ngoại lệ:
   - Gọi ngay `IsolateNameServer.removePortNameMapping('fiber_patrol_db_port');` để xóa ánh xạ hỏng.
   - Khởi tạo lại `DriftIsolate.spawn(...)` (hoặc mở kết nối `NativeDatabase` dự phòng) trỏ thẳng vào `savedDbPath` với đầy đủ `PRAGMA` chuẩn, rồi đăng ký lại port mới vào `'fiber_patrol_db_port'`.
   - Ngược lại, khi người dùng mở lại app trong lúc Foreground Service vẫn sống, Main UI Isolate cũng áp dụng timeout `1s` khi tra cứu `'fiber_patrol_db_port'` và chỉ tái sử dụng khi kết nối thành công (dọn mapping hỏng trước khi spawn lại nếu thất bại).

### 4.2 Xử lý xung đột khóa ghi & Hiệu năng Batch Insert

- **Một trình thực thi ghi duy nhất qua `DriftIsolate` + chế độ WAL:** Mọi thao tác `INSERT`/`UPDATE` từ cả UI Isolate (lưu ảnh, đổi cài đặt, cập nhật `sync_status`) và GPS Isolate đều được tuần tự hóa qua `DriftIsolate` (kèm cơ chế tự phục hồi `SendPort` chết + `db_path` ở Mục 4.1), kết hợp `PRAGMA journal_mode = WAL` và `PRAGMA busy_timeout = 5000`, triệt tiêu hoàn toàn xung đột `SQLITE_BUSY` hay tình trạng ngưng ghi GPS khi UI bị OS kill.
- **Chiến lược ghi điểm GPS tối ưu pin & I/O:**
  1. Trong mỗi lần bộ lọc kép `10s || 15m` (`GpsDualTriggerFilter`) chấp nhận một điểm mới, Background GPS Isolate thực hiện một giao dịch ngắn (`db.transaction(...)`):
     - `INSERT INTO gps_points (...) VALUES (...)` với `sync_status = 'pending'`.
     - `UPDATE patrol_sessions SET total_distance_m = total_distance_m + :deltaM, active_duration_sec = :elapsedSec, updated_at = :now WHERE id = :patrolId`.
  2. Nếu vì lý do cấu hình chu kỳ thấp hơn (ví dụ 1–2 giây trong kiểm thử), hỗ trợ gom bộ đệm RAM tối đa 5 giây hoặc 5 điểm trước khi gọi `batch((b) => b.insertAll(gpsPoints, companions))`, nhưng mặc định `10s || 15m` ghi ngay từng điểm trong transaction đơn để **không mất quá 1 điểm** ngay cả khi thiết bị sập nguồn đột ngột.

### 4.3 Chu trình chuyển đổi trạng thái đồng bộ (`sync_status`)

Cả `gps_points`, `patrol_photos`, `patrol_sessions`, và `patrol_reports` dùng chung máy trạng thái đồng bộ nhất quán:

```text
  [Ghi nhận ngoại tuyến / Chế độ Thủ công]
                    |
                    v
               'pending'  <----------------------------------+
                    |                                        |
                    | (SyncCoordinator khóa lô để gửi)       | (Khôi phục sau Crash
                    v                                        |  hoặc Retry đến hạn)
               'syncing'                                     |
                 /     \                                     |
    (Thành công)/       \(Lỗi mạng / 4xx / 5xx)              |
               v         v                                   |
           'synced'   'failed' ------------------------------+
```

- **Quy tắc chống gửi trùng (Concurrent Flush Guard):** Trước khi gọi API (`pushGpsPointsBatch` hoặc `uploadPhoto`), `SyncCoordinator` chạy một SQLite transaction cục bộ chọn tối đa 100 điểm `sync_status = 'pending'` và chuyển ngay sang `'syncing'` rồi mới thực hiện lời gọi mạng. Nhờ vậy, nếu sự kiện mạng `connectivity_plus` bắn nhiều lần liên tiếp, hai luồng đồng bộ sẽ không bao giờ bốc cùng một lô điểm.
- **Idempotency ở đầu nhận:** Dù có sự cố ngắt mạng giữa lúc Server đã nhận nhưng App chưa kịp ghi `'synced'`, khi app reset `'syncing' -> 'pending'` và gửi lại, UUID v4 (`gps_points.id`, `patrol_photos.id`) giúp Supabase (`ON CONFLICT (id) DO NOTHING`) và `DirectServerSyncAdapter` bỏ qua bản ghi trùng an toàn.

---

## 5. Chiến lược Migration (`MigrationStrategy`), Chính sách Lưu giữ & Xóa Thủ công, và Khôi phục sau Crash

### 5.1 Chiến lược nâng cấp lược đồ (`schemaVersion = 1`)

```dart
@override
int get schemaVersion => 1;

@override
MigrationStrategy get migration => MigrationStrategy(
  onCreate: (Migrator m) async {
    await m.createAll();
    // Khởi tạo sẵn 1 dòng mặc định cho app_settings (id = 1)
    await customStatement('''
      INSERT OR IGNORE INTO app_settings (
        id, sync_adapter_mode, gps_interval_sec, gps_distance_filter_m,
        photo_sync_mode, updated_at
      ) VALUES (1, 'supabase_staging', 10, 15.0, 'auto', strftime('%Y-%m-%dT%H:%M:%fZ', 'now'));
    ''');
  },
  onUpgrade: stepByStep(
    // Ví dụ chuẩn bị cho tương lai khi nâng lên v2:
    // from1To2: (m, schema) async { ... }
  ),
  beforeOpen: (OpeningDetails details) async {
    await customStatement('PRAGMA foreign_keys = ON;');
    await customStatement('PRAGMA journal_mode = WAL;');
    await customStatement('PRAGMA synchronous = NORMAL;');
    await customStatement('PRAGMA busy_timeout = 5000;');
    await customStatement('PRAGMA temp_store = MEMORY;');
  },
);
```

**Nguyên tắc an toàn dữ liệu hiện trường khi Migration:**
1. **Tuyệt đối không dùng chiến lược xóa và tạo lại bảng (`destructive fallback`)** ở bản phát hành thực địa, vì kỹ thuật viên có thể đang chứa hàng trăm tọa độ GPS và ảnh chụp chưa đồng bộ.
2. Mọi nâng cấp từ `schemaVersion = 1` lên `2, 3...` bắt buộc dùng `stepByStep` của Drift kết hợp kiểm thử tự động `SchemaVerifier` (`drift_dev`) trên dữ liệu mẫu có sẵn bản ghi `sync_status = 'pending'`.
3. Trước khi chạy `onUpgrade` qua ngưỡng version lớn, sao lưu tệp `fiber_patrol.sqlite` sang `<appDocDir>/db_backup_v<old>.sqlite` (và xóa backup sau khi nâng cấp thành công).

### 5.2 Chính sách Lưu giữ & Xóa Thủ công Ảnh gốc (Không tự động xóa)

1. **Vị trí lưu giữ bền vững:** Ảnh sau khi gắn watermark GPS/Ngày-Giờ và ghi thẻ EXIF được lưu tại:
   `<getApplicationDocumentsDirectory()>/patrol_photos/<patrol_id>/<photo_id>.jpg`
   Tuyệt đối không lưu trong `getTemporaryDirectory()` hay `getApplicationCacheDirectory()` để tránh hệ điều hành iOS/Android tự động dọn dẹp khi đầy bộ nhớ.
2. **Không tự động xóa sau khi đồng bộ:** Khi `uploadPhoto` thành công, DAO chỉ cập nhật:
   - `sync_status = 'synced'`
   - `remote_storage_path = '<technician_id>/<patrol_id>/<id>.jpg'`
   - `synced_at = <UTC_ISO_8601>`
   - Giữ nguyên `local_file_deleted = 0` và **không gọi `File.delete()`**. Giao diện hiển thị nhãn `"Đã đồng bộ"`.
3. **Quy trình xóa thủ công khi kỹ thuật viên cần giải phóng dung lượng:**
   - Người dùng chọn các ảnh (khuyến nghị lọc ảnh `sync_status = 'synced'` và cảnh báo mạnh nếu chọn nhầm ảnh chưa đồng bộ) rồi bấm `"Xóa ảnh đã chọn khỏi máy"` và xác nhận hộp thoại tiếng Việt.
   - Ứng dụng xóa tệp JPEG vật lý tại `local_file_path`, sau đó cập nhật `patrol_photos.local_file_deleted = 1` (KHÔNG xóa dòng `patrol_photos` khỏi SQLite) để lịch sử báo cáo vẫn giữ đầy đủ thông tin metadata (`latitude`, `longitude`, `captured_at`, `note`, `remote_storage_path`, `"Đã đồng bộ"`).

### 5.3 Cơ chế khôi phục sau khi hệ điều hành Kill App / Crash giữa chừng

Khi app khởi động lại (`bootstrap.dart`), trước khi điều hướng người dùng vào màn hình chính, `PatrolRecoveryService` thực hiện 3 bước tự phục hồi trên SQLite:

1. **Giải phóng các bản ghi bị kẹt ở trạng thái `'syncing'` / `'in_progress'`:**
   - Nếu app bị tắt đột ngột ngay lúc đang gửi dữ liệu mạng, các bản ghi đang mang `sync_status = 'syncing'` sẽ bị treo vĩnh viễn nếu không đặt lại:
   ```sql
   UPDATE gps_points     SET sync_status = 'pending' WHERE sync_status = 'syncing';
   UPDATE patrol_photos  SET sync_status = 'pending' WHERE sync_status = 'syncing';
   UPDATE patrol_reports SET sync_status = 'pending' WHERE sync_status = 'syncing';
   UPDATE patrol_sessions SET sync_status = 'pending' WHERE sync_status = 'syncing';
   UPDATE sync_outbox    SET status = 'pending', updated_at = :now WHERE status = 'in_progress';
   ```
2. **Phát hiện phiên tuần tra đang dang dở (`status IN ('active', 'paused')`):**
   ```sql
   SELECT * FROM patrol_sessions
   WHERE status IN ('active', 'paused')
   ORDER BY started_at DESC
   LIMIT 1;
   ```
   - Nếu tìm thấy phiên `active` hoặc `paused`:
     - Truy vấn điểm GPS cuối cùng (`SELECT COALESCE(MAX(sequence_no), 0) AS last_seq, COALESCE(MAX(segment_index), 0) AS last_seg FROM gps_points WHERE patrol_id = :patrolId`) để nối tiếp `sequence_no` chính xác, không bị trùng `uq_gps_patrol_seq`.
     - Nếu `status = 'active'`: **kiểm tra `final isRunning = await FlutterForegroundTask.isRunningService;` trước khi thay đổi đoạn hành trình:**
       - Nếu `isRunning == true` (OS chỉ thu hồi Flutter UI Engine nhưng dịch vụ GPS Foreground Service vẫn chạy liên tục ở nền): **giữ nguyên `current_segment_index` hiện tại** và kết nối lại UI vào luồng GPS/Drift đang hoạt động để không tách đoạn lộ trình một cách giả tạo.
       - Nếu `isRunning == false` (dịch vụ GPS nền thực sự đã bị tắt/kill do hết pin, tắt máy hoặc OS ép dừng): tăng `current_segment_index = current_segment_index + 1` khi khởi động lại GPS để không vẽ đường thẳng nối giữa vị trí lúc tắt nguồn và vị trí lúc mở lại máy; tính lại `active_duration_sec` an toàn dựa trên mốc điểm GPS cuối trước khi sập nguồn.
     - Điều hướng thẳng kỹ thuật viên vào màn hình `/patrol/active` kèm thông báo tiếng Việt: `"Đã khôi phục phiên tuần tra chưa kết thúc"`.
3. **Kiểm tra phiên đã kết thúc nhưng chưa gửi báo cáo (`status = 'ended_local'`):**
   - Nhắc người dùng hoàn tất màn hình Tổng hợp & `"Gửi báo cáo tuần tra"` để không bỏ sót bàn giao.

### 5.4 Các truy vấn mẫu trọng yếu

#### Mẫu 1: Lấy hàng đợi GPS `sync_status = 'pending'` theo batch 100 điểm & khóa lô gửi
```sql
-- 1) Chọn tối đa 100 điểm chờ đồng bộ theo đúng thứ tự phiên và sequence_no
SELECT id, patrol_id, sequence_no, segment_index,
       latitude, longitude, altitude, accuracy, speed, timestamp
FROM gps_points
WHERE patrol_id = :patrol_id
  AND sync_status IN ('pending', 'failed')
ORDER BY sequence_no ASC
LIMIT 100;

-- 2) Trong transaction: đánh dấu lô đang gửi để tránh worker khác bốc trùng
UPDATE gps_points
SET sync_status = 'syncing'
WHERE id IN (:batch_ids);

-- 3a) Khi Server / Supabase xác nhận thành công (upsert idempotent):
UPDATE gps_points
SET sync_status = 'synced',
    synced_at   = :utc_now
WHERE id IN (:batch_ids);

-- 3b) Khi lỗi mạng / server (chỉ áp dụng cho lô thất bại):
UPDATE gps_points
SET sync_status = 'failed'
WHERE id IN (:batch_ids);
```

#### Mẫu 2: Đếm số ảnh chờ đồng bộ (`Đồng bộ thủ công`) & lấy danh sách tải lên
```sql
-- Đếm số ảnh chờ cho badge "X ảnh chờ đồng bộ" (reactive stream trong Drift)
SELECT COUNT(*) AS pending_photo_count
FROM patrol_photos
WHERE patrol_id = :patrol_id
  AND sync_status IN ('pending', 'failed')
  AND local_file_deleted = 0;

-- Lấy danh sách ảnh cần upload theo thứ tự chụp khi bấm "Đồng bộ ảnh ngay"
SELECT id, patrol_id, local_file_path, file_name, file_size_bytes, file_sha256,
       latitude, longitude, altitude, captured_at, watermark_text, exif_written, note
FROM patrol_photos
WHERE patrol_id = :patrol_id
  AND sync_status IN ('pending', 'failed')
  AND local_file_deleted = 0
ORDER BY captured_at ASC;
```

#### Mẫu 3: Xóa thủ công ảnh gốc khỏi máy mà vẫn bảo toàn tính nhất quán trạng thái
```sql
-- Bước 1 (tầng Dart): Kiểm tra ảnh đã synced và hiển thị hộp thoại xác nhận tiếng Việt
-- Bước 2 (tầng File I/O): Xóa tệp JPEG tại local_file_path trên đĩa
-- Bước 3 (tầng SQLite): CHỈ đánh dấu local_file_deleted = 1, tuyệt đối giữ nguyên dòng & sync_status = 'synced'
UPDATE patrol_photos
SET local_file_deleted = 1
WHERE id IN (:selected_photo_ids)
  AND sync_status = 'synced';
```

#### Mẫu 4: Khởi tạo ảnh chụp báo cáo tổng hợp 1-1 (`patrol_reports`) khi bấm `"Gửi báo cáo tuần tra"`
```sql
INSERT INTO patrol_reports (
    id, patrol_id, technician_id, technician_email, technician_name,
    route_code, patrol_name, initial_note, reference_route_name,
    started_at, ended_at, active_duration_sec, total_distance_m,
    gps_point_count, photo_count, summary_note, submitted_at,
    server_report_code, sync_status, last_sync_error, synced_at, created_at
)
SELECT
    :report_id,
    ps.id,
    ps.technician_id,
    ps.technician_email,
    ps.technician_name,
    ps.route_code,
    ps.patrol_name,
    ps.initial_note,
    ps.reference_route_name,
    ps.started_at,
    COALESCE(ps.ended_at, :utc_now),
    ps.active_duration_sec,
    ps.total_distance_m,
    (SELECT COUNT(*) FROM gps_points gp WHERE gp.patrol_id = ps.id),
    (SELECT COUNT(*) FROM patrol_photos pp WHERE pp.patrol_id = ps.id),
    :summary_note,
    :utc_now,
    NULL,
    'pending',
    NULL,
    NULL,
    :utc_now
FROM patrol_sessions ps
WHERE ps.id = :patrol_id
ON CONFLICT(patrol_id) DO UPDATE SET
    summary_note = excluded.summary_note,
    submitted_at = excluded.submitted_at,
    gps_point_count = excluded.gps_point_count,
    photo_count = excluded.photo_count;
```
