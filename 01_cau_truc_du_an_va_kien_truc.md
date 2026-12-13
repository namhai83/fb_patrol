# Tài liệu 1: Cấu trúc Thư mục Dự án & Kiến trúc Tổng thể — **FiberPatrol (Tuần tra cáp quang)**

**Phiên bản tài liệu:** 1.0 (Thiết kế phục vụ duyệt trước khi triển khai mã nguồn)  
**Nền tảng mục tiêu:** Flutter `3.44.2` (stable) / Dart `3.12.2` — Đa nền tảng Android & iOS  
**Ngôn ngữ ứng dụng:** 100% Tiếng Việt (giao diện, thông báo chạy ngầm, hộp thoại, chuỗi quyền hệ thống)  
**Mô hình vận hành:** Offline-First với SQLite làm Nguồn Dữ liệu Gốc (Single Source of Truth — SSOT)

---

## 1. Tổng quan Kiến trúc & Quyết định Lựa chọn Công nghệ

### 1.1 Mô hình Kiến trúc: Clean Architecture kết hợp Hybrid Feature-First + `core/`

Ứng dụng **FiberPatrol** được tổ chức theo **Clean Architecture (4 tầng: Presentation / Application / Domain / Data)** kết hợp với cấu trúc thư mục **Hybrid Feature-First + `core/`**:
- **`core/`**: Chứa hạ tầng dùng chung xuyên suốt toàn ứng dụng (cơ sở dữ liệu Drift SQLite, bộ đệm bảo mật, theo dõi mạng, theme tương phản cao ngoài trời, và toàn bộ hệ thống đồng bộ linh hoạt `core/sync/`).
- **`features/`**: Phân tách theo từng miền nghiệp vụ độc lập (`auth`, `route_reference`, `patrol`, `map`, `camera`, `report`, `settings`). Mỗi feature tự đóng gói `domain/`, `data/`, `presentation/` (và `application/` khi có điều phối phức tạp) để dễ chia cho 5 nhóm chuyên trách phát triển song song mà không xung đột mã nguồn.
- **`routing/`**: Điều hướng tập trung (`app_router.dart`) bảo vệ luồng phiên ngoại tuyến và chuyển màn hình an toàn khi đang ghi nhận GPS.

```mermaid
flowchart TB
    subgraph Presentation["Tầng Presentation (UI & Riverpod Notifiers)"]
        Screens["8 Màn hình Tiếng Việt\n(Login, Home, Active Patrol, Camera,\nPhoto Manager, Summary, History, Settings)"]
        Providers["@riverpod Notifiers / StreamProviders\n(ProviderScope: retry = null)"]
    end

    subgraph Application["Tầng Application (Điều phối Đa tầng)"]
        SyncCoord["SyncCoordinator\n(Thứ tự Outbox + Connectivity Flush)"]
        FGHandler["PatrolForegroundTaskHandler\n(Dual-Trigger 10s || 15m + Isolate Bridge)"]
    end

    subgraph Domain["Tầng Domain (Thuần Dart — Không phụ thuộc Flutter/Plugin)"]
        Entities["Entities & Value Objects\n(Technician, ReferenceRoute, PatrolSession,\nGpsPoint, PatrolPhoto, PatrolReport)"]
        Interfaces["Repository & Service Contracts\n(ISyncRepository, IAuthRepository,\nIPatrolRepository, IPhotoRepository,\nIRouteReferenceRepository)"]
        PureLogic["UseCases & Pure Services\n(GpsDualTriggerFilter, Haversine GeoMath,\nBuildPatrolSummaryUseCase)"]
    end

    subgraph Data["Tầng Data (SSOT & Adapter Ngoài)"]
        DriftDB["Drift SQLite SSOT (9 bảng, WAL Mode)\n+ DriftIsolate cho Background GPS"]
        SecStore["flutter_secure_storage\n(JWT, Refresh Token, Direct Bearer Token)"]
        Parsers["Isolate Route Parsers\n(.kml / .geojson / .csv)"]
        MediaPipe["Camera + Watermark Isolate + EXIF\n+ Local Persistent Storage"]
        Adapters["ISyncRepository Adapters\n1. SupabaseStagingSyncAdapter (Mặc định)\n2. DirectServerSyncAdapter (Dự phòng)"]
    end

    Screens --> Providers
    Providers --> Application
    Providers --> Interfaces
    Application --> Interfaces
    Application --> DriftDB
    Data -. implements .-> Interfaces
    Adapters --> DriftDB
    Parsers --> DriftDB
    MediaPipe --> DriftDB
```

### 1.2 Quy tắc Phụ thuộc giữa các Tầng (Dependency Rule)

1. **Tầng `Domain` là trung tâm bất biến:** Chỉ chứa Dart thuần (`dart:core`, `dart:async`), tuyệt đối **không import** `package:flutter`, `drift`, `supabase_flutter`, `dio`, `geolocator`, hay `camera`. Nhờ vậy toàn bộ luật nghiệp vụ (bộ lọc Dual-Trigger, tính quãng đường Haversine, hợp đồng `ISyncRepository`) kiểm thử được bằng unit test thuần với tốc độ mili-giây.
2. **Tầng `Data` phụ thuộc vào `Domain`:** Các Repository Implementation và Sync Adapters (`SupabaseStagingSyncAdapter`, `DirectServerSyncAdapter`) cài đặt (implements) interface định nghĩa ở `Domain`.
3. **Tầng `Presentation` chỉ giao tiếp qua `Domain` / `Application`:** Widget không bao giờ gọi trực tiếp `AppDatabase`, `SupabaseClient`, hoặc `Dio`. Mọi thay đổi dữ liệu đều đi qua Riverpod Providers / UseCases và phản hồi về UI thông qua reactive `.watch()` stream của Drift.
4. **Quy tắc Giao tiếp giữa các Feature:** Một feature **không import trực tiếp tầng `data/` của feature khác**. Việc phối hợp liên feature (ví dụ `patrol` + `camera` + `report` cùng đẩy dữ liệu lên server) được thực hiện thông qua `core/sync/` (`SyncCoordinator`, `ISyncRepository`) hoặc thông qua interface `domain/` được inject qua Riverpod.

---

### 1.3 Phân tích Chi tiết Quyết định Lựa chọn Thư viện (Giải quyết các Hạng mục mở trong R2)

#### 1.3.1 Quản lý Trạng thái & Dependency Injection (DI): `flutter_riverpod ^3.0.3` + Code Generation

- **Lựa chọn:** `flutter_riverpod: ^3.0.3`, `riverpod_annotation`, `riverpod_generator`, `riverpod_lint`.
- **Lý do kỹ thuật:**
  - **Cú pháp `@riverpod` và Unified `Ref` trong Riverpod 3.x:** Loại bỏ boilerplate của `StateNotifier` (đã chuyển sang `legacy` ở v3), tạo provider family an toàn kiểu dữ liệu cho các stream theo phiên như `watchGpsPoints(patrolId)` hay `watchPatrolPhotos(patrolId)`.
  - **An toàn vòng đời bất đồng bộ (`ref.mounted`):** Trong quy trình chụp ảnh hiện trường, ghi watermark và tải lên mạng có nhiều điểm `await`; `ref.mounted` ngăn lỗi cập nhật state khi người dùng đã thoát màn hình camera hoặc quay về màn hình bản đồ.
  - **DI linh hoạt cho `ISyncRepository`:** Dùng `@Riverpod(keepAlive: true)` để cung cấp thể hiện `ISyncRepository` dựa trên cấu hình runtime trong bảng `app_settings`, cho phép chuyển đổi giữa `SupabaseStagingSyncAdapter` và `DirectServerSyncAdapter` tức thời.
- **Cấu hình bắt buộc cho môi trường Offline-First (`ProviderScope`):**
  - Mặc định kể từ Riverpod 3.0, các provider thất bại sẽ tự động thử lại (auto-retry tối đa 10 lần với exponential backoff). Trong ứng dụng tuần tra vùng mất sóng, hành vi tự retry ở tầng UI provider sẽ gây quay vòng loading và treo trải nghiệm người dùng khi không có Internet.
  - **Giải pháp bắt buộc:** Cấu hình toàn cục tại `main.dart`:
    ```dart
    ProviderScope(
      retry: (int retryCount, Object error) => null, // Tắt auto-retry của UI provider
      child: const FiberPatrolApp(),
    )
    ```
  - Việc thử lại đồng bộ mạng được kiểm soát **chủ động và xác định** bởi `SyncCoordinator` dựa trên bảng `sync_outbox` (`retry_count`, `next_retry_at`) và luồng sự kiện `connectivity_plus`, tách bạch hoàn toàn khỏi vòng đời widget.

#### 1.3.2 Cơ sở dữ liệu SQLite Offline-First SSOT: `drift ^2.35.3` + `drift_flutter` (thay cho `sqflite`)

| Tiêu chí đánh giá | `drift ^2.35.3` + `drift_flutter` *(Lựa chọn)* | `sqflite` *(Loại bỏ)* |
|---|---|---|
| **An toàn kiểu lúc biên dịch (Compile-time Safety)** | Kiểm tra tên bảng, kiểu cột, khóa ngoại, truy vấn ngay lúc build (`drift_dev`) | Chuỗi SQL thô + `Map<String, Object?>`, lỗi chính tả chỉ lộ ra khi chạy thực tế |
| **Tích hợp Reactive Stream với Riverpod** | Tích hợp sẵn `.watch()` / `.watchSingle()` tự phát lại khi bảng thay đổi | Không có reactive stream; phải tự quản lý `StreamController` thủ công |
| **Ghi GPS từ Background Isolate đồng thời** | Hỗ trợ chuẩn `DriftIsolate` + `NativeDatabase.createInBackground` + SQLite **WAL mode** | Kênh plugin gắn với isolate chính; ghi đồng thời từ foreground service dễ gặp lỗi `SQLITE_BUSY` |
| **Quản lý Migration schema** | `MigrationStrategy` có cấu trúc, hỗ trợ `stepByStep` và sinh test kiểm chứng schema | Tự viết chuỗi SQL `onUpgrade(db, oldVersion, newVersion)` thủ công |
| **Lưu trữ thông tin nhạy cảm** | Dữ liệu tác nghiệp ở Drift SQLite; JWT / Bearer Token lưu riêng trong `flutter_secure_storage ^10.2.0` | Tương tự (SQLite thuần không mã hóa sẵn) |

- **Kết luận:** Chọn **`drift ^2.35.3` + `drift_flutter`** làm Single Source of Truth cho 9 bảng dữ liệu cục bộ (bật `PRAGMA journal_mode = WAL;` và `PRAGMA foreign_keys = ON;`), kết hợp **`flutter_secure_storage ^10.2.0`** để mã hóa lưu trữ Access Token / Refresh Token của Supabase và Bearer Token của Server nội bộ trong Android Keystore / iOS Keychain.

#### 1.3.3 Định vị Chạy ngầm & Hàng đợi Mạng: `geolocator ^14.1.2` + `flutter_foreground_task ^11.0.2` + `connectivity_plus ^7.3.2`

| Phương án | Ghi GPS liên tục `10s / 15m` | Khả năng sống sót khi tắt màn hình / nền | Bản quyền & Chi phí | Kết luận |
|---|---|---|---|---|
| **`geolocator ^14.1.2` + `flutter_foreground_task ^11.0.2` + `connectivity_plus ^7.3.2`** | **Đạt chuẩn** (Stream liên tục + lọc Dual-Trigger) | **Rất cao** (Android Foreground Service `foregroundServiceType="location"` kèm notification tiếng Việt; iOS `allowsBackgroundLocationUpdates = true`, `UIBackgroundModes: location`) | **Mã nguồn mở (MIT)** — Miễn phí | **CHỌN** |
| `workmanager ^0.10.8` | **Không đạt** (Android ép chu kỳ tối thiểu **15 phút**; iOS không đảm bảo đúng giờ) | Chỉ phù hợp tác vụ đồng bộ trì hoãn | Mã nguồn mở (MIT) | **Loại cho GPS** (chỉ có thể cân nhắc bổ trợ đồng bộ nền nếu cần) |
| `flutter_background_geolocation` (Transistorsoft) | Đạt | Rất cao | **Thương mại trả phí** ($399–$999 cho bản release theo bundle ID) | **Loại** (ràng buộc chi phí bản quyền + R3.C ưu tiên `geolocator`) |

- **Giải thích Cơ chế Dual-Trigger (`10 giây HOẶC 15 mét`):**
  - Trong `geolocator`, nếu truyền `distanceFilter: 15` trực tiếp xuống API nền tảng, hệ điều hành sẽ **bỏ qua** sự kiện vị trí khi kỹ thuật viên đứng yên hoặc di chuyển dưới 15 mét dù đã quá 10 giây — làm mất dấu kiểm chứng thời gian đứng kiểm tra cột/măng xông.
  - Để thực thi chính xác logic **HOẶC (`OR`)**:
    1. Cấu hình `LocationSettings` với **`distanceFilter: 0`** (trên Android đặt `intervalDuration: Duration(seconds: 5)` và `WakeLock` qua Foreground Service; trên iOS đặt `activityType: ActivityType.fitness` / `otherNavigation`, `pauseLocationUpdatesAutomatically: false`).
    2. Tại `GpsDualTriggerFilter` (tầng Domain được gọi trong `PatrolForegroundTaskHandler`), mỗi mẫu tọa độ nhận được sẽ được lưu vào `gps_points` khi thỏa mãn ít nhất một trong hai điều kiện:
       - `sample.timestamp.difference(lastSaved.timestamp).inSeconds >= config.gpsIntervalSec` *(mặc định `10` giây)* **HOẶC**
       - `haversineDistanceMeters(lastSaved, sample) >= config.gpsDistanceFilterM` *(mặc định `15.0` mét)*.
    3. Điểm đầu tiên khi bắt đầu hoặc ngay sau khi bấm `Tiếp tục` luôn được ghi nhận tức thì để neo đầu phân đoạn (`segment_index`).
- **Tối ưu hàng đợi mạng với `connectivity_plus ^7.3.2`:**
  - Theo dõi `Connectivity().onConnectivityChanged` kết hợp sự kiện quay lại foreground của app và kiểm tra khả năng kết nối thực tế tới đích (`Supabase` hoặc `DirectServer /health`) trước khi `SyncCoordinator` xả hàng loạt các bản ghi `gps_points` có `sync_status = 'pending'` theo lô (mặc định 100 điểm/lô).

#### 1.3.4 Bản đồ & Cache Ngoại tuyến: `flutter_map ^8.3.2` + `latlong2` + `flutter_map_cache` (MIT) + `dio_cache_interceptor` (Apache-2.0)

| Phương án | Cache bản đồ offline | Giấy phép & Chi phí | Khả năng tùy biến lớp phủ (tuyến cáp, GPS, ảnh) | Kết luận |
|---|---|---|---|---|
| **`flutter_map ^8.3.2` + `latlong2` + `flutter_map_cache` + `dio_cache_interceptor`** | **Hỗ trợ tốt** (browse-cache tự động + đổi `urlTemplate` sang tile server nội bộ để pre-cache vùng mất sóng) | **MIT + Apache-2.0** (Không copyleft, miễn phí) | Tối ưu cho vector polyline đứt/liền, marker cột/măng xông/trạm, pin ảnh | **CHỌN** |
| `flutter_map_tile_caching` (FMTC v10) | Hỗ trợ tải vùng hàng loạt | **GPL-v3** (ràng buộc copyleft nếu phân phối mã đóng nội bộ) + OSM public server cấm bulk download | Tương tự `flutter_map` | **Không chọn** do rủi ro giấy phép GPL-v3 |
| `google_maps_flutter` | **Bị cấm** bởi Điều khoản Dịch vụ (ToS) Google Maps Platform; màn hình trắng xóa khi mất mạng | Yêu cầu Billing Account & API Key Google Cloud | Hạn chế tùy biến layer offline | **Loại** |

- **Khả năng cấu hình Tile Server nội bộ & An toàn vùng mất sóng:**
  - `OfflineTileProvider` dùng `flutter_map_cache` gắn với `DioCacheInterceptor` (lưu cache tile trên ổ đĩa qua `http_cache_file_store` / `http_cache_drift_store`), cho phép cấu hình `urlTemplate` linh hoạt (mặc định OpenStreetMap chuẩn khi lướt xem trước lúc có mạng, hoặc trỏ thẳng tới **Tile Server nội bộ** của đơn vị viễn thông khi cần tải trước vùng bản đồ cho khu vực vùng sâu vùng xa không có sóng).
  - Quan trọng hơn, ngay cả khi chưa kịp cache ảnh nền bản đồ ở một góc tọa độ nào đó, **lớp phủ vector tuyến cáp tham chiếu (`reference_routes`, `reference_waypoints`), vệt đường đi GPS thực tế (`gps_points`) và ghim ảnh (`patrol_photos`)** vẫn được vẽ trực tiếp từ SQLite lên lưới tọa độ của `flutter_map`, đảm bảo kỹ thuật viên không bao giờ mất phương hướng bám tuyến.

#### 1.3.5 Đọc File Tuyến cáp, Camera, Watermark, EXIF & Bảo mật

| Nhóm chức năng | Thư viện / Công cụ lựa chọn | Vai trò & Lý do kỹ thuật |
|---|---|---|
| **Đọc file tuyến cáp (Luồng B)** | `file_picker ^13.4.0`<br>`xml ^7.1.0`<br>`csv ^8.0.0`<br>`dart:convert` | Chọn file `.kml`, `.geojson`/`.json`, `.csv` từ bộ nhớ thiết bị; phân tích toàn bộ trong `Isolate.run` để không làm giật UI. `xml` đọc `<LineString>`, `<MultiGeometry>`, `<Placemark>`; `csv` tự cắt BOM UTF-8, dò ký tự phân cách (`,`, `;`, `\t`), khớp cột không phân biệt hoa thường. |
| **Camera trong ứng dụng (Luồng D)** | `camera ^0.11.3+1` | Chụp ảnh trực tiếp trong ứng dụng (overlay trực tiếp trạng thái khóa GPS và nút nhập ghi chú nhanh), **tránh dùng `image_picker`** vì gọi app Camera ngoài của hệ điều hành khiến Android RAM thấp có thể kill tiến trình ứng dụng đang tuần tra. |
| **Watermark & EXIF (Luồng D)** | `dart:ui` / `image ^4.13.0` (`Isolate.run`)<br>`native_exif ^0.8.0`<br>`path_provider ^2.1.5`<br>`gal ^3.0.0` *(tùy chọn)* | Xử lý nén/vẽ watermark góc ảnh JPEG trong `Isolate.run` (kèm font tiếng Việt nhúng trong `assets/fonts/` để hiển thị sắc nét chữ `"Vĩ độ"`, `"Kinh độ"`). Sau khi encode JPEG xong mới ghi EXIF (`GPSLatitude`, `GPSLongitude`, `DateTimeOriginal`) bằng `native_exif` để không bị mất thẻ EXIF khi tái mã hóa ảnh. Lưu ảnh vào `getApplicationDocumentsDirectory()/patrol_photos/<patrol_id>/<photo_id>.jpg` (không dùng thư mục tạm). Tùy chọn `gal` để sao chép thêm vào Album thiết bị nếu kỹ thuật viên muốn xem nhanh. |
| **Đồng bộ, Mạng & Bảo mật** | `supabase_flutter ^2.18.3`<br>`dio ^5.8.0`<br>`flutter_secure_storage ^10.2.0`<br>`crypto` & `uuid` | `supabase_flutter` v2 ổn định cho `SupabaseStagingSyncAdapter` (Auth, PostgREST, Storage); `dio` cho `DirectServerSyncAdapter` (upload multipart có `onSendProgress`) và tile cache; `flutter_secure_storage` lưu token bí mật; `crypto` tính `file_sha256` đối soát toàn vẹn file; `uuid` sinh khóa chính UUID v4 offline. |

---

## 2. Cấu trúc Thư mục Dự án Chi tiết (`lib/`, `assets/`, `test/`)

*(Ghi chú phạm vi: Đây là cây thư mục thiết kế mục tiêu để các nhóm triển khai ở giai đoạn viết mã nguồn; trong lượt thiết kế này chưa khởi tạo bất kỳ file `.dart` hoặc `pubspec.yaml` nào trên ổ đĩa).*

### 2.1 Cây Thư mục Tổng thể Khớp 100% với `PROJECT.md`

```text
fb_Patrol/
├── pubspec.yaml                                         # Khai báo dependencies chuẩn Flutter 3.44.2 / Dart 3.12.2
├── analysis_options.yaml                                # Bộ luật lint + riverpod_lint + custom rules
├── assets/
│   ├── fonts/
│   │   └── Roboto-Medium.ttf                            # Font Unicode hỗ trợ đầy đủ dấu tiếng Việt khi render watermark
│   ├── icons/
│   │   ├── marker_pole.png                              # Icon mốc cột trên bản đồ
│   │   ├── marker_splice.png                            # Icon mốc măng xông trên bản đồ
│   │   ├── marker_station.png                           # Icon mốc trạm viễn thông trên bản đồ
│   │   └── marker_photo.png                             # Icon vị trí ảnh hiện trường
│   └── config/
│       └── default_env.json                             # Cấu hình mẫu (không chứa secret thật)
│
├── lib/
│   ├── main.dart                                        # Điểm khởi chạy: WidgetsFlutterBinding, ProviderScope(retry: (c, e) => null)
│   ├── app.dart                                         # FiberPatrolApp: MaterialApp.router, Locale('vi', 'VN'), AppTheme
│   ├── bootstrap.dart                                   # Khởi tạo Drift DB (WAL), SecureStorage, ForegroundTask, Supabase/Dio config
│   │
│   ├── routing/
│   │   └── app_router.dart                              # GoRouter với auth guard hỗ trợ phiên ngoại tuyến & bảo vệ màn hình đang tuần tra
│   │
│   ├── core/
│   │   ├── config/
│   │   │   ├── app_env.dart                             # Đọc --dart-define (SUPABASE_URL, SUPABASE_ANON_KEY, DEFAULT_TILE_URL)
│   │   │   └── sync_config_provider.dart                # Riverpod provider đọc/ghi cấu hình từ bảng app_settings + secure storage
│   │   ├── constants/
│   │   │   ├── app_strings_vi.dart                      # Tập trung 100% chuỗi tiếng Việt (nhãn, thông báo, hộp thoại, lỗi)
│   │   │   └── tracking_defaults.dart                   # Hằng số mặc định: 10s, 15.0m, batch 100 GPS, retry backoff, watermark format
│   │   ├── database/
│   │   │   ├── app_database.dart                        # @DriftDatabase gom đủ 9 bảng & 8 DAOs (ReferenceRouteDao quản lý cả reference_routes & reference_waypoints), MigrationStrategy, PRAGMA WAL
│   │   │   ├── app_database.g.dart                      # File sinh tự động bởi drift_dev
│   │   │   ├── connection/
│   │   │   │   ├── database_connection.dart             # Mở NativeDatabase.createInBackground + kết nối DriftIsolate
│   │   │   │   └── background_db_bridge.dart            # Cầu nối IsolateNameServer / SendPort cho Foreground Service ghi GPS
│   │   │   ├── tables/                                  # Đúng 9 bảng chuẩn theo PROJECT.md
│   │   │   │   ├── technician_sessions_table.dart       # Bảng 1: technician_sessions
│   │   │   │   ├── app_settings_table.dart              # Bảng 2: app_settings (id = 1)
│   │   │   │   ├── reference_routes_table.dart          # Bảng 3: reference_routes
│   │   │   │   ├── reference_waypoints_table.dart       # Bảng 4: reference_waypoints
│   │   │   │   ├── patrol_sessions_table.dart           # Bảng 5: patrol_sessions
│   │   │   │   ├── gps_points_table.dart                # Bảng 6: gps_points
│   │   │   │   ├── patrol_photos_table.dart             # Bảng 7: patrol_photos
│   │   │   │   ├── patrol_reports_table.dart            # Bảng 8: patrol_reports
│   │   │   │   └── sync_outbox_table.dart               # Bảng 9: sync_outbox
│   │   │   └── daos/
│   │   │       ├── technician_session_dao.dart          # Truy vấn/lưu phiên đăng nhập offline
│   │   │       ├── app_settings_dao.dart                # Đọc/cập nhật cấu hình singleton app_settings
│   │   │       ├── reference_route_dao.dart             # Lưu/xóa/watch tuyến tham chiếu & waypoints
│   │   │       ├── patrol_session_dao.dart              # Vòng đời active/paused/ended_local/completed & watch
│   │   │       ├── gps_point_dao.dart                   # Insert GPS từ isolate, lấy batch pending, cập nhật synced
│   │   │       ├── patrol_photo_dao.dart                # Hàng đợi ảnh, đếm pending, đánh dấu synced, đánh dấu xóa tay
│   │   │       ├── patrol_report_dao.dart               # Tạo/cập nhật/watch báo cáo tổng hợp
│   │   │       └── sync_outbox_dao.dart                 # Hàng đợi outbox có retry_count & next_retry_at
│   │   ├── network/
│   │   │   ├── connectivity_monitor.dart                # Stream connectivity_plus + pingServer() kiểm tra mạng thật
│   │   │   ├── dio_client_factory.dart                  # Khởi tạo Dio với Base URL, Bearer interceptor, timeout chuẩn thực địa
│   │   │   └── supabase_client_provider.dart            # Khởi tạo & cung cấp SupabaseClient an toàn khi mất mạng
│   │   ├── security/
│   │   │   └── secure_storage_service.dart              # Wrapper flutter_secure_storage cho JWT, refresh token, direct token
│   │   ├── sync/
│   │   │   ├── domain/
│   │   │   │   ├── entities/
│   │   │   │   │   ├── sync_adapter_type.dart           # enum SyncAdapterType { supabaseStaging, directServer }
│   │   │   │   │   └── sync_models.dart                 # SyncStatus, SyncBatchResult, UploadProgress, PatrolReportPayload
│   │   │   │   └── repositories/
│   │   │   │       └── i_sync_repository.dart           # Giao diện trừu tượng ISyncRepository độc lập adapter
│   │   │   ├── data/
│   │   │   │   ├── adapters/
│   │   │   │   │   ├── supabase_staging_sync_adapter.dart  # Adapter mặc định: Supabase Auth/PG/Storage + completed
│   │   │   │   │   └── direct_server_sync_adapter.dart     # Adapter dự phòng: Dio REST Base URL + Bearer Token
│   │   │   │   └── mappers/
│   │   │   │       └── sync_payload_mapper.dart         # Ánh xạ 1-1 SQLite <-> Supabase Staging <-> Direct REST JSON
│   │   │   ├── application/
│   │   │   │   └── sync_coordinator.dart                # Điều phối thứ tự sync (session -> gps -> photo -> report) & retry
│   │   │   └── presentation/
│   │   │       └── providers/
│   │   │           └── sync_providers.dart              # @Riverpod(keepAlive: true) syncRepository & syncCoordinator
│   │   ├── theme/
│   │   │   └── app_theme.dart                           # Material 3 độ tương phản cao dễ đọc ngoài trời nắng
│   │   └── utils/
│   │       ├── geo_math.dart                            # Công thức Haversine tính khoảng cách & tổng chiều dài lộ trình
│   │       ├── sha256_helper.dart                       # Tính SHA-256 cho file JPEG kiểm chứng toàn vẹn
│   │       └── vi_formatters.dart                       # Định dạng dd/MM/yyyy HH:mm:ss, km/m, HH:mm:ss tiếng Việt
│   │
│   └── features/
│       ├── auth/                                        # Luồng A: Đăng nhập & Phiên ngoại tuyến
│       │   ├── domain/
│       │   │   ├── entities/technician_entity.dart
│       │   │   ├── repositories/i_auth_repository.dart
│       │   │   └── usecases/
│       │   │       ├── login_usecase.dart
│       │   │       ├── restore_offline_session_usecase.dart
│       │   │       └── logout_usecase.dart
│       │   ├── data/
│       │   │   ├── datasources/
│       │   │   │   ├── auth_local_datasource.dart       # Kết hợp TechnicianSessionDao + SecureStorageService
│       │   │   │   └── auth_remote_datasource.dart      # Đăng nhập Supabase Auth hoặc Direct POST /auth/login
│       │   │   └── repositories/auth_repository_impl.dart
│       │   └── presentation/
│       │       ├── providers/auth_provider.dart
│       │       └── screens/login_screen.dart            # Màn hình 1: "Đăng nhập"
│       │
│       ├── route_reference/                             # Luồng B: Nạp & Cache tuyến cáp KML/GeoJSON/CSV
│       │   ├── domain/
│       │   │   ├── entities/
│       │   │   │   ├── reference_route_entity.dart
│       │   │   │   └── reference_waypoint_entity.dart
│       │   │   ├── repositories/i_route_reference_repository.dart
│       │   │   └── services/i_route_file_parser.dart
│       │   ├── data/
│       │   │   ├── parsers/
│       │   │   │   ├── kml_route_parser.dart            # Phân tích <LineString>, <MultiGeometry>, <Placemark>
│       │   │   │   ├── geojson_route_parser.dart        # Phân tích LineString, MultiLineString, Point
│       │   │   │   ├── csv_route_parser.dart            # Tự nhận diện lat/lng/name/stt/note, nối polyline
│       │   │   │   └── route_parser_factory.dart        # Chọn parser theo đuôi file & chạy Isolate.run
│       │   │   └── repositories/route_reference_repository_impl.dart
│       │   └── presentation/
│       │       ├── providers/route_reference_provider.dart
│       │       └── widgets/route_import_sheet.dart      # Bottom sheet "Nạp tuyến cáp tham chiếu"
│       │
│       ├── patrol/                                      # Luồng C: Vòng đời tuần tra & GPS chạy ngầm
│       │   ├── domain/
│       │   │   ├── entities/
│       │   │   │   ├── patrol_session_entity.dart
│       │   │   │   └── gps_point_entity.dart
│       │   │   ├── repositories/i_patrol_repository.dart
│       │   │   └── services/gps_dual_trigger_filter.dart # Bộ lọc Dual-Trigger (10s HOẶC 15m)
│       │   ├── data/
│       │   │   ├── datasources/patrol_local_datasource.dart
│       │   │   ├── services/patrol_foreground_task_handler.dart # TaskHandler flutter_foreground_task + geolocator
│       │   │   └── repositories/patrol_repository_impl.dart
│       │   └── presentation/
│       │       ├── providers/
│       │       │   ├── patrol_session_provider.dart
│       │       │   └── active_patrol_telemetry_provider.dart
│       │       ├── screens/
│       │       │   ├── patrol_home_screen.dart          # Màn hình 2: "Tuần tra cáp quang" (Chuẩn bị)
│       │       │   └── active_patrol_screen.dart        # Màn hình 3: "Đang tuần tra" (Bản đồ + Điều khiển)
│       │       └── widgets/
│       │           ├── start_patrol_dialog.dart
│       │           └── sync_queue_banner.dart
│       │
│       ├── map/                                         # Bản đồ flutter_map & Cache tile ngoại tuyến
│       │   ├── domain/
│       │   │   └── entities/map_viewport_state.dart
│       │   ├── data/
│       │   │   └── offline_tile_provider.dart           # flutter_map_cache + dio_cache_interceptor + custom urlTemplate
│       │   └── presentation/
│       │       ├── providers/map_overlay_provider.dart
│       │       └── widgets/patrol_map_view.dart         # Lớp tuyến tham chiếu + lộ trình GPS theo segment_index + ghim ảnh
│       │
│       ├── camera/                                      # Luồng D: Camera in-app, Watermark, EXIF & Đồng bộ ảnh
│       │   ├── domain/
│       │   │   ├── entities/patrol_photo_entity.dart
│       │   │   ├── repositories/i_photo_repository.dart
│       │   │   └── services/i_watermark_service.dart
│       │   ├── data/
│       │   │   ├── services/
│       │   │   │   ├── watermark_processor.dart         # Render watermark (CHỈ Lat/Lon + Ngày/Giờ) trong Isolate.run
│       │   │   │   ├── exif_writer_service.dart         # Ghi EXIF GPS & DateTime bằng native_exif
│       │   │   │   └── photo_storage_service.dart       # Lưu Documents/patrol_photos/<patrol_id>/<id>.jpg, không tự xóa
│       │   │   └── repositories/photo_repository_impl.dart
│       │   └── presentation/
│       │       ├── providers/
│       │       │   ├── photo_queue_provider.dart
│       │       │   └── photo_sync_progress_provider.dart
│       │       ├── screens/
│       │       │   ├── in_app_camera_screen.dart        # Màn hình 4: "Chụp ảnh hiện trường"
│       │       │   └── photo_manager_screen.dart        # Màn hình 5: "Quản lý ảnh & Đồng bộ"
│       │       └── widgets/
│       │           └── photo_sync_bar.dart              # Công tắc Tự động/Thủ công + "Đồng bộ ảnh ngay" + ProgressBar
│       │
│       ├── report/                                      # Luồng E: Tổng hợp kết quả, Lịch sử & Gửi báo cáo
│       │   ├── domain/
│       │   │   ├── entities/patrol_report_entity.dart
│       │   │   ├── repositories/i_report_repository.dart
│       │   │   └── usecases/
│       │   │       ├── build_patrol_summary_usecase.dart
│       │   │       └── submit_patrol_report_usecase.dart
│       │   ├── data/
│       │   │   └── repositories/report_repository_impl.dart
│       │   └── presentation/
│       │       ├── providers/
│       │       │   ├── report_summary_provider.dart
│       │       │   └── patrol_history_provider.dart
│       │       └── screens/
│       │           ├── patrol_summary_screen.dart       # Màn hình 6: "Tổng hợp kết quả tuần tra"
│       │           └── patrol_history_screen.dart       # Màn hình 8: "Lịch sử tuần tra"
│       │
│       └── settings/                                    # Cấu hình GPS, Chế độ ảnh & Chuyển Adapter đồng bộ
│           ├── domain/
│           │   └── entities/app_settings_entity.dart
│           ├── data/
│           │   └── repositories/settings_repository_impl.dart
│           └── presentation/
│               ├── providers/settings_provider.dart
│               └── screens/settings_screen.dart         # Màn hình 7: "Cài đặt"
│
└── test/
    ├── core/
    │   ├── database/drift_migrations_test.dart          # Kiểm tra migration & ràng buộc 9 bảng Drift
    │   ├── sync/sync_coordinator_test.dart              # Kiểm thử thứ tự outbox & chuyển đổi ISyncRepository
    │   └── utils/geo_math_test.dart
    ├── features/
    │   ├── auth/offline_session_test.dart
    │   ├── route_reference/parsers_test.dart            # Kiểm thử KML, GeoJSON, CSV (thứ tự lon/lat, BOM, stt)
    │   ├── patrol/gps_dual_trigger_filter_test.dart     # Kiểm thử 10s OR 15m & segment_index
    │   ├── camera/watermark_rule_test.dart              # Xác nhận watermark chỉ có tọa độ & thời gian
    │   └── report/submit_patrol_report_test.dart
    └── integration/
        └── offline_patrol_to_report_flow_test.dart
```

### 2.2 Vai trò các Thành phần Trọng yếu

| Đường dẫn | Vai trò chi tiết |
|---|---|
| `lib/core/database/tables/*.dart` | Định nghĩa chính xác 9 bảng Drift khớp 1-1 với tài liệu Lược đồ SQLite (`02_luoc_do_sqlite.md`) và `PROJECT.md`: `technician_sessions`, `app_settings`, `reference_routes`, `reference_waypoints`, `patrol_sessions`, `gps_points`, `patrol_photos`, `patrol_reports`, `sync_outbox`. |
| `lib/core/database/connection/background_db_bridge.dart` | Đăng ký `SendPort` của `DriftIsolate` qua `IsolateNameServer` để `PatrolForegroundTaskHandler` (chạy ở Android background isolate riêng) ghi tọa độ GPS trực tiếp vào SQLite WAL mà không xung đột khóa file. |
| `lib/core/sync/domain/repositories/i_sync_repository.dart` | Hợp đồng đồng bộ chuẩn hóa cho phép tách biệt hoàn toàn nghiệp vụ với hạ tầng máy chủ. |
| `lib/core/sync/data/mappers/sync_payload_mapper.dart` | Đảm bảo cả `timestamp` (`gps_points`) và `remote_storage_path` (`patrol_photos`) **khớp tên 1-1** trên cả SQLite, Supabase PostgreSQL và Direct REST API; đồng thời xử lý ánh xạ `status` phiên tuần tra (clamp ở Bước 1, chuyển `'completed'` ở Bước 4) và `exif_written` (`0 \| 1` ↔ `bool`). |
| `lib/core/sync/application/sync_coordinator.dart` | Hàng đợi thông minh kiểm soát thứ tự phụ thuộc khóa ngoại khi đồng bộ lại sau vùng mất sóng: phiên tuần tra phải tồn tại trên server trước khi đẩy GPS batch, ảnh và trạng thái `completed`. |
| `lib/features/patrol/data/services/patrol_foreground_task_handler.dart` | Giữ dịch vụ GPS chạy ngầm bền bỉ trên Android/iOS, hiển thị thông báo tiếng Việt cập nhật quãng đường theo thời gian thực. |

---

## 3. Thiết kế Tầng Đồng bộ Linh hoạt (`ISyncRepository`) & Cơ chế Chuyển đổi Adapter (R2)

### 3.1 Sơ đồ Kiến trúc Chuyển đổi Adapter

```mermaid
flowchart LR
    subgraph AppLogic["Nghiệp vụ & Điều phối (Không sửa khi đổi Server)"]
        SC["SyncCoordinator"]
        SubmitUC["SubmitPatrolReportUseCase"]
        PhotoUI["PhotoSyncBar / Manual Sync"]
    end

    subgraph DI["Riverpod DI Switch"]
        Config["app_settings.sync_adapter_mode\n('supabase_staging' | 'direct_server')"]
        Provider["syncRepositoryProvider\n@Riverpod(keepAlive: true)"]
        IRepo["«interface»\nISyncRepository"]
    end

    subgraph Adapters["Các Adapter Cài đặt"]
        SB["SupabaseStagingSyncAdapter\n(Mặc định — Cloud trung gian)\n• Auth + PostgREST + Storage 'patrol-photos'\n• Set status = 'completed' kích hoạt Webhook"]
        Direct["DirectServerSyncAdapter\n(Dự phòng — REST trực tiếp)\n• Dio + Base URL + Bearer Token\n• PUT /patrols, POST /gps-batch, /photos, /submit"]
    end

    subgraph Backends["Hạ tầng Đích"]
        SupabaseCloud["Supabase Cloud\n(PostgreSQL + Storage + DB Webhook)"]
        InternalWeb["Server Quản lý Web Nội bộ"]
    end

    SC --> IRepo
    SubmitUC --> IRepo
    PhotoUI --> SC
    Config --> Provider
    Provider --> IRepo
    SB -. implements .-> IRepo
    Direct -. implements .-> IRepo
    SB --> SupabaseCloud
    SupabaseCloud -- "Webhook 'completed' -> Pull + Verify SHA-256 -> Cleanup" --> InternalWeb
    Direct --> InternalWeb
```

### 3.2 Đặc tả Giao diện `ISyncRepository` *(Minh họa thiết kế trong tài liệu)*

Mọi use case và `SyncCoordinator` chỉ phụ thuộc vào interface dưới đây trong `lib/core/sync/domain/repositories/i_sync_repository.dart`:

```dart
/// Giao diện trừu tượng cho tầng đồng bộ — độc lập hoàn toàn với Supabase hay Server nội bộ.
/// (Đoạn mã minh họa thiết kế kiến trúc, chưa tạo thành file .dart trong giai đoạn này)
abstract interface class ISyncRepository {
  /// Kiểm tra kết nối thực tế tới đích đồng bộ hiện tại trước khi xả hàng đợi.
  Future<bool> pingServer();

  /// Đăng ký hoặc cập nhật thông tin phiên tuần tra (trạng thái 'in_progress' / 'paused').
  /// Idempotent theo patrol_id (UUID v4).
  Future<void> upsertPatrolSession(PatrolSessionEntity session);

  /// Đẩy một lô tọa độ GPS (mặc định 50–100 điểm) lên server.
  /// Trả về danh sách client_point_id đã được chấp nhận hoặc đã tồn tại (trùng idempotent).
  Future<SyncBatchResult> pushGpsPointsBatch({
    required String patrolId,
    required List<GpsPointEntity> points,
  });

  /// Tải lên một ảnh hiện trường đã gắn watermark & EXIF kèm metadata và báo cáo tiến trình.
  /// Trả về remote_storage_path (đường dẫn Storage hoặc mã/URL trên server nội bộ).
  Future<String> uploadPhoto({
    required PatrolPhotoEntity photo,
    void Function(int sentBytes, int totalBytes)? onProgress,
  });

  /// Gửi báo cáo tổng hợp cuối phiên và chuyển trạng thái phiên từ xa sang 'completed'.
  /// Trên SupabaseStagingSyncAdapter: kích hoạt Database Webhook cho Server nội bộ kéo dữ liệu.
  /// Trên DirectServerSyncAdapter: gọi POST /patrols/{patrol_id}/submit hoàn tất bàn giao trực tiếp.
  Future<ReportSubmitResult> submitCompletedReport({
    required PatrolReportPayload payload,
  });
}
```

### 3.3 Cơ chế Chuyển đổi qua Riverpod DI (`syncRepositoryProvider`)

```dart
/// Minh họa cơ chế chuyển đổi Adapter tại Runtime qua Riverpod DI (keepAlive: true).
@Riverpod(keepAlive: true)
ISyncRepository syncRepository(Ref ref) {
  final SyncConfigState config = ref.watch(syncConfigProvider);

  switch (config.adapterMode) {
    case SyncAdapterType.supabaseStaging:
      return SupabaseStagingSyncAdapter(
        supabaseClient: ref.watch(supabaseClientProvider),
        mapper: ref.watch(syncPayloadMapperProvider),
      );
    case SyncAdapterType.directServer:
      return DirectServerSyncAdapter(
        dio: ref.watch(directServerDioProvider(config.directServerBaseUrl)),
        mapper: ref.watch(syncPayloadMapperProvider),
      );
  }
}
```

**Đảm bảo Kiến trúc khi Chuyển đổi Adapter:**
1. **Không sửa nghiệp vụ hay giao diện:** Các tầng `features/patrol`, `features/camera`, `features/report`, cùng toàn bộ 9 bảng SQLite trong `Drift` giữ nguyên 100% khi chuyển từ `SupabaseStagingSyncAdapter` sang `DirectServerSyncAdapter` trong màn hình **Cài đặt** (hoặc qua cấu hình `--dart-define`).
2. **Độc lập xác thực khi chuyển đổi:**
   - Với `SupabaseStagingSyncAdapter`: dùng Supabase Auth JWT tự động đính kèm vào PostgREST & Storage (`patrol-photos/<technician_id>/<patrol_id>/<id>.jpg`).
   - Với `DirectServerSyncAdapter`: dùng Base URL cấu hình trong `app_settings.direct_server_base_url` + Bearer Token lưu bảo mật trong `flutter_secure_storage`, đồng thời vẫn đính kèm đầy đủ `technician_id`, `technician_email`, `technician_name` trong mọi JSON payload.
3. **Thay thế dữ liệu 1-1:** Cả 2 adapter dùng chung `SyncPayloadMapper` để đảm bảo tên trường JSON (`timestamp` ở `gps_points`, `remote_storage_path` ở `patrol_photos`) và định dạng thời gian ISO-8601 UTC khớp tuyệt đối 1-1 với SQLite, chỉ chuyển đổi `status` phiên và `exif_written` (`0 | 1` ↔ `bool`).
4. **Chốt chặn An toàn khi Chuyển đổi Adapter Giữa Chừng (Mid-session Adapter Switch Guard):** Tại màn hình **Cài đặt** (`settings_screen.dart` / `settings_provider.dart`) và trước khi ghi `app_settings.sync_adapter_mode` làm `syncRepositoryProvider` đổi adapter, hệ thống **bắt buộc chặn chuyển đổi** nếu thỏa mãn bất kỳ điều kiện nào sau đây:
   - Bảng `sync_outbox` vẫn còn tác vụ có trạng thái `pending`, `in_progress` hoặc `failed` (tránh trộn dữ liệu dở dang giữa hai máy chủ).
   - `technician_sessions.auth_provider` hiện tại (`'supabase'` hoặc `'direct'`) **không khớp** với adapter đích (`'supabase_staging'` yêu cầu `'supabase'`; `'direct_server'` yêu cầu `'direct'`), tránh lỗi `401`/`403` hoặc vi phạm khóa ngoại `auth.users` khi đẩy dữ liệu bằng token sai nhà cung cấp.
   - Khi bị chặn, ứng dụng giữ nguyên adapter hiện tại và hiển thị cảnh báo tiếng Việt rõ ràng yêu cầu kỹ thuật viên đồng bộ hết các mục đang chờ/lỗi và đăng nhập lại đúng máy chủ đích trước khi chuyển.

### 3.4 Cơ chế `SyncCoordinator` & Thứ tự Đồng bộ Dữ liệu

Để tránh lỗi vi phạm khóa ngoại (ví dụ đẩy `gps_points` hoặc `patrol_photos` khi `patrol_sessions` chưa được tạo trên Supabase/Server do mất sóng ngay lúc bấm Bắt đầu), `SyncCoordinator` điều phối bảng `sync_outbox` theo **4 cấp ưu tiên nghiêm ngặt** cho mỗi `patrol_id`:

1. **Bước 1 — `patrol_start` (`upsertPatrolSession`):** Đảm bảo bản ghi `patrol_sessions` tồn tại trên đích. **`SyncPayloadMapper` / Bước 1 BẮT BUỘC chuẩn hóa (clamp) các giá trị `status` cục bộ `'active' | 'ended_local' | 'completed'` → `'in_progress'`** (và `'paused'` → `'paused'`). **TUYỆT ĐỐI KHÔNG** gửi `status = 'completed'` ở Bước 1 ngay cả khi phiên đã được hoàn tất ngoại tuyến trên máy, nhằm ngăn kích hoạt sớm Supabase Database Webhook (lúc GPS/ảnh/báo cáo chưa lên đủ) hoặc gây lỗi `409 Conflict` trên `DirectServerSyncAdapter` ở Bước 2–3. Nếu Bước 1 thất bại, dừng các bước sau của phiên đó và lên lịch `next_retry_at` theo exponential backoff (`5s -> 15s -> 45s -> 2m -> tối đa 5m`).
2. **Bước 2 — `gps_batch` (`pushGpsPointsBatch`):** Gom tối đa 100 điểm `gps_points` có `sync_status = 'pending'` (sắp theo `sequence_no ASC`), đẩy lên server; các điểm đã được chấp nhận chuyển sang `sync_status = 'synced'` và cập nhật `synced_at`. Khóa chính `id` (`client_point_id` UUID v4) bảo đảm gửi lại không bao giờ tạo dữ liệu trùng.
3. **Bước 3 — `photo` (`uploadPhoto`):**
   - Nếu `app_settings.photo_sync_mode == 'auto'`: `SyncCoordinator` tự động tải lần lượt các ảnh `pending` lên Storage/Server ngay sau khi có mạng.
   - Nếu `app_settings.photo_sync_mode == 'manual'`: `SyncCoordinator` **bỏ qua** tự động tải ảnh trong nền đối với các phiên chưa gửi báo cáo, giữ ảnh ở trạng thái `pending` và chỉ chạy khi kỹ thuật viên bấm nút **`"Đồng bộ ảnh ngay"`**.
   - **Quy tắc chống deadlock cho chế độ `manual` khi đã gửi báo cáo (Report-Authorized Photo Flush):** Một khi kỹ thuật viên đã bấm xác nhận **`"Gửi báo cáo tuần tra"`** (tạo bản ghi `patrol_reports` và hàng đợi `patrol_complete` trong `sync_outbox`, **kể cả khi thao tác lúc đang mất mạng**), `SyncCoordinator` coi toàn bộ ảnh `pending` thuộc `patrol_id` đó là **đã được ủy quyền gửi theo báo cáo (report-authorized)** và **tự động tải lên ở Bước 3 ngay khi có mạng trở lại trước khi chạy Bước 4 (`patrol_complete`)**, bảo đảm chế độ `manual` không bao giờ làm kẹt vĩnh viễn việc gửi báo cáo.
4. **Bước 4 — `patrol_complete` (`submitCompletedReport`):** **CHỈ duy nhất bước này** mới được phép chuyển trạng thái `patrol_sessions.status` trên máy chủ sang `'completed'`, và chỉ được chạy khi **tất cả `gps_points`** và **tất cả `patrol_photos`** thuộc `patrol_id` đó đã đạt `sync_status = 'synced'`. Khi điều kiện thỏa mãn, adapter đẩy `patrol_reports` và cập nhật `status = 'completed'`. Trên `SupabaseStagingSyncAdapter`, sự kiện chuyển sang `'completed'` này là tín hiệu kích hoạt Database Webhook để Server quản lý web nội bộ kéo toàn bộ dữ liệu + ảnh về và gọi API xóa sạch dữ liệu tạm trên Supabase.

---

## 4. Kiến trúc Luồng Nghiệp vụ A–E & Hệ thống Giao diện / Thông báo Tiếng Việt 100%

### 4.1 Luồng A — Đăng nhập & Phiên Ngoại tuyến

1. **Đăng nhập trực tuyến:** Kỹ thuật viên nhập `Email kỹ thuật viên` và `Mật khẩu`. Khi dùng adapter mặc định, hệ thống xác thực qua **Supabase Auth** (`signInWithPassword`); khi dùng chế độ Direct Server, gọi `POST /auth/login`.
2. **Lưu trữ tách lớp (Bảo mật + Ngoại tuyến):**
   - Token nhạy cảm (`access_token`, `refresh_token`, hoặc Direct Server Bearer token) được lưu mã hóa trong `flutter_secure_storage`.
   - Hồ sơ định danh (`technician_id`, `technician_email`, `technician_name`, `auth_provider`, `token_expires_at`, `last_online_auth_at`, `is_active = 1`) được ghi vào bảng SQLite `technician_sessions`.
3. **Khởi động ở khu vực không có sóng:** Khi mở app không có mạng, `RestoreOfflineSessionUseCase` kiểm tra `technician_sessions` (`is_active == 1`). Nếu tồn tại phiên hợp lệ trước đó, kỹ thuật viên được vào thẳng màn hình chính ở chế độ ngoại tuyến mà không bị chặn ở màn hình đăng nhập.
4. **Xử lý hết hạn JWT khi mất mạng (An toàn dữ liệu tuyệt đối):**
   - Nếu `token_expires_at` đã quá hạn trong lúc kỹ thuật viên đang ở vùng mất sóng, ứng dụng **tuyệt đối KHÔNG tự động đăng xuất hay xóa dữ liệu cục bộ**. Kỹ thuật viên vẫn tiếp tục tuần tra, ghi GPS, chụp ảnh và lưu báo cáo bình thường.
   - Khi có mạng trở lại, hệ thống tự động gọi `refreshSession()`. Nếu refresh token cũng hết hạn/bị thu hồi (`401`), ứng dụng tạm dừng đẩy mạng và hiển thị thông báo tiếng Việt không phá hủy dữ liệu: *"Phiên đăng nhập đã hết hạn. Dữ liệu tuần tra hiện tại vẫn an toàn trên máy; vui lòng đăng nhập lại khi có mạng để đồng bộ."*
   - Khóa đổi tài khoản nếu còn bản ghi `pending` của kỹ thuật viên cũ chưa đồng bộ, tránh lẫn lộn quyền sở hữu dữ liệu.
5. **Tự động gắn định danh:** Mọi bản ghi `patrol_sessions` và `patrol_reports` được tạo ra tự động kế thừa `technician_id`, `technician_email`, `technician_name` từ `technician_sessions`.

### 4.2 Luồng B — Nạp trước Tuyến cáp Tham chiếu (`.kml`, `.geojson`, `.csv`) & Cache Ngoại tuyến

1. **Chọn file tùy chọn trước khi xuất phát:** Sử dụng `file_picker` cho phép chọn 1 trong 3 định dạng từ bộ nhớ điện thoại. Bước này hoàn toàn tùy chọn — kỹ thuật viên vẫn có thể bắt đầu tuần tra không cần nạp tuyến tham chiếu.
2. **Phân tích song song trong `Isolate.run` (tránh đơ giao diện với file tuyến dài hàng trăm km):**
   - **`.kml` (`kml_route_parser.dart`):** Dùng gói `xml` phân tích các thẻ `<LineString><coordinates>` (kể cả lồng trong `<MultiGeometry>` / `<Folder>`) để tạo polyline; phân tích `<Placemark>` có `<Point><coordinates>` thành các điểm mốc (`reference_waypoints`), tự phân loại `waypoint_type` dựa theo `<name>` / `<description>` / `<styleUrl>` thành: `pole` *(cột)*, `splice_closure` *(măng xông)*, `station` *(trạm)*, hoặc `waypoint` *(điểm mốc)*.
   - **`.geojson` (`geojson_route_parser.dart`):** Dùng `dart:convert` đọc `FeatureCollection` hoặc `Feature` đơn lẻ, hỗ trợ `LineString`, `MultiLineString` và `Point` (kèm đọc `properties.name`, `properties.type`, `properties.note`/`description`).
   - **`.csv` (`csv_route_parser.dart`):** Tự loại bỏ ký tự UTF-8 BOM nếu xuất từ Excel, tự nhận diện dấu phân cách (`,`, `;`, `\t`), khớp tên cột không phân biệt hoa thường/dấu: vĩ độ (`lat`, `latitude`, `vi_do`, `vĩ độ`), kinh độ (`lng`, `lon`, `longitude`, `kinh_do`, `kinh độ`), và cột tùy chọn (`name`/`ten`, `stt`/`seq`/`order`/`thu_tu`, `note`/`ghi_chu`, `type`/`loai`). Nếu có cột `stt` dạng số thì sắp xếp tăng dần theo `stt`, ngược lại giữ nguyên thứ tự dòng; tự động nối danh sách tọa độ thành đường tuyến (polyline) kèm các điểm marker.
3. **Chuẩn hóa hệ tọa độ & Lưu Cache SQLite:**
   - KML và GeoJSON lưu theo thứ tự `[kinh độ, vĩ độ, (cao độ)]`, trong khi CSV và Flutter Map dùng `(vĩ độ, kinh độ)`. Bộ parser bắt buộc chuẩn hóa mọi đầu ra về `(latitude, longitude)` WGS84 và kiểm tra miền hợp lệ `[-90..90]`, `[-180..180]`.
   - Kết quả được lưu vào `reference_routes` (kèm bounding box `min_lat/max_lat/min_lng/max_lng` để tự động zoom bản đồ vừa khít tuyến) và `reference_waypoints`, sẵn sàng hiển thị ngoại tuyến kể cả khi khởi động lại máy ở vùng mất sóng.

### 4.3 Luồng C — Vòng đời Tuần tra, Tracking GPS Chạy ngầm & Hàng đợi Offline

```mermaid
stateDiagram-v2
    [*] --> active: "Bắt đầu tuần tra"\n(Nhập Mã tuyến/Tên đợt + Ghi chú ban đầu)
    active --> paused: "Tạm dừng"\n(Giữ nguyên segment_index hiện tại,\nngưng ghi điểm, cộng dồn active_duration_sec)
    paused --> active: "Tiếp tục"\n(Tăng current_segment_index + 1\nđể KHÔNG nối đường thẳng qua khoảng nghỉ)
    active --> ended_local: "Kết thúc tuần tra"\n(Dừng Foreground Service, chốt tổng quãng đường)
    paused --> ended_local: "Kết thúc tuần tra"\n(Dừng Foreground Service, chuyển màn hình Tổng hợp)
    ended_local --> completed: "Gửi báo cáo tuần tra"\n(Sau khi SyncCoordinator xác nhận\nđủ GPS + Ảnh đã synced)
```

- **Chống nối đường thẳng sai lệch khi Tạm dừng (`segment_index`):** Khi kỹ thuật viên tạm dừng để nghỉ trưa hoặc di chuyển bằng phương tiện khác ngoài tuyến rồi bấm `Tiếp tục`, `patrol_sessions.current_segment_index` tăng lên `+1`. Trên bản đồ `PatrolMapView` và thuật toán tính `total_distance_m` (`GeoMath`), các tọa độ được nhóm theo từng `segment_index` riêng biệt nên không bị vẽ đoạn thẳng cắt ngang qua khoảng tạm dừng và không cộng sai quãng đường.
- **Cấu hình Nền tảng Bắt buộc (Tiếng Việt 100%):**
  - **Android (`AndroidManifest.xml` & `flutter_foreground_task`):** Khai báo quyền `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`, `ACCESS_BACKGROUND_LOCATION`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_LOCATION`, `POST_NOTIFICATIONS`, `WAKE_LOCK`. Service gắn `android:foregroundServiceType="location"` kèm thanh thông báo cố định tiếng Việt (xem mục 4.6).
  - **iOS (`Info.plist`):** Khai báo `UIBackgroundModes` chứa `location`, đặt `allowsBackgroundLocationUpdates = true`, `pausesLocationUpdatesAutomatically = false`, và các chuỗi mô tả quyền bằng tiếng Việt (xem mục 4.6).
- **Khôi phục khi hệ điều hành kill app đột ngột:** Trạng thái `active` / `paused` được ghi xuống SQLite ngay khi chuyển trạng thái; nếu app bị tắt đột ngột và mở lại, hệ thống khôi phục phiên đang dở và khởi động lại tracking GPS nối tiếp `sequence_no`.
- **Lưu đệm ngoại tuyến & Xả hàng đợi:** Khi mất mạng, toàn bộ tọa độ GPS thô (`latitude`, `longitude`, `altitude`, `accuracy`, `speed`, `timestamp`) lưu vào `gps_points` với `sync_status = 'pending'`. Khi `connectivity_plus` báo có mạng trở lại, `SyncCoordinator` tự động đẩy theo lô 100 điểm/lần.

### 4.4 Luồng D — Camera In-App, Quy tắc Watermark Tuyệt đối, EXIF & Chính sách Lưu Ảnh

1. **Chụp ảnh trực tiếp trong ứng dụng (`InAppCameraScreen`) & Chốt chặn Zero-GPS-Fix:** Dùng `camera ^0.11.3+1` tích hợp sẵn nút chuyển đèn flash, hiển thị trạng thái khóa GPS hiện tại (`GPS sẵn sàng: ...` hoặc `Đang tìm tín hiệu GPS...`) và ô nhập ghi chú ngắn cho ảnh (tùy chọn).
   - **Quy tắc an toàn tọa độ (Cấm Null Island `(0.0, 0.0)`):** Tuyệt đối **NGHIÊM CẤM** ghi tọa độ mặc định `(0.0, 0.0)` vào `patrol_photos`, watermark hay EXIF (vì `latitude`, `longitude` là `NOT NULL`). Nếu tại thời điểm chuẩn bị chụp không có tín hiệu GPS trực tiếp (*live fix*), chỉ được phép dùng tọa độ hợp lệ gần nhất còn mới (*recent last-known fix*). Nếu **cả live GPS fix lẫn recent last-known fix đều không tồn tại**, ứng dụng **vô hiệu hóa nút chụp ảnh (`Chụp ảnh`)** và hiển thị cảnh báo tiếng Việt: **`"Chưa có tọa độ GPS hợp lệ — vui lòng chờ định vị hoặc bật vị trí cuối cùng"`**.
2. **Pipeline xử lý ảnh sau khi chụp (chạy trong `Isolate.run` để không giật màn hình):**
   - **Bước 1 — In chìm Watermark lên góc dưới ảnh JPEG:**
     - **QUY TẮC BẮT BUỘC (TUYỆT ĐỐI KHÔNG VI PHẠM):** Nội dung watermark **CHỈ** bao gồm **Tọa độ GPS (`Vĩ độ`, `Kinh độ`)** và **Ngày/Giờ chụp** (ví dụ: `Vĩ độ: 21.028511 | Kinh độ: 105.804817` / `29/11/2026 14:46:05`).
     - **TUYỆT ĐỐI KHÔNG** in mã tuyến, tên tuyến cáp, tên đợt tuần tra, tên kỹ thuật viên hay bất kỳ nhãn sự cố nào lên ảnh.
     - Vẽ trên nền hộp bán trong suốt tối màu ở góc dưới ảnh bằng font `Roboto-Medium.ttf` để đọc rõ trên mọi nền ảnh thực địa ngoài trời.
   - **Bước 2 — Ghi thẻ EXIF (`native_exif ^0.8.0`):** Thực hiện **sau** bước render/encode JPEG watermark (vì tái mã hóa ảnh JPEG sẽ xóa mất EXIF cũ) để ghi `GPSLatitude`, `GPSLatitudeRef`, `GPSLongitude`, `GPSLongitudeRef`, `GPSAltitude`, `DateTimeOriginal`, `DateTimeDigitized` trực tiếp vào file JPEG kết quả.
   - **Bước 3 — Tính `file_sha256` & Lưu bền vững:** Lưu file vào `getApplicationDocumentsDirectory()/patrol_photos/<patrol_id>/<photo_id>.jpg` (tuyệt đối không lưu ở thư mục `Temporary`/`Cache` dễ bị iOS/Android tự dọn dẹp khi đầy bộ nhớ), tính `file_size_bytes` và `file_sha256`, ghi dòng mới vào `patrol_photos` với `sync_status = 'pending'`, `local_file_deleted = 0`, `exif_written = 1`.
3. **Hai chế độ đồng bộ ảnh (Chuyển đổi tức thì trên UI):**
   - **Chế độ `Tự động` (`auto`):** Ngay khi có kết nối mạng, `SyncCoordinator` tự động tải ảnh chờ lên Cloud/Server và cập nhật trạng thái sang `"Đã đồng bộ"`.
   - **Chế độ `Thủ công` (`manual`):** Giữ ảnh ở trạng thái `"Chờ đồng bộ"`, hiển thị rõ bộ đếm **`"X ảnh chờ đồng bộ"`**, nút **`"Đồng bộ ảnh ngay"`** và **thanh tiến trình** (`Đang tải 2/5 ảnh...` cùng phần trăm từng file).
4. **Chính sách KHÔNG tự động xóa ảnh gốc (R3.D):**
   - Sau khi tải lên thành công (`sync_status = 'synced'`) và kể cả sau khi gửi xong báo cáo tuần tra (`completed`), ứng dụng **KHÔNG BAO GIỜ tự động xóa file ảnh gốc trên điện thoại**.
   - Ảnh chỉ được chuyển nhãn hiển thị sang **`"Đã đồng bộ"`**.
   - Trong màn hình **Quản lý ảnh & Đồng bộ**, kỹ thuật viên có thể chủ động chọn từng ảnh hoặc chọn nhiều ảnh đã đồng bộ và bấm **`"Xóa ảnh đã chọn khỏi máy"`**; hệ thống hiển thị hộp thoại xác nhận tiếng Việt trước khi xóa file vật lý và cập nhật `local_file_deleted = 1`.

### 4.5 Luồng E — Tổng hợp Kết quả Tuần tra & Gửi Báo cáo Về Server

1. Khi kỹ thuật viên bấm **`"Kết thúc tuần tra"`** và xác nhận trên hộp thoại, Foreground Service dừng ghi GPS, `BuildPatrolSummaryUseCase` tính toán lại lần cuối `total_distance_m` (theo từng `segment_index`) và `active_duration_sec`, rồi chuyển sang màn hình **`"Tổng hợp kết quả tuần tra"`**.
2. Màn hình hiển thị đầy đủ: thông tin kỹ thuật viên tự động gắn (`technician_name`, `technician_email`), mã tuyến/đợt tuần tra, quãng đường di chuyển, thời gian thực hiện, bản đồ toàn tuyến (tuyến tham chiếu + toàn bộ lộ trình GPS + ghim ảnh), danh sách ảnh đã chụp kèm ghi chú/trạng thái đồng bộ, và ô nhập **`"Ghi chú báo cáo tổng hợp"`**.
3. Khi bấm **`"Gửi báo cáo tuần tra"`**:
   - **Nếu đang mất mạng:** Nếu còn ảnh chưa đồng bộ (đặc biệt ở chế độ `Thủ công`), hệ thống hiển thị hộp thoại xác nhận ngoại tuyến `"Gửi báo cáo khi ngoại tuyến?"` thông báo rõ toàn bộ tọa độ GPS và `<N>` ảnh chờ của phiên sẽ được ủy quyền tự động tải lên cùng báo cáo khi có sóng trở lại. Sau khi kỹ thuật viên xác nhận (hoặc không còn ảnh chờ), hệ thống tạo/cập nhật bản ghi `patrol_reports` (`sync_status = 'pending'`), đưa tác vụ `patrol_complete` vào `sync_outbox` (`patrol_sessions.status` chuyển cục bộ sang `'completed'`) và hiển thị thông báo: `"Không có kết nối mạng. Báo cáo tuần tra (cùng toàn bộ tọa độ GPS và ảnh chờ của phiên này) đã được lưu cục bộ và sẽ tự động tải lên, hoàn tất gửi khi thiết bị có sóng trở lại."` Khi có mạng trở lại, `SyncCoordinator` coi mọi ảnh `pending` thuộc `patrol_id` đó là **đã được ủy quyền theo báo cáo** và tự động tải lên trước Bước 4 (`patrol_complete`) — nhờ vậy chế độ `manual` **không bao giờ gây tắc nghẽn (deadlock)** việc gửi báo cáo.
   - **Nếu đang có mạng nhưng còn ảnh chưa đồng bộ (thường gặp ở chế độ Thủ công):** Hiển thị hộp thoại nhắc `"Hiện còn <N> ảnh chưa tải lên máy chủ..."` kèm lựa chọn **`"Đồng bộ ảnh & Gửi báo cáo"`** để ủy quyền tải lên toàn bộ tọa độ GPS + danh sách ảnh + file ảnh thực tế trước khi đóng gói hoàn tất và chuyển phiên trên máy chủ sang `completed`.
   - **Nếu đang có mạng và mọi ảnh đã `synced`:** Tạo/cập nhật `patrol_reports` với `summary_note` + `submitted_at` và thực thi ngay luồng `SyncCoordinator` đẩy báo cáo lên máy chủ.

---

### 4.6 Danh mục Đầy đủ Giao diện, Nhãn, Trạng thái & Thông báo Tiếng Việt 100%

#### A. Bảng 8 Màn hình Tiếng Việt Toàn diện

| STT | Màn hình & Route | Tiêu đề AppBar | Toàn bộ Nhãn, Nút bấm, Ô nhập & Huy hiệu Trạng thái (100% Tiếng Việt) |
|---|---|---|---|
| **1** | **Đăng nhập**<br>`/login` | `Đăng nhập` | - Tên ứng dụng: `FiberPatrol — Tuần tra cáp quang`<br>- Ô nhập: `Email kỹ thuật viên`, `Mật khẩu` (nút `Hiện mật khẩu` / `Ẩn mật khẩu`)<br>- Nút chính: `Đăng nhập`<br>- Khi mất mạng: Huy hiệu `Không có kết nối mạng`; nếu có phiên lưu cục bộ hiện nút `Tiếp tục phiên ngoại tuyến (<tên kỹ thuật viên>)`<br>- Trạng thái xử lý: `Đang xác thực...` |
| **2** | **Chính / Chuẩn bị Tuần tra**<br>`/home` | `Tuần tra cáp quang` | - Thanh đầu trang: `KTV: <tên kỹ thuật viên>`, huy hiệu mạng `Trực tuyến` / `Ngoại tuyến`, huy hiệu chế độ server `Cloud trung gian` / `Server nội bộ`<br>- Khối nạp tuyến: `Nạp tuyến cáp tham chiếu (Tùy chọn)`, nút `Chọn file tuyến (.kml, .geojson, .csv)`, thẻ tuyến đã nạp `Đã nạp: <tên tuyến> • <X> điểm mốc`, nút `Xóa tuyến`<br>- Biểu mẫu xuất phát: `Mã tuyến / Tên đợt tuần tra` (bắt buộc), `Ghi chú ban đầu (tùy chọn)`<br>- Nút chính: `Bắt đầu tuần tra`<br>- Điều hướng nhanh: `Lịch sử tuần tra`, `Cài đặt` |
| **3** | **Đang Tuần tra (Bản đồ & Điều khiển)**<br>`/patrol/active` | `Đang tuần tra` | - Thẻ thông số trực tiếp: `Trạng thái: Đang ghi GPS` / `Đang tạm dừng`, `Quãng đường: X,XX km`, `Thời gian: HH:mm:ss`, `Độ chính xác GPS: ±X m`, `Chờ đồng bộ: N tọa độ`<br>- Chú giải bản đồ: `Tuyến tham chiếu`, `Cột`, `Măng xông`, `Trạm`, `Lộ trình thực tế`, `Vị trí ảnh`; nút định tâm `Về vị trí hiện tại`<br>- Thanh điều khiển tuần tra: `Tạm dừng` / `Tiếp tục`, `Chụp ảnh hiện trường`, `Kết thúc tuần tra`<br>- Thanh đồng bộ ảnh nhanh: Công tắc `Đồng bộ tự động` / `Đồng bộ thủ công`, nhãn `X ảnh chờ đồng bộ`, nút `Đồng bộ ảnh ngay`, thanh tiến trình `Đang tải X/Y ảnh...` |
| **4** | **Chụp ảnh Hiện trường**<br>`/patrol/camera` | `Chụp ảnh hiện trường` | - Huy hiệu góc trên: `GPS sẵn sàng: <vĩ độ>, <kinh độ>`, `Đang dùng vị trí gần nhất: <vĩ độ>, <kinh độ>` hoặc cảnh báo `Chưa có tọa độ GPS hợp lệ — vui lòng chờ định vị hoặc bật vị trí cuối cùng`<br>- Nút điều khiển camera: `Đèn flash`, nút chụp `Chụp ảnh` (vô hiệu hóa khi không có cả live GPS fix lẫn last-known fix; không bao giờ ghi `(0.0, 0.0)`)<br>- Màn hình xem trước sau khi chụp: Hiển thị ảnh kèm watermark góc (chỉ `Vĩ độ`, `Kinh độ`, `Ngày/Giờ`), ô nhập `Ghi chú ảnh (tùy chọn)`, nút `Chụp lại`, nút `Lưu ảnh` |
| **5** | **Quản lý Ảnh & Đồng bộ**<br>`/patrol/photos` | `Quản lý ảnh & Đồng bộ` | - Chuyển đổi chế độ: `Chế độ đồng bộ ảnh`, lựa chọn `Tự động khi có mạng` / `Thủ công`<br>- Khu vực hàng đợi: Nhãn `X ảnh chờ đồng bộ`, nút `Đồng bộ ảnh ngay`, thanh tiến trình tải lên<br>- Huy hiệu từng ảnh: `Chờ đồng bộ`, `Đang tải lên`, `Đã đồng bộ`, `Lỗi đồng bộ`, `Đã xóa khỏi máy`<br>- Thao tác lưu trữ thủ công: `Chọn nhiều`, `Chọn tất cả ảnh đã đồng bộ`, nút `Xóa ảnh đã chọn khỏi máy`, thông báo nhắc `Ảnh gốc được giữ lại trên máy sau khi đồng bộ` |
| **6** | **Tổng hợp & Gửi Báo cáo**<br>`/patrol/summary` | `Tổng hợp kết quả tuần tra` | - Thẻ định danh (chỉ đọc): `Kỹ thuật viên`, `Email`, `Mã tuyến / Đợt tuần tra`, `Thời gian bắt đầu`, `Thời gian kết thúc`<br>- Thẻ chỉ số: `Tổng quãng đường`, `Thời gian thực hiện`, `Số tọa độ GPS`, `Số ảnh đã chụp`<br>- Bản đồ lộ trình đầy đủ & danh sách ảnh chụp (bấm xem phóng to + ghi chú + trạng thái đồng bộ)<br>- Ô nhập: `Ghi chú báo cáo tổng hợp`<br>- Nút xác nhận: `Gửi báo cáo tuần tra` |
| **7** | **Cài đặt**<br>`/settings` | `Cài đặt` | - Nhóm `Cấu hình ghi GPS`: `Chu kỳ thời gian (giây)` (mặc định `10`), `Khoảng cách tối thiểu (mét)` (mặc định `15`)<br>- Nhóm `Đồng bộ ảnh`: `Đồng bộ tự động khi có mạng`, `Đồng bộ thủ công`<br>- Nhóm `Máy chủ đồng bộ (Sync Adapter)`: `Supabase Staging (Cloud trung gian)`, `Server nội bộ trực tiếp (Direct REST)`, ô nhập `Base URL Server nội bộ`, ô nhập `Token xác thực (Bearer Token)`, nút `Kiểm tra kết nối` *(chỉ cho phép chuyển adapter khi `sync_outbox` không còn mục `pending`/`in_progress`/`failed` và `auth_provider` khớp máy chủ đích)*<br>- Nút thao tác: `Lưu cài đặt`, `Đăng xuất` |
| **8** | **Lịch sử Tuần tra**<br>`/history` | `Lịch sử tuần tra` | - Danh sách các đợt tuần tra đã thực hiện<br>- Huy hiệu trạng thái: `Đã gửi báo cáo`, `Chờ gửi báo cáo`, `Đang tuần tra`, `Đã kết thúc (chờ gửi)`, `Lỗi đồng bộ`<br>- Nút thao tác: `Xem chi tiết`, `Gửi lại báo cáo`, `Đồng bộ ngay` |

#### B. Thông báo Chạy ngầm Android, Chuỗi Quyền iOS & Hộp thoại Hệ thống (Tiếng Việt 100%)

- **Thông báo Android Foreground Service (`flutter_foreground_task`):**
  - Tên kênh (`channelName`): `"Theo dõi GPS tuần tra cáp quang"`
  - Mô tả kênh (`channelDescription`): `"Thông báo duy trì định vị GPS chạy ngầm trong khi kỹ thuật viên tuần tra"`
  - Tiêu đề khi đang ghi GPS: `"FiberPatrol — Đang tuần tra tuyến <route_code>"`
  - Nội dung khi đang ghi GPS: `"Đang ghi nhận tọa độ GPS chạy ngầm • Quãng đường: <X,XX> km"`
  - Tiêu đề khi tạm dừng: `"FiberPatrol — Đã tạm dừng tuần tra (<route_code>)"`
  - Nội dung khi tạm dừng: `"Bấm \"Tiếp tục\" trong ứng dụng để ghi tọa độ trở lại"`
- **Chuỗi xin quyền iOS (`Info.plist`):**
  - `NSLocationWhenInUseUsageDescription`: `"FiberPatrol cần quyền vị trí để hiển thị vị trí của bạn trên bản đồ tuyến cáp và gắn tọa độ lên ảnh hiện trường."`
  - `NSLocationAlwaysAndWhenInUseUsageDescription`: `"FiberPatrol cần quyền truy cập vị trí luôn bật để tiếp tục ghi nhận tọa độ GPS tuyến cáp ngay cả khi bạn khóa màn hình hoặc chuyển ứng dụng."`
  - `NSCameraUsageDescription`: `"FiberPatrol cần quyền máy ảnh để chụp ảnh hiện trường tuyến cáp quang."`
  - `NSPhotoLibraryAddUsageDescription` *(nếu bật tùy chọn lưu thêm bản sao ra Album)*: `"FiberPatrol cần quyền thêm ảnh để lưu bản sao ảnh hiện trường vào thư viện thiết bị."`
- **Hộp thoại Xác nhận & Thông báo Lỗi Chính:**
  - **Xác nhận kết thúc tuần tra:** Tiêu đề `"Kết thúc tuần tra?"` — Nội dung `"Quá trình ghi tọa độ GPS sẽ dừng lại và chuyển sang màn hình tổng hợp báo cáo."` — Nút: `"Hủy"` / `"Kết thúc"`
  - **Xác nhận xóa ảnh gốc thủ công:** Tiêu đề `"Xóa ảnh khỏi điện thoại?"` — Nội dung `"Bạn đang xóa <N> ảnh gốc khỏi bộ nhớ thiết bị. Dữ liệu đã đồng bộ lên máy chủ vẫn được giữ nguyên. Thao tác này không thể hoàn tác."` — Nút: `"Giữ lại"` / `"Xóa ảnh"`
  - **Cảnh báo còn ảnh chưa đồng bộ khi gửi báo cáo (trực tuyến):** Tiêu đề `"Còn ảnh chưa đồng bộ"` — Nội dung `"Hiện còn <N> ảnh chưa tải lên máy chủ. Vui lòng đồng bộ ảnh trước khi gửi báo cáo để đảm bảo đầy đủ dữ liệu."` — Nút: `"Đóng"` / `"Đồng bộ ảnh & Gửi báo cáo"`
  - **Xác nhận & Thông báo lưu báo cáo ngoại tuyến (chống deadlock chế độ Thủ công):** Tiêu đề `"Gửi báo cáo khi ngoại tuyến?"` — Nội dung `"Hiện không có kết nối mạng. Khi xác nhận gửi, toàn bộ tọa độ GPS và <N> ảnh chờ đồng bộ của phiên này sẽ được tự động tải lên cùng báo cáo ngay khi thiết bị có sóng trở lại."` — Nút: `"Hủy"` / `"Xác nhận lưu & chờ gửi"` — Thông báo sau lưu: `"Không có kết nối mạng. Báo cáo tuần tra (cùng toàn bộ tọa độ GPS và ảnh chờ của phiên này) đã được lưu cục bộ và sẽ tự động tải lên, hoàn tất gửi khi thiết bị có sóng trở lại."`
  - **Cảnh báo chụp ảnh khi chưa có tọa độ GPS hợp lệ:** `"Chưa có tọa độ GPS hợp lệ — vui lòng chờ định vị hoặc bật vị trí cuối cùng"` *(đồng thời vô hiệu hóa nút chụp ảnh, tuyệt đối không ghi `(0.0, 0.0)`)*
  - **Cảnh báo chặn chuyển đổi máy chủ đồng bộ giữa chừng:** Tiêu đề `"Không thể chuyển đổi máy chủ đồng bộ"` — Nội dung `"Còn dữ liệu đang chờ/lỗi đồng bộ trong hàng đợi hoặc phiên đăng nhập hiện tại không khớp máy chủ đích. Vui lòng đồng bộ hết dữ liệu đang chờ, sau đó đăng xuất và đăng nhập lại vào máy chủ đích."` — Nút: `"Đã hiểu"`
  - **Thông báo lỗi đọc file tuyến cáp:** `"Không thể đọc file tuyến cáp. Vui lòng kiểm tra đúng định dạng .kml, .geojson hoặc .csv có cột tọa độ hợp lệ (lat/lng)."`
  - **Thông báo hết hạn phiên đăng nhập khi mất mạng:** `"Phiên đăng nhập đã hết hạn. Dữ liệu tuần tra hiện tại vẫn an toàn trên máy; vui lòng đăng nhập lại khi có mạng để đồng bộ."`
  - **Cảnh báo đổi tài khoản khi còn dữ liệu chờ:** `"Còn dữ liệu tuần tra hoặc ảnh chưa đồng bộ của tài khoản hiện tại. Vui lòng đồng bộ xong trước khi đăng xuất để tránh gián đoạn bàn giao."`
