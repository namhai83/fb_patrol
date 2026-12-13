# KẾ HOẠCH TRIỂN KHAI TỪNG GIAI ĐOẠN & PHÂN CÔNG 5 NHÓM CHUYÊN TRÁCH — FIBERPATROL (TUẦN TRA CÁP QUANG)

> **Tài liệu số:** 04 / 04 (Giai đoạn Thiết kế & Lập kế hoạch — Chưa viết mã nguồn Flutter)  
> **Nền tảng mục tiêu:** Android & iOS — Flutter `3.44.2` (stable) / Dart `3.12.2`  
> **Kiến trúc chuẩn:** Hybrid Feature-First Clean Architecture + Riverpod 3.x (`flutter_riverpod ^3.0.3`, `riverpod_annotation`, `riverpod_generator`) + `ProviderScope(retry: (count, error) => null)`  
> **Cơ sở dữ liệu Offline-First (SSOT):** SQLite qua `drift ^2.35.3` + `drift_flutter` (WAL mode + `DriftIsolate` + `.watch()`) & `flutter_secure_storage ^10.2.0`  
> **Ngôn ngữ hiển thị:** 100% tiếng Việt trên toàn bộ màn hình, nút bấm, nhãn, hộp thoại xác nhận, cảnh báo lỗi và thông báo hệ thống.

---

## 1. Phạm vi, Nguyên tắc Điều phối & Ranh giới Sở hữu File (File Ownership Matrix)

### 1.1 Phạm vi lượt thiết kế hiện tại
- Tài liệu này lập kế hoạch triển khai chi tiết từ khởi tạo dự án đến nghiệm thu thực địa cho ứng dụng **FiberPatrol (Tuần tra cáp quang)**, đồng bộ 1-1 với 3 tài liệu thiết kế còn lại:
  - `01_cau_truc_du_an_va_kien_truc.md`
  - `02_luoc_do_sqlite.md`
  - `03_hop_dong_json_va_luong_webhook.md`
- **Ràng buộc phạm vi hiện tại:** Chỉ bàn giao bộ tài liệu thiết kế để phê duyệt; **tuyệt đối không** khởi tạo `pubspec.yaml`, `lib/*.dart`, `android/`, `ios/`, hay `test/` trong bước lập kế hoạch này.

### 1.2 Phân công 5 Agent / Nhóm chuyên trách

| Nhóm / Agent | Tên chuyên trách | Miền nghiệp vụ & Công nghệ phụ trách chính |
|---|---|---|
| **Agent 1** | **Kiến trúc & Tầng dữ liệu / Sync Adapter** | Khởi tạo khung Clean Architecture + Riverpod 3 (`core/`, `bootstrap.dart`, `main.dart`, `sha256_helper.dart`, `geo_math.dart`); lược đồ **Drift 9 bảng** + **8 DAOs** + `DriftIsolate` WAL; `flutter_secure_storage`; hợp đồng `ISyncRepository`; triển khai `SupabaseStagingSyncAdapter` (`supabase_flutter ^2.18.3`), `DirectServerSyncAdapter` (`dio ^5.8.0`), `SyncCoordinator`; luồng định danh `auth/` (domain + data + providers), tầng dữ liệu `features/settings/{domain,data}` & script SQL/RLS/Webhook/Cleanup giả lập trên Supabase. |
| **Agent 2** | **Dịch vụ GPS chạy ngầm & Hàng đợi Offline** | Nghiệp vụ tuần tra (`features/patrol/` domain + data + providers); `geolocator ^14.1.2` + `flutter_foreground_task ^11.0.2`; cấu hình Android Foreground Service (`location`) & iOS Background Location (`allowsBackgroundLocationUpdates = true`, `UIBackgroundModes: location`); bộ lọc kép **`10s \|\| 15m`** (cấu hình được); quản lý `segment_index` khi Tạm dừng/Tiếp tục; tính quãng đường Haversine; hàng đợi `gps_points` (`sync_status = pending`) & đẩy lô tự động theo `connectivity_plus ^7.3.2`; phục hồi phiên sau khi app bị kill (crash recovery với `isRunningService` check). |
| **Agent 3** | **Bộ đọc tuyến cáp KML/GeoJSON/CSV & Bản đồ** | Nghiệp vụ tuyến cáp tham chiếu & bản đồ (`features/route_reference/{domain,data,providers}` + trọn vẹn `features/map/` gồm `domain`, `data`, `presentation`); bộ icon mốc bản đồ `assets/icons/*`; chọn file (`file_picker ^13.4.0`); bộ phân tích `.kml` (`xml ^7.1.0`), `.geojson` (`dart:convert`), `.csv` (`csv ^8.0.0`) chạy trong `Isolate.run`; phân loại điểm mốc (`pole`, `splice_closure`, `station`, `waypoint`); lưu cache SQLite (`reference_routes`, `reference_waypoints`); hiển thị bản đồ `flutter_map ^8.3.2` + `latlong2` + `flutter_map_cache` (MIT) + `dio_cache_interceptor` (Apache-2.0). |
| **Agent 4** | **Pipeline Camera & Watermark** | Nghiệp vụ chụp ảnh hiện trường (`features/camera/{domain,data,providers}` + `assets/fonts/Roboto-Medium.ttf`); camera tích hợp trong app (`camera ^0.11.3+1`); xử lý ảnh trong `Isolate.run` (`dart:ui` / `image ^4.13.0`) để in chìm watermark ở góc ảnh JPEG **CHỈ gồm Vĩ độ, Kinh độ và Ngày/Giờ** (tuyệt đối KHÔNG in tên tuyến hay nhãn sự cố); ghi EXIF qua `native_exif ^0.8.0`; lưu bền vững tại `getApplicationDocumentsDirectory()/patrol_photos/<patrol_id>/<photo_id>.jpg` (`path_provider ^2.1.5`); gọi `sha256_helper.dart` (của Agent 1) băm SHA-256; 2 chế độ đồng bộ (`auto` / `manual`) + luồng tiến trình; **chính sách không tự động xóa ảnh gốc** & cơ chế xóa thủ công. |
| **Agent 5** | **Giao diện & Báo cáo tiếng Việt** | Tầng trình diễn & điều phối toàn app: `lib/app.dart`, `lib/core/constants/app_strings_vi.dart`, `lib/routing/app_router.dart`; toàn bộ **8 màn hình tiếng Việt** (gồm `patrol_home_screen.dart`, `start_patrol_dialog.dart`, `route_import_sheet.dart`); toàn bộ hộp thoại xác nhận, thông báo lỗi và thanh trạng thái bằng tiếng Việt; trọn vẹn module `features/report/` (tổng hợp quãng đường, thời gian, bản đồ, danh sách ảnh, ô `"Ghi chú báo cáo tổng hợp"`, nút `"Gửi báo cáo tuần tra"`) và `features/settings/presentation/` (tần suất GPS, chế độ ảnh, chuyển đổi có kiểm tra an toàn `SupabaseStagingSyncAdapter` / `DirectServerSyncAdapter`). |

### 1.3 Nguyên tắc Điều phối Song song (Zero-Conflict Protocol)
1. **Khóa hợp đồng trước khi chia nhánh (Contract-First):** Toàn bộ chữ ký `ISyncRepository`, 9 bảng Drift, tên cột/enum, và khóa chuỗi `AppStringsVi` phải được khóa xong ở cuối Giai đoạn 1 trước khi Agent 2, 3, 4 chạy song song ở Giai đoạn 2.
2. **Sở hữu file đơn nhất (Single-Writer Rule):** Mỗi file trong `lib/` chỉ thuộc quyền ghi của **duy nhất 1 Agent**. Các Agent khác chỉ được đọc/gọi qua interface hoặc provider đã xuất.
3. **Điểm giao tiếp qua Provider & Interface:** Agent 5 không truy cập trực tiếp Drift DAO hay plugin phần cứng; Agent 5 chỉ gọi Provider của Agent 1 (`auth`, `sync`), Agent 2 (`patrol`), Agent 3 (`route_reference`, `map`), và Agent 4 (`camera`).
4. **File dùng chung cấu hình nền (`pubspec.yaml`, `AndroidManifest.xml`, `Info.plist`, `app_strings_vi.dart`):**
   - `pubspec.yaml`, `AndroidManifest.xml`, `Info.plist` được **Agent 1** khai báo đầy đủ quyền/phụ thuộc ngay tại **Giai đoạn 0** (có rà soát checklist từ Agent 2, 3, 4, 5) để các Agent không sửa đè lên file cấu hình hệ thống trong Giai đoạn 2.
   - `app_strings_vi.dart` do **Agent 5** sở hữu toàn quyền; nếu Agent 2/3/4 cần thêm thông báo lỗi mới, gửi yêu cầu hằng số cho Agent 5 cập nhật tập trung.

### 1.4 Ma trận Sở hữu Thư mục & File (File Ownership Matrix)

| Đường dẫn thư mục / File mục tiêu | Agent sở hữu (Quyền ghi) | Agent đọc / phụ thuộc | Mục đích & Nội dung chính |
|---|---|---|---|
| `pubspec.yaml`, `analysis_options.yaml` | **Agent 1** | Tất cả (2, 3, 4, 5) | Khai báo Flutter `3.44.2`, Dart `3.12.2`, toàn bộ dependencies chuẩn và dev_dependencies (`drift_dev`, `riverpod_generator`). |
| `assets/config/default_env.json` | **Agent 1** | Agent 5 (`settings`) | Cấu hình môi trường mẫu không chứa secret thật (URL mặc định, tile template). |
| `assets/icons/*` (`marker_pole.png`, `marker_splice.png`, `marker_station.png`, `marker_photo.png`) | **Agent 3** | Agent 5 | Bộ icon marker cho cột, măng xông, trạm và ghim ảnh trên `PatrolMapView`. |
| `assets/fonts/Roboto-Medium.ttf` | **Agent 4** | Agent 5 | Font Unicode hỗ trợ đầy đủ dấu tiếng Việt khi render watermark trên ảnh JPEG. |
| `android/app/src/main/AndroidManifest.xml`, `ios/Runner/Info.plist` | **Agent 1** *(ghi chính tại GĐ0; Agent 2 rà soát checklist)* | Agent 2, 3, 4, 5 | Quyền `ACCESS_FINE_LOCATION`, `ACCESS_BACKGROUND_LOCATION`, `FOREGROUND_SERVICE_LOCATION`, `CAMERA`; iOS `UIBackgroundModes: location`, `NSLocation*` & `NSCameraUsageDescription` tiếng Việt. |
| `lib/main.dart`, `lib/bootstrap.dart` | **Agent 1** | Agent 5 | Khởi tạo `WidgetsFlutterBinding`, `DriftIsolate`, `SecureStorage`, `FlutterForegroundTask`, `ProviderScope(retry: (count, error) => null)`. |
| `lib/app.dart`, `lib/routing/app_router.dart` | **Agent 5** | Agent 1 | `MaterialApp.router` (`locale: Locale('vi', 'VN')`), `go_router` với guard phiên đăng nhập ngoại tuyến. |
| `lib/core/config/*` (`app_env.dart`, `sync_config_provider.dart`) | **Agent 1** | Agent 5 (`settings`) | Cấu hình Supabase URL/AnonKey, chế độ `sync_adapter_mode`, `direct_server_base_url`. |
| `lib/core/constants/tracking_defaults.dart` | **Agent 1** | Agent 2, 4 | Hằng số `10s`, `15.0m`, kích thước lô GPS, backoff retry. |
| `lib/core/constants/app_strings_vi.dart` | **Agent 5** | Tất cả (1, 2, 3, 4) | Toàn bộ chuỗi giao diện, nhãn nút, thông báo foreground service, dialog lỗi/xác nhận tiếng Việt. |
| `lib/core/database/` (`app_database.dart`, `app_database.g.dart`, `connection/`, `tables/` 9 bảng, `daos/` 8 DAOs) | **Agent 1** | Agent 2, 3, 4, 5 | Drift 9 bảng (`technician_sessions`, `app_settings`, `reference_routes`, `reference_waypoints`, `patrol_sessions`, `gps_points`, `patrol_photos`, `patrol_reports`, `sync_outbox`), **8 DAOs** chuẩn (`TechnicianSessionDao`, `AppSettingsDao`, `ReferenceRouteDao`, `PatrolSessionDao`, `GpsPointDao`, `PatrolPhotoDao`, `PatrolReportDao`, `SyncOutboxDao`), WAL + `DriftIsolate`. |
| `lib/core/network/*`, `lib/core/security/*` | **Agent 1** | Agent 3 (`dio`), 5 | `connectivity_monitor.dart`, `dio_client_factory.dart`, `supabase_client_provider.dart`, `secure_storage_service.dart`. |
| `lib/core/sync/` (`domain/`, `data/adapters/`, `data/mappers/`, `application/sync_coordinator.dart`, `presentation/`) | **Agent 1** | Agent 2, 4, 5 | `ISyncRepository`, `SupabaseStagingSyncAdapter`, `DirectServerSyncAdapter`, `SyncPayloadMapper`, `SyncCoordinator`. |
| `lib/core/utils/geo_math.dart`, `lib/core/utils/sha256_helper.dart` | **Agent 1** | Agent 2 (`geo_math`), Agent 4 (`sha256_helper`) | `geo_math.dart` (tính khoảng cách Haversine); `sha256_helper.dart` (tính SHA-256 cho JPEG, do **Agent 4** gọi tiêu thụ). |
| `lib/core/theme/app_theme.dart`, `lib/core/utils/vi_formatters.dart` | **Agent 5** | Tất cả (1, 2, 3, 4) | Giao diện Material 3 độ tương phản cao ngoài trời (`app_theme.dart`) và định dạng `dd/MM/yyyy HH:mm:ss`, `km/m` tiếng Việt (`vi_formatters.dart`). |
| `lib/features/auth/domain/*`, `lib/features/auth/data/*`, `lib/features/auth/presentation/providers/*` | **Agent 1** | Agent 2, 5 | Đăng nhập Supabase/Direct, lưu phiên offline `technician_sessions` + `flutter_secure_storage`, tự gắn `technician_id`/`email`/`name`. |
| `lib/features/auth/presentation/screens/login_screen.dart` | **Agent 5** | Agent 1 | Màn hình 1: `Đăng nhập` (`/login`) + nút `"Tiếp tục phiên ngoại tuyến"`. |
| `lib/features/patrol/domain/*`, `lib/features/patrol/data/*`, `lib/features/patrol/presentation/providers/*` | **Agent 2** | Agent 4, 5 | `patrol_foreground_task_handler.dart`, `gps_dual_trigger_filter.dart` (`10s \|\| 15m`), `segment_index`, Haversine, hàng đợi `gps_points`, crash recovery. |
| `lib/features/patrol/presentation/screens/*` (`patrol_home_screen.dart`, `active_patrol_screen.dart`), `lib/features/patrol/presentation/widgets/*` (`start_patrol_dialog.dart`, `sync_queue_banner.dart`) | **Agent 5** | Agent 2, 3, 4 | Màn hình 2 (`patrol_home_screen.dart`: `Tuần tra cáp quang` `/home`) & Màn hình 3 (`active_patrol_screen.dart`: `Đang tuần tra` `/patrol/active`), form `start_patrol_dialog.dart`, `sync_queue_banner.dart`. *(Khớp 1-1 với `01` §2.1).* |
| `lib/features/route_reference/domain/*`, `data/*`, `presentation/providers/*` | **Agent 3** | Agent 5 | Parser `.kml`/`.geojson`/`.csv` trong `Isolate.run`, phân loại `pole`/`splice_closure`/`station`/`waypoint`, cache SQLite. |
| `lib/features/route_reference/presentation/widgets/route_import_sheet.dart` | **Agent 5** | Agent 3 *(cung cấp `route_reference_provider.dart`)* | Bottom sheet tiếng Việt `"Nạp tuyến cáp tham chiếu (Tùy chọn)"` do **Agent 5 sở hữu ghi duy nhất**, gọi tiêu thụ `route_reference_provider.dart` của Agent 3. |
| `lib/features/map/*` (`domain/entities/map_viewport_state.dart`, `data/*`, `presentation/*` gồm `map_overlay_provider.dart`, `patrol_map_view.dart`) | **Agent 3** | Agent 5 | Toàn bộ module bản đồ: `map_viewport_state.dart`, `offline_tile_provider.dart` (`flutter_map_cache` + `dio_cache_interceptor`), `map_overlay_provider.dart`, widget `PatrolMapView`. |
| `lib/features/camera/domain/*`, `lib/features/camera/data/*`, `lib/features/camera/presentation/providers/*` | **Agent 4** | Agent 5 | `watermark_processor.dart` (`Isolate.run` chỉ Vĩ độ/Kinh độ + Ngày/Giờ), `exif_writer_service.dart` (`native_exif`), `photo_storage_service.dart` (`Documents/patrol_photos/`), `photo_queue_provider.dart`, `photo_sync_progress_provider.dart`. |
| `lib/features/camera/presentation/screens/*`, `lib/features/camera/presentation/widgets/*` | **Agent 5** | Agent 4 | Màn hình 4 (`Chụp ảnh hiện trường` `/patrol/camera`), Màn hình 5 (`Quản lý ảnh & Đồng bộ` `/patrol/photos`), `photo_sync_bar.dart` (`Đồng bộ ảnh ngay` + progress bar + xóa thủ công). |
| `lib/features/report/*` (toàn bộ `domain/`, `data/`, `presentation/`) | **Agent 5** | Agent 1, 2, 4 | Màn hình 6 (`Tổng hợp kết quả tuần tra` `/patrol/summary`), Màn hình 8 (`Lịch sử tuần tra` `/history`), `patrol_reports`, nút `"Gửi báo cáo tuần tra"`. |
| `lib/features/settings/domain/*` (`app_settings_entity.dart`), `lib/features/settings/data/*` (`settings_repository_impl.dart`) | **Agent 1** | Agent 2, 4, 5 | Thực thể `AppSettingsEntity` và `SettingsRepositoryImpl` đọc/ghi bảng `app_settings` & `flutter_secure_storage` (token Direct Server), đồng bộ `sync_adapter_mode`. |
| `lib/features/settings/presentation/*` (`settings_provider.dart`, `settings_screen.dart`) | **Agent 5** | Agent 1, 2, 4 | Màn hình 7 (`Cài đặt` `/settings`): cấu hình `gps_interval_sec`, `gps_distance_filter_m`, `photo_sync_mode`, chuyển đổi có kiểm tra an toàn `SupabaseStagingSyncAdapter` / `DirectServerSyncAdapter`. |
| `supabase/` (SQL DDL, RLS, Webhook trigger, Edge Function `cleanup-patrol`) & `mock_server/` | **Agent 1** | Agent 5 (E2E) | Schema PostgreSQL (`patrol_sessions`, `gps_points`, `patrol_photos`, `patrol_reports`), bucket `patrol-photos`, webhook `completed`, script test mock Server nội bộ. |
| `test/` (unit, widget, integration theo cấu trúc feature) | **Agent 1–5** *(mỗi Agent sở hữu các file test của miền mình; Agent 5 chủ trì widget & E2E)* | Tất cả | Bộ test tự động không đụng chạm code của Agent khác. |

---

## 2. Lộ trình Triển khai Từng Giai đoạn (Phased Implementation Roadmap)

### Giai đoạn 0: Khởi tạo & Hợp đồng nền (Foundation & Platform Setup)

- **Đầu vào (Prerequisites):**
  - Bộ 4 tài liệu thiết kế (`01` đến `04`) đã được người dùng/trưởng nhóm phê duyệt chính thức.
  - Môi trường phát triển cài đặt sẵn Flutter `3.44.2` (stable) và Dart `3.12.2`, Android SDK & Xcode.
- **Đầu việc chi tiết theo từng Agent:**
  - **Agent 1:**
    - Khởi tạo dự án Flutter (`flutter create`), cấu hình `pubspec.yaml` với đầy đủ các gói đã khóa (`flutter_riverpod ^3.0.3`, `riverpod_annotation`, `riverpod_generator`, `drift ^2.35.3`, `drift_flutter`, `drift_dev ^2.35.2`, `flutter_secure_storage ^10.2.0`, `geolocator ^14.1.2`, `flutter_foreground_task ^11.0.2`, `connectivity_plus ^7.3.2`, `flutter_map ^8.3.2`, `latlong2`, `flutter_map_cache`, `dio_cache_interceptor`, `file_picker ^13.4.0`, `xml ^7.1.0`, `csv ^8.0.0`, `camera ^0.11.3+1`, `image ^4.13.0`, `native_exif ^0.8.0`, `path_provider ^2.1.5`, `supabase_flutter ^2.18.3`, `dio ^5.8.0`).
    - Tạo cấu trúc thư mục rỗng chuẩn Clean Architecture (`core/`, `features/`, `routing/`) và `ProviderScope(retry: (count, error) => null)` trong `main.dart`.
    - Cấu hình nền tảng **Android** (`AndroidManifest.xml`): khai báo `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`, `ACCESS_BACKGROUND_LOCATION`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_LOCATION`, `WAKE_LOCK`, `INTERNET`, `ACCESS_NETWORK_STATE`, `CAMERA`, và service `flutter_foreground_task` với `android:foregroundServiceType="location"`.
    - Cấu hình nền tảng **iOS** (`Info.plist`): bật `UIBackgroundModes` (`location`), khai báo đầy đủ 3 chuỗi quyền tiếng Việt (`NSLocationWhenInUseUsageDescription`, `NSLocationAlwaysAndWhenInUseUsageDescription`, `NSCameraUsageDescription`).
    - Dựng môi trường giả lập: script SQL tạo 4 bảng Supabase Staging (`public.patrol_sessions`, `public.gps_points`, `public.patrol_photos`, `public.patrol_reports`), bucket `patrol-photos`, RLS policies, Database Webhook trigger (`AFTER UPDATE WHEN OLD.status IS DISTINCT FROM 'completed' AND NEW.status = 'completed'`), và mock REST server cục bộ mô phỏng `DirectServerSyncAdapter` (`/auth/login`, `/auth/refresh`, `/patrols/{patrol_id}`, `/gps-batch`, `/photos`, `/submit`, `/health`).
  - **Agent 2, Agent 3, Agent 4:**
    - Rà soát `pubspec.yaml`, `AndroidManifest.xml`, `Info.plist` do Agent 1 tạo để xác nhận không thiếu quyền hoặc plugin phiên bản tương thích Android/iOS.
  - **Agent 5:**
    - Khởi tạo khung `lib/core/theme/app_theme.dart` (Material 3 tương phản cao cho môi trường ngoài trời) và khung danh mục hằng số `lib/core/constants/app_strings_vi.dart`.
- **Đầu ra (Deliverables):**
  - Skeleton dự án build thành công trên Android Emulator & iOS Simulator.
  - `AndroidManifest.xml`, `Info.plist`, `pubspec.yaml` hoàn chỉnh và được đóng băng.
  - Bộ script Supabase staging + mock server REST nội bộ chạy được ở local/staging.
- **Tiêu chí nghiệm thu (Exit Gate Criteria):**
  - `flutter pub get` và `flutter analyze` đạt `0` lỗi trên cả Android và iOS.
  - App chạy lên được màn hình placeholder tiếng Việt; kiểm tra `Info.plist` và `AndroidManifest.xml` chứa đủ quyền GPS nền, Foreground Service và Camera.

---

### Giai đoạn 1: Xương sống Dữ liệu & Định danh (Data Backbone, Sync Adapters & Offline Auth)

- **Đầu vào (Prerequisites):**
  - Hoàn tất Giai đoạn 0; bảng thiết kế 9 bảng SQLite (`02_luoc_do_sqlite.md`) và hợp đồng JSON (`03_hop_dong_json_va_luong_webhook.md`) làm chuẩn đối chiếu.
- **Đầu việc chi tiết theo từng Agent:**
  - **Agent 1:**
    - Cài đặt **Drift 9 bảng** chuẩn: `technician_sessions`, `app_settings`, `reference_routes`, `reference_waypoints`, `patrol_sessions`, `gps_points`, `patrol_photos`, `patrol_reports`, `sync_outbox` cùng toàn bộ khóa ngoại (`ON DELETE CASCADE` / `SET NULL`), chỉ mục và `MigrationStrategy`.
    - Cấu hình `database_connection.dart` & `background_db_bridge.dart` dùng SQLite **WAL mode** và **`DriftIsolate`** (đăng ký `SendPort` qua `IsolateNameServer` để background GPS isolate ghi trực tiếp mà không gặp lỗi `SQLITE_BUSY`); đồng thời lưu `db_path` qua `FlutterForegroundTask.saveData()`, gọi `DartPluginRegistrant.ensureInitialized()` trong background isolate, đặt timeout kết nối ngắn (`~1s`) và tự gọi `IsolateNameServer.removePortNameMapping('fiber_patrol_db_port')` trước khi spawn fallback nếu gặp dead `SendPort`.
    - Xây dựng đầy đủ **8 DAOs** với `.watch()` stream khớp 1-1 với `01_cau_truc_du_an_va_kien_truc.md`: `TechnicianSessionDao`, `AppSettingsDao`, `ReferenceRouteDao` *(bao phủ cả `reference_routes` và `reference_waypoints`)*, `PatrolSessionDao`, `GpsPointDao`, `PatrolPhotoDao`, `PatrolReportDao`, `SyncOutboxDao`.
    - Cài đặt `secure_storage_service.dart` (`flutter_secure_storage`) lưu JWT/Refresh Token và Bearer Token cho Direct Server.
    - Định nghĩa interface `ISyncRepository` (`upsertPatrolSession`, `pushGpsPointsBatch`, `uploadPhoto`, `submitCompletedReport`, `pingServer`) và triển khai song song 2 adapter:
      - `SupabaseStagingSyncAdapter` (mặc định): ánh xạ `active` -> `in_progress`, `completed` -> kích hoạt Webhook, upload ảnh vào `<technician_id>/<patrol_id>/<id>.jpg`.
      - `DirectServerSyncAdapter` (dự phòng): dùng `dio` gọi `PUT /patrols/{patrol_id}`, `POST /patrols/{patrol_id}/gps-batch`, `POST /patrols/{patrol_id}/photos`, `POST /patrols/{patrol_id}/submit`, `GET /health`.
    - Cài đặt `SyncCoordinator`, `SyncPayloadMapper` & `syncRepositoryProvider` (chuyển adapter qua `app_settings.sync_adapter_mode`), kèm 2 chốt an toàn: (1) Bước 1 (`upsertPatrolSession`) bắt buộc clamp trạng thái local `'active' | 'ended_local' | 'completed'` -> `'in_progress'` (hoặc `'paused'`) — chỉ Bước 4 (`submitCompletedReport`) mới được gửi remote `status = 'completed'`; (2) khi đã tồn tại bản ghi `patrol_reports` / `patrol_complete`, `SyncCoordinator` tự động xả ảnh của phiên đó ở Bước 3 kể cả khi `photo_sync_mode == 'manual'`.
    - Cài đặt `features/auth/` (domain + data + `auth_provider.dart`) và `features/settings/{domain,data}` (`AppSettingsEntity`, `SettingsRepositoryImpl`) hỗ trợ Feature A: đăng nhập Email/Mật khẩu qua Supabase Auth (hoặc Direct `/auth/login`), lưu `technician_sessions`, cho phép mở app & tuần tra khi ngoại tuyến bằng phiên đã lưu, tự động gắn `technician_id`, `technician_email`, `technician_name`.
  - **Agent 5:**
    - Hoàn thiện `app_strings_vi.dart` cho luồng Đăng nhập, Cài đặt ban đầu và các thông báo lỗi auth/mạng tiếng Việt.
    - Xây dựng `lib/app.dart`, `lib/routing/app_router.dart` (guard điều hướng không chặn người dùng khi mất mạng nếu `technician_sessions.is_active == 1`).
    - Xây dựng Màn hình 1: `login_screen.dart` (`Đăng nhập`, nút `"Tiếp tục phiên ngoại tuyến (<tên kỹ thuật viên>)`").
- **Đầu ra (Deliverables):**
  - Tầng Drift 9 bảng + code generated (`*.g.dart`), bộ DAOs, `ISyncRepository` + 2 adapter + `SyncCoordinator`.
  - Luồng Đăng nhập & Phiên ngoại tuyến (Feature A) hoạt động đầu-cuối trên giao diện tiếng Việt.
- **Tiêu chí nghiệm thu (Exit Gate Criteria):**
  - Chạy `dart run build_runner build --delete-conflicting-outputs` sạch lỗi.
  - Unit test chứng minh: (1) 9 bảng Drift tạo đủ cột/chỉ mục theo `PROJECT.md`; (2) chuyển đổi `syncRepositoryProvider` giữa `SupabaseStagingSyncAdapter` và `DirectServerSyncAdapter` chỉ qua thay đổi `app_settings`; (3) mở app ở chế độ máy bay (tắt mạng) vẫn khôi phục đúng `technician_id`, `technician_email`, `technician_name`.

---

### Giai đoạn 2: Nghiệp vụ Lõi Song song (Parallel Core Feature Streams — Agent 2, 3, 4)

*Ở giai đoạn này, **Agent 2, Agent 3 và Agent 4 làm việc hoàn toàn song song và độc lập**, chỉ giao tiếp với `core/database/` (DAOs) và `core/sync/` (`SyncCoordinator`, `ISyncRepository`) đã khóa từ Giai đoạn 1.*

- **Đầu vào (Prerequisites):**
  - Giai đoạn 1 vượt qua Exit Gate; các bảng Drift, DAOs, `SyncCoordinator` và `AppStringsVi` sẵn sàng.
- **Đầu việc chi tiết theo từng Agent:**
  - **Luồng A — Agent 2 (Dịch vụ GPS chạy ngầm & Hàng đợi Offline — Feature C):**
    - Triển khai `patrol_foreground_task_handler.dart` dùng `geolocator` + `flutter_foreground_task` (hiển thị thông báo bền vững tiếng Việt: `"FiberPatrol — Đang tuần tra tuyến <route_code>"` / `"Đã tạm dừng tuần tra"`).
    - Triển khai `gps_dual_trigger_filter.dart`: cấu hình `distanceFilter: 0` ở tầng OS stream để không bỏ lỡ mẫu thời gian, sau đó lọc kép theo quy tắc **`(Δt >= gps_interval_sec) || (haversineMeters >= gps_distance_filter_m)`** (mặc định `10s || 15m`).
    - Quản lý vòng đời phiên (`active` -> `paused` <-> `active` -> `ended_local`): tăng `current_segment_index` mỗi lần bấm `Tiếp tục` để tách đoạn lộ trình; cập nhật `active_duration_sec` và `total_distance_m` (dùng `geo_math.dart` Haversine, loại trừ nhảy vọt qua lúc tạm dừng).
    - Ghi mọi điểm GPS thô (`latitude`, `longitude`, `altitude`, `accuracy`, `speed`, `timestamp` UTC ISO-8601, `id = client_point_id` UUID v4) vào `gps_points` qua `DriftIsolate` với `sync_status = 'pending'`.
    - Lắng nghe `connectivity_plus` qua `connectivity_monitor.dart` để kích hoạt `SyncCoordinator` đẩy lô (`pushGpsPointsBatch` 50–200 điểm/lô, idempotent) khi có mạng trở lại.
    - Cài đặt **Crash Recovery**: khi mở lại app mà `patrol_sessions.status == 'active'`, bắt buộc kiểm tra `await FlutterForegroundTask.isRunningService`:
      - Nếu `isRunningService == false` (tiến trình GPS nền thực sự đã bị OS kill): tăng `current_segment_index + 1` và khởi động lại foreground tracking nối tiếp `sequence_no` không mất điểm đã lưu.
      - Nếu `isRunningService == true` (chỉ UI engine bị giải phóng còn Foreground Service vẫn chạy liên tục): gắn kết lại phiên hiện hành mà **không** tách thêm `segment_index`, đồng thời xử lý fallback nếu `SendPort` cũ bị dead (`removePortNameMapping` + đọc `db_path` đã lưu).
  - **Luồng B — Agent 3 (Bộ đọc tuyến cáp KML/GeoJSON/CSV & Bản đồ — Feature B):**
    - Cài đặt `route_parser_factory.dart` và 3 parser chạy trong **`Isolate.run`**:
      - `kml_route_parser.dart` (`xml ^7.1.0`): đọc `<LineString>`, `<MultiGeometry>`, `<Placemark>` (`<Point>`, `<name>`, `<description>`), tự động chuẩn hóa tọa độ từ `[lng, lat, alt]` sang `(latitude, longitude)` và phân loại `waypoint_type` thành `'pole' | 'splice_closure' | 'station' | 'waypoint'`.
      - `geojson_route_parser.dart` (`dart:convert`): đọc `FeatureCollection`, `Feature`, `LineString`, `MultiLineString`, `Point`; chuẩn hóa `[lng, lat]` -> `(latitude, longitude)`.
      - `csv_route_parser.dart` (`csv ^8.0.0`): tự bỏ UTF-8 BOM, nhận diện dấu phân cách (`,` / `;` / `\t`), khớp không phân biệt hoa/thường cột `lat`/`latitude`/`vi_do`, `lng`/`lon`/`longitude`/`kinh_do`, và cột tùy chọn `name`/`stt`/`note`/`type`; nếu có `stt` dạng số thì sắp xếp tăng dần trước khi nối polyline + tạo waypoint markers.
    - Lưu cache vào `reference_routes` & `reference_waypoints` trong SQLite để dùng hoàn toàn khi mất mạng.
    - Cài đặt `offline_tile_provider.dart` (`flutter_map_cache` + `dio_cache_interceptor`) với `urlTemplate` cấu hình được.
    - Xây dựng widget `PatrolMapView` (`flutter_map ^8.3.2` + `latlong2`): hiển thị đồng thời polyline tuyến tham chiếu (nét đứt), markers điểm mốc (`Cột`, `Măng xông`, `Trạm`), lộ trình GPS đang ghi phân tách theo `segment_index` (không nối đường thẳng qua đoạn tạm dừng), các pin ảnh chụp, và nút `"Về vị trí hiện tại"`.
  - **Luồng C — Agent 4 (Pipeline Camera & Watermark — Feature D):**
    - Xây dựng `photo_storage_service.dart` (`path_provider`): lưu file JPEG vào `getApplicationDocumentsDirectory()/patrol_photos/<patrol_id>/<photo_id>.jpg` (tuyệt đối không lưu trong thư mục cache/temp).
    - Xây dựng `watermark_processor.dart` chạy trong **`Isolate.run`**: in chìm một khung bán trong suốt ở góc ảnh JPEG **CHỈ gồm thông tin `Vĩ độ`, `Kinh độ` và `Ngày/Giờ` (`dd/MM/yyyy HH:mm:ss`)**; **nghiêm cấm** in mã tuyến, tên tuyến, tên kỹ thuật viên hay nhãn sự cố lên ảnh.
    - Thực thi **Chính sách bảo vệ tọa độ chụp ảnh (Zero-GPS-Fix Guard)**: chỉ cho phép chụp/lưu ảnh khi có tọa độ live hợp lệ hoặc fallback sang tọa độ hợp lệ gần nhất của phiên (`gps_points` / `getLastKnownPosition()`). Nếu cả hai đều chưa có (ví dụ vừa bắt đầu phiên trong hầm cáp chưa có fix GPS), **nghiêm cấm** ghi tọa độ giả `(0.0, 0.0)` (Null Island) vào watermark, EXIF hay `patrol_photos`; chặn lưu và phát tín hiệu hiển thị cảnh báo tiếng Việt.
    - Xây dựng `exif_writer_service.dart` (`native_exif ^0.8.0`): ghi `GPSLatitude`, `GPSLatitudeRef`, `GPSLongitude`, `GPSLongitudeRef`, `GPSAltitude`, `DateTimeOriginal` vào file JPEG **sau khi** đã in watermark (tránh bị bước nén lại JPEG làm mất EXIF). Gọi `sha256_helper.dart` (Agent 1) tính `file_sha256` và `file_size_bytes`.
    - Cài đặt `photo_repository_impl.dart`, `photo_queue_provider.dart`, `photo_sync_progress_provider.dart` hỗ trợ 2 chế độ từ `app_settings.photo_sync_mode`:
      - `'auto'`: tự động đẩy qua `SyncCoordinator` khi có mạng.
      - `'manual'`: giữ `sync_status = 'pending'`, cung cấp stream đếm số ảnh chờ & hàm `"Đồng bộ ảnh ngay"` phát tiến trình (`sent / total`).
    - Thực thi **Chính sách không tự xóa ảnh gốc**: khi đồng bộ thành công chỉ cập nhật `sync_status = 'synced'` (`local_file_deleted = 0`); chỉ xóa file vật lý khi người dùng chọn xóa thủ công và cập nhật `local_file_deleted = 1`.
  - **Agent 1 & Agent 5 (Hỗ trợ song song trong GĐ2):**
    - Agent 1: tối ưu hóa truy vấn batch `SyncOutboxDao`, viết integration harness test giao tiếp giữa 2 adapter với mock server.
    - Agent 5: dựng sẵn giao diện khung cho các màn hình 2–8 dùng fake/interface provider để sẵn sàng ghép nối ở GĐ3.
- **Đầu ra (Deliverables):**
  - 3 module độc lập chạy tốt trên thiết bị thật/emulator: Background GPS + hàng đợi SQLite (Agent 2), Parser KML/GeoJSON/CSV + `PatrolMapView` (Agent 3), Pipeline Camera -> Watermark -> EXIF -> Queue (Agent 4).
- **Tiêu chí nghiệm thu (Exit Gate Criteria):**
  - Unit & integration test của từng luồng đạt 100% pass:
    - Bộ lọc kép GPS kích hoạt đúng theo `10s || 15m`; `segment_index` tăng đúng khi Resume.
    - KML/GeoJSON đổi đúng `[lng, lat]` -> `(lat, lng)`; CSV thiếu `stt` vẫn nối tuyến theo thứ tự dòng.
    - Ảnh đầu ra kiểm tra bằng `native_exif` có đủ EXIF GPS/DateTime; chuỗi `watermark_text` và ảnh thực tế chỉ có Vĩ độ/Kinh độ + Ngày/Giờ; đồng bộ thành công giữ nguyên file tại `Documents/patrol_photos/`.

---

### Giai đoạn 3: Tích hợp Toàn trình, Báo cáo Tổng hợp & UI Tiếng Việt (End-to-End Integration)

- **Đầu vào (Prerequisites):**
  - Toàn bộ providers và services của Agent 1, 2, 3, 4 hoàn thành Giai đoạn 2.
- **Đầu việc chi tiết theo từng Agent:**
  - **Agent 5 (Chủ trì GĐ3):**
    - Ghép nối hoàn chỉnh **8 màn hình tiếng Việt** với providers thật:
      1. `Đăng nhập` (`/login` — `login_screen.dart`)
      2. `Tuần tra cáp quang` (`/home` — `patrol_home_screen.dart`): chọn tuyến tham chiếu (`route_import_sheet.dart`), nhập `Mã tuyến / Tên đợt tuần tra`, `Ghi chú ban đầu`, nút `Bắt đầu tuần tra`.
      3. `Đang tuần tra` (`/patrol/active` — `active_patrol_screen.dart`): thanh thông số trực tiếp (`Đang ghi GPS` / `Đang tạm dừng`, `Quãng đường`, `Thời gian`, `Độ chính xác GPS`, `Chờ đồng bộ: N tọa độ`), tích hợp `PatrolMapView` (Agent 3), nút `Tạm dừng`/`Tiếp tục`, `Chụp ảnh hiện trường`, `Kết thúc tuần tra`, và `photo_sync_bar.dart` (chuyển đổi `Tự động` / `Thủ công`, `"Đồng bộ ảnh ngay"` + thanh tiến trình).
      4. `Chụp ảnh hiện trường` (`/patrol/camera` — `in_app_camera_screen.dart`): khung ngắm camera trong app, huy hiệu trạng thái GPS, vô hiệu hóa nút chụp / hiện cảnh báo `"Chưa có tọa độ GPS hợp lệ — vui lòng chờ định vị trước khi chụp ảnh"` khi chưa có cả live fix lẫn last-known fix (tuyệt đối không ghi `(0.0, 0.0)`), nút `Chụp ảnh`, xem trước watermark + nhập `Ghi chú ảnh (tùy chọn)`, nút `Chụp lại` / `Lưu ảnh`.
      5. `Quản lý ảnh & Đồng bộ` (`/patrol/photos` — `photo_manager_screen.dart`): bộ lọc trạng thái (`Chờ đồng bộ`, `Đang tải lên`, `Đã đồng bộ`, `Lỗi đồng bộ`), chọn nhiều ảnh đã đồng bộ và nút `"Xóa ảnh đã chọn khỏi máy"` kèm hộp thoại xác nhận tiếng Việt.
      6. `Tổng hợp kết quả tuần tra` (`/patrol/summary` — `patrol_summary_screen.dart` — **Feature E**): thẻ định danh kỹ thuật viên (tự gắn từ phiên), tổng quãng đường, thời gian thực hiện, bản đồ lộ trình đầy đủ, danh sách ảnh đã chụp, ô nhập **`Ghi chú báo cáo tổng hợp`**, và nút **`"Gửi báo cáo tuần tra"`**.
      7. `Cài đặt` (`/settings` — `settings_screen.dart`): chỉnh `gps_interval_sec`, `gps_distance_filter_m`, `photo_sync_mode`, chuyển đổi **`SupabaseStagingSyncAdapter`** <-> **`DirectServerSyncAdapter`** (nhập Base URL + Bearer Token + nút `Kiểm tra kết nối`), kèm **Mid-Session Adapter Switch Guard**: chặn chuyển adapter khi `sync_outbox` còn mục `pending`/`in_progress`/`failed` hoặc `technician_sessions.auth_provider` không khớp máy chủ đích, hiển thị cảnh báo tiếng Việt yêu cầu đồng bộ hết hàng đợi và đăng nhập lại đúng máy chủ đích; nút `Đăng xuất`.
      8. `Lịch sử tuần tra` (`/history` — `patrol_history_screen.dart`): trạng thái `Đã gửi báo cáo`, `Chờ gửi báo cáo`, `Đang tuần tra`, `Lỗi đồng bộ` + nút `Gửi lại`.
    - Triển khai `features/report/` (`BuildPatrolSummaryUseCase`, `SubmitPatrolReportUseCase`, `ReportRepositoryImpl`):
      - Lưu bản ghi vào bảng `patrol_reports` với đầy đủ snapshot (`technician_id`, `technician_email`, `technician_name`, `gps_point_count`, `photo_count`, `summary_note`, `submitted_at`).
      - Kiểm tra nếu đang ở chế độ ảnh thủ công (`manual`) và còn ảnh `pending` khi **trực tuyến**: hiển thị hộp thoại tiếng Việt `"Còn ảnh chưa đồng bộ"` với lựa chọn `"Đồng bộ ảnh & Gửi báo cáo"` hoặc `"Đóng"`.
      - Kiểm tra nếu đang **ngoại tuyến**: lưu trạng thái chờ gửi (`patrol_reports` + `sync_outbox` `patrol_complete`), đánh dấu các ảnh `pending` của phiên đó là **được ủy quyền gửi theo báo cáo** (report-authorized) để `SyncCoordinator` tự động xả ở Bước 3 ngay khi có sóng mà không bị kẹt ở chế độ `manual`, đồng thời hiện thông báo `"Không có kết nối mạng. Báo cáo tuần tra đã được lưu cục bộ và sẽ tự động gửi khi thiết bị có sóng trở lại."`.
    - Rà soát 100% hộp thoại xác nhận/lỗi tiếng Việt (`Kết thúc tuần tra?`, `Xóa ảnh khỏi điện thoại?`, lỗi đọc file `.kml`/`.geojson`/`.csv`, cảnh báo phiên đăng nhập hết hạn khi ngoại tuyến, cảnh báo chưa có tọa độ GPS khi chụp ảnh, cảnh báo chặn chuyển adapter giữa phiên).
  - **Agent 1:**
    - Tinh chỉnh thứ tự xử lý trong `SyncCoordinator` (`patrol_start` -> `gps_batch` -> `photo` -> `patrol_complete`): (1) Bước 1 (`upsertPatrolSession`) bắt buộc clamp trạng thái local `'ended_local' | 'completed'` về `'in_progress'` để không kích hoạt sớm Webhook Supabase hoặc gây `409 Conflict` trên Direct Server; (2) Bước 3 tự động xả ảnh đã được ủy quyền bởi `patrol_reports` dù `photo_sync_mode == 'manual'`; (3) chỉ Bước 4 (`submitCompletedReport`) mới chuyển remote `status = 'completed'` sau khi toàn bộ `gps_points` và `patrol_photos` đã lên Server/Supabase đầy đủ.
  - **Agent 2, 3, 4:**
    - Hỗ trợ sửa lỗi tích hợp phát sinh khi ghép vào màn hình thật (tối ưu hiệu năng map polyline dài, camera lifecycle khi chuyển route, cập nhật badge realtime).
- **Đầu ra (Deliverables):**
  - Ứng dụng hoàn chỉnh 8 màn hình tiếng Việt, luồng nghiệp vụ khép kín từ A -> B -> C -> D -> E.
- **Tiêu chí nghiệm thu (Exit Gate Criteria):**
  - Thực hiện thành công kịch bản End-to-End giả lập từ Đăng nhập -> Nạp tuyến -> Ghi GPS -> Chụp ảnh -> Tổng hợp -> `"Gửi báo cáo tuần tra"` trên cả 2 chế độ adapter.
  - Rà soát toàn bộ giao diện và thông báo hệ thống: 0 chuỗi tiếng Anh thô lộ ra cho người dùng cuối.

---

### Giai đoạn 4: Tích hợp Cloud/Server & Kiểm thử E2E / UAT Hiện trường

- **Đầu vào (Prerequisites):**
  - Hoàn tất Giai đoạn 3; có môi trường Supabase Staging (hoặc Supabase local CLI) và Server nội bộ (hoặc bản dựng staging nhận Webhook & Direct REST API).
- **Đầu việc chi tiết theo từng Agent:**
  - **Agent 1 (Chủ trì tích hợp Cloud/Server):**
    - Kiểm thử luồng **`SupabaseStagingSyncAdapter` -> Database Webhook -> Internal Server Pull -> Cleanup**:
      1. App đẩy `patrol_sessions` (`in_progress`), lô `gps_points`, ảnh JPEG lên bucket `patrol-photos`, và cập nhật `status = 'completed'`.
      2. Trigger `AFTER UPDATE` bắn Webhook JSON `event_type: "patrol.completed"` kèm header `X-Webhook-Signature` HMAC-SHA256.
      3. Server nội bộ xác thực HMAC, kéo `patrol_sessions`, `gps_points`, `patrol_photos`, tải ảnh từ Storage, kiểm tra **`SHA-256(bytes) == file_sha256`** và kiểm đếm đủ `gps_point_count` & `photo_count`.
      4. Sau khi commit thành công vào DB nội bộ, Server gọi API dọn dữ liệu tạm đúng thứ tự: **xóa Storage objects (`DELETE /storage/v1/object/patrol-photos`) trước**, sau đó **cascade delete `patrol_sessions` (`DELETE /rest/v1/patrol_sessions?id=eq.<patrol_id>`)** hoặc gọi Edge Function `POST /functions/v1/cleanup-patrol`. Xác nhận bảng tạm Supabase trống sạch sau đồng bộ.
    - Kiểm thử chuyển đổi sang **`DirectServerSyncAdapter`** tại màn hình `Cài đặt`: đổi `sync_adapter_mode = 'direct_server'`, nhập Base URL + Token, xác nhận `PUT /patrols/{patrol_id}`, `POST /gps-batch`, `POST /photos`, `POST /submit` thành công mà **không sửa bất kỳ dòng logic nghiệp vụ nào**.
  - **Agent 2, Agent 3, Agent 4, Agent 5 (UAT Thực địa Android & iOS trên thiết bị thật):**
    - **Kịch bản thực địa 1 (Khóa màn hình chạy ngầm 30 phút):** Di chuyển thực tế bằng xe máy hoặc đi bộ trên Android (bao gồm máy OEM như Xiaomi/Samsung/Oppo) và iPhone với màn hình tắt hoàn toàn trong 30 phút; kiểm tra mật độ điểm GPS đạt chuẩn `10s || 15m` và thông báo Foreground Service tiếng Việt duy trì liên tục.
    - **Kịch bản thực địa 2 (Mất sóng hoàn toàn 2 giờ):** Bật chế độ máy bay 2 giờ trong khi vẫn nạp tuyến tham chiếu offline, ghi GPS, tạm dừng/tiếp tục, và chụp ảnh; sau đó bật lại mạng -> xác nhận `connectivity_plus` tự đẩy hết lô `gps_points` `pending` lên Cloud/Server không thiếu điểm, không trùng lặp.
    - **Kịch bản thực địa 3 (Chế độ ảnh thủ công & Chính sách giữ ảnh gốc):** Chuyển sang `Đồng bộ thủ công`, chụp 5 ảnh có ghi chú -> thấy huy hiệu `5 ảnh chờ đồng bộ` -> bấm `"Đồng bộ ảnh ngay"` -> kiểm tra thanh tiến trình và nhãn `"Đã đồng bộ"` -> kiểm tra thư mục `Documents/patrol_photos/` xác nhận **5 ảnh gốc vẫn còn nguyên vẹn**, chỉ xóa khi bấm chọn xóa thủ công.
    - **Kịch bản thực địa 4 (Kiểm toán tiếng Việt 100%):** Duyệt toàn bộ 8 màn hình, các dialog lỗi mạng/file/auth và thông báo thanh trạng thái Android/iOS.
- **Đầu ra (Deliverables):**
  - Biên bản kiểm thử E2E Webhook + Cleanup Supabase, biên bản chuyển đổi `DirectServerSyncAdapter`, và báo cáo UAT thực địa Android/iOS đạt chuẩn phát hành nội bộ.
- **Tiêu chí nghiệm thu (Exit Gate Criteria):**
  - 100% test case trong Ma trận Kiểm thử (Phần 4) đạt `PASS`.
  - Tỷ lệ mất điểm GPS khi khóa màn hình 30 phút = `0%` (trừ vùng mất tín hiệu vệ tinh vật lý); tỷ lệ khớp `file_sha256` ảnh trên Server = `100%`; dữ liệu tạm trên Supabase được dọn sạch `100%` sau khi Server nội bộ xác nhận ingest.

---

## 3. Sơ đồ Phụ thuộc & Tiến độ (Dependency & Schedule Diagrams)

### 3.1 Biểu đồ Gantt Lộ trình 5 Agent (Dự kiến 8 tuần / 40 ngày làm việc)

```mermaid
gantt
    title Lộ trình Triển khai FiberPatrol theo 5 Nhóm Chuyên trách
    dateFormat  YYYY-MM-DD
    axisFormat  W%W

    section GĐ0: Khởi tạo & Hợp đồng nền
    Agent 1: Flutter 3.44.2, pubspec, Android/iOS config, Mock/Supabase SQL :g0_a1, 2026-12-01, 4d
    Agent 5: Theme ngoài trời & khung AppStringsVi :g0_a5, 2026-12-02, 3d
    Agent 2,3,4: Rà soát quyền OS & thư viện :g0_rev, after g0_a1, 1d

    section GĐ1: Xương sống Dữ liệu & Định danh
    Agent 1: Drift 9 bảng + DAOs + WAL DriftIsolate :g1_db, after g0_rev, 4d
    Agent 1: ISyncRepository + 2 Adapters + SyncCoordinator + Auth Offline :g1_sync, after g1_db, 5d
    Agent 5: AppRouter + LoginScreen & Phiên ngoại tuyến (Feature A) :g1_ui, after g1_db, 5d

    section GĐ2: Nghiệp vụ Lõi Song song
    Agent 2: Foreground GPS Service + Bộ lọc 10s||15m + Queue + Crash Recovery :g2_gps, after g1_sync, 10d
    Agent 3: Parser KML/GeoJSON/CSV (Isolate) + Cache + flutter_map_cache :g2_map, after g1_sync, 10d
    Agent 4: Camera in-app + Watermark (Lat/Lon+Time) + EXIF + Auto/Manual Sync :g2_cam, after g1_sync, 10d
    Agent 5: Dựng khung 7 màn hình còn lại & Dialog tiếng Việt :g2_ui, after g1_ui, 10d

    section GĐ3: Tích hợp Toàn trình & Báo cáo
    Agent 5: Ghép 8 màn hình + Màn hình Tổng hợp & Gửi báo cáo (Feature E) :g3_int, after g2_gps, 7d
    Agent 1: Tích hợp SyncOutbox ordering & Settings chuyển Adapter :g3_sync, after g2_gps, 5d
    Agent 2,3,4: Sửa lỗi tích hợp Map / GPS / Camera :g3_fix, after g2_gps, 5d

    section GĐ4: E2E Cloud/Server & UAT Thực địa
    Agent 1: E2E Supabase Webhook + SHA-256 Pull + Cleanup & Direct REST :g4_e2e, after g3_int, 5d
    Agent 2,3,4,5: Test thực địa 30p khóa màn hình, 2h mất sóng, Ảnh & Tiếng Việt :g4_uat, after g3_int, 7d
```

### 3.2 Sơ đồ Phụ thuộc giữa các Nhóm (Dependency Flowchart)

```mermaid
flowchart LR
    G0["GĐ0: Agent 1 Khởi tạo repo, pubspec, Android/iOS, Supabase DDL/Mock"] --> G1A["GĐ1: Agent 1 Drift 9 bảng + ISyncRepository + Adapters + Auth"]
    G0 --> G1B["GĐ1: Agent 5 app_strings_vi + app_router + LoginScreen"]
    G1A --> G1B

    G1A --> G2_A2["GĐ2: Agent 2 Background GPS + Dual Filter 10s||15m + gps_points Queue"]
    G1A --> G2_A3["GĐ2: Agent 3 KML/GeoJSON/CSV Isolate + flutter_map_cache"]
    G1A --> G2_A4["GĐ2: Agent 4 Camera + Watermark Isolate + EXIF + Auto/Manual"]
    G1B --> G2_A5["GĐ2: Agent 5 Khung màn hình & Dialog tiếng Việt"]

    G2_A2 --> G3["GĐ3: Agent 5 + Agent 1 Tích hợp 8 màn hình, Báo cáo Tổng hợp (Feature E), Settings chuyển Adapter"]
    G2_A3 --> G3
    G2_A4 --> G3
    G2_A5 --> G3

    G3 --> G4_Cloud["GĐ4: Agent 1 E2E Webhook -> Pull + SHA-256 -> Cleanup & DirectServerSyncAdapter"]
    G3 --> G4_Field["GĐ4: Agent 2,3,4,5 UAT Thực địa Android/iOS (30p background, 2h offline, giữ ảnh gốc)"]
```

---

## 4. Kế hoạch Kiểm thử (Unit, Widget, Integration, Field/Background Test Matrix)

### 4.1 Chiến lược Kiểm thử 4 Tầng
1. **Unit Test (`flutter test`):** Kiểm tra toàn bộ logic thuần Dart (bộ lọc GPS kép, Haversine, parser `.kml`/`.geojson`/`.csv`, quy tắc chuỗi watermark, mapping JSON 1-1, chuyển trạng thái `SyncOutbox` & `patrol_sessions`).
2. **Widget Test (`flutter test`):** Kiểm tra toàn bộ 8 màn hình tiếng Việt, hộp thoại xác nhận, hiển thị huy hiệu trạng thái ảnh/GPS, luồng nút `"Đồng bộ ảnh ngay"`, `"Gửi báo cáo tuần tra"` với mock Riverpod providers.
3. **Integration Test (`integration_test/` + Mock Server / Supabase Local):** Kiểm tra ghi/đọc Drift WAL đa isolate, chạy pipeline Camera -> Watermark -> EXIF thực tế, luồng chuyển đổi runtime `SupabaseStagingSyncAdapter` <-> `DirectServerSyncAdapter`, và chuỗi Webhook -> Pull -> Cleanup.
4. **Field / Background Test Matrix (Thiết bị thật Android & iOS):** Kiểm tra thực địa ngoài trời với điều kiện tắt màn hình, mất sóng hoàn toàn, và thiết bị OEM siết pin.

### 4.2 Ma trận Kiểm thử Chi tiết Bao phủ Biên Features A–E

| Mã TC | Nhóm / Feature | Tầng kiểm thử | Kịch bản & Điều kiện biên (Edge Case) | Kết quả kỳ vọng (Pass Criteria) |
|---|---|---|---|---|
| **TC-A01** | Feature A (Auth) | Unit / Integration | Mở app ở chế độ máy bay sau khi đã đăng nhập trước đó | `technician_sessions.is_active == 1` khôi phục phiên ngoại tuyến, vào thẳng `/home`, mọi `patrol_sessions` mới tự gắn `technician_id`, `technician_email`, `technician_name`. |
| **TC-A02** | Feature A (Auth) | Unit / Widget | JWT hết hạn trong lúc kỹ thuật viên đang mất sóng tuần tra | Không tự đăng xuất, không xóa SQLite; khi có mạng lại silent refresh; nếu refresh trả `401`, hiện banner tiếng Việt yêu cầu đăng nhập lại nhưng vẫn bảo toàn hàng đợi `pending`. |
| **TC-A03** | Feature A (Auth) | Widget / Unit | Cố đăng xuất / đổi tài khoản khi còn `gps_points` hoặc `patrol_photos` ở trạng thái `pending` | Hiện cảnh báo tiếng Việt ngăn mất dữ liệu chờ đồng bộ hoặc yêu cầu xác nhận rõ ràng. |
| **TC-B01** | Feature B (Route) | Unit | Nạp `.kml` có `<LineString>` + `<Placemark>` và `.geojson` (`LineString`, `MultiLineString`, `Point`) chứa tọa độ chuẩn Geo `[lng, lat, alt]` | Parser trong `Isolate.run` đảo đúng sang `(latitude, longitude)` WGS84, phân loại đúng `pole`, `splice_closure`, `station`, `waypoint`, lưu SQLite hiển thị không lỗi tại Châu Á/Việt Nam (`lat ~8–24`, `lng ~102–110`). |
| **TC-B02** | Feature B (Route) | Unit | Nạp `.csv` thiếu cột `stt`, có UTF-8 BOM, dấu phân cách `;`, tên cột viết hoa `LATITUDE`, `Lon`, `NAME` | Tự bóc BOM, nhận diện đúng cột không phân biệt hoa/thường, nối điểm thành polyline theo đúng thứ tự dòng gốc (hoặc sort tăng dần nếu có `stt` số). |
| **TC-B03** | Feature B (Route) | Unit / Widget | Nạp file rỗng, sai định dạng, hoặc chứa tọa độ ngoài khoảng (`lat = 120.0`) | Từ chối sạch sẽ trong Isolate, không crash app, hiện thông báo lỗi tiếng Việt chuẩn (`"Không thể đọc file tuyến cáp..."`). |
| **TC-B04** | Feature B (Map) | Integration / Field | Mở bản đồ ở vùng mất sóng sau khi đã nạp tuyến tham chiếu | Polyline tuyến tham chiếu & marker vẫn render từ SQLite; tile đã duyệt hiển thị từ `flutter_map_cache`, vùng chưa có tile fallback nền lưới gọn gàng không crash. |
| **TC-C01** | Feature C (GPS) | Unit | Giả lập chuỗi GPS: đứng yên 10s (dịch chuyển 1m) và đi nhanh 18m trong 4s | Quy tắc OR (`10s \|\| 15m`) lưu cả hai mẫu vào `gps_points` với `sync_status = 'pending'`. |
| **TC-C02** | Feature C (GPS) | Unit / Widget | Bấm `Tạm dừng` tại điểm A, di chuyển 2 km, bấm `Tiếp tục` tại điểm B | `current_segment_index` tăng +1; bản đồ không nối đường thẳng từ A sang B; `total_distance_m` không cộng dồn 2 km di chuyển trong lúc tạm dừng. |
| **TC-C03** | Feature C (GPS) | Integration / Field | App bị hệ điều hành kill (hoặc swipe tắt) khi `patrol_sessions.status == 'active'` | Mở lại app tự phát hiện phiên `'active'` trong SQLite, khôi phục tracking & tiếp tục `sequence_no` không bị ghi đè hay mất dữ liệu trước đó. |
| **TC-C04** | Feature C (Queue) | Integration | Tích lũy 500 điểm `gps_points` (`pending`) khi offline rồi bật mạng lại | `connectivity_plus` kích hoạt `SyncCoordinator` đẩy theo lô idempotent (`id = client_point_id`); đẩy trùng lặp không sinh bản ghi kép trên Supabase/Direct Server. |
| **TC-C05** | Feature C (Recovery & Isolate) | Integration / Field | (a) Android kill UI Isolate khi Foreground Service vẫn sống (`isRunningService == true`) kèm dead `SendPort`; (b) Kill cả service (`isRunningService == false`) khi `status == 'active'` | (a) `background_db_bridge` timeout `~1s`, gọi `removePortNameMapping` + khôi phục từ `db_path`, gắn lại phiên **không** tăng `current_segment_index`; (b) tăng `current_segment_index + 1`, khởi động lại service nối tiếp `sequence_no` không mất điểm. |
| **TC-D01** | Feature D (Camera) | Unit / Integration | Chụp ảnh tại tọa độ `(10.776889, 106.700806)` cho tuyến `TUYEN-Q1-09` có ghi chú `"Măng xông vỡ"` | Watermark trên góc JPEG **CHỈ** chứa Vĩ độ/Kinh độ và Ngày/Giờ; kiểm tra pixel/OCR/metadata `watermark_text` khẳng định **KHÔNG** chứa `"TUYEN-Q1-09"` hay `"Măng xông vỡ"`. |
| **TC-D02** | Feature D (EXIF) | Integration | Kiểm tra file JPEG đầu ra tại `Documents/patrol_photos/<patrol_id>/<id>.jpg` | `native_exif` đọc lại được `GPSLatitude`, `GPSLongitude`, `DateTimeOriginal` khớp tọa độ & thời gian chụp; khớp `file_sha256`. |
| **TC-D03** | Feature D (Sync) | Widget / Integration | Chuyển chế độ sang `Thủ công`, chụp 3 ảnh, kiểm tra UI -> bấm `"Đồng bộ ảnh ngay"` -> đồng bộ xong | Trước khi bấm: hiển thị `3 ảnh chờ đồng bộ`, không tự upload. Khi bấm: thanh tiến trình chạy `1/3 -> 3/3`, đổi nhãn `"Đã đồng bộ"`. **Kiểm tra đĩa: 3 file ảnh gốc vẫn còn nguyên (`local_file_deleted == 0`).** |
| **TC-D04** | Feature D (Delete) | Widget / Integration | Chọn 1 ảnh `"Đã đồng bộ"` và bấm `"Xóa ảnh đã chọn khỏi máy"` -> xác nhận | Hiện hộp thoại tiếng Việt xác nhận; sau khi đồng ý, file cục bộ bị xóa, `local_file_deleted = 1`, bản ghi metadata đã đồng bộ trên Server không bị ảnh hưởng. |
| **TC-D05** | Feature D (Zero-GPS Guard) | Unit / Widget | Mở camera khi vừa bắt đầu tuần tra trong hầm cáp (chưa có live GPS fix và chưa có điểm `gps_points` / `getLastKnownPosition()` trả về `null`) | Nút chụp bị vô hiệu hóa / chặn lưu kèm cảnh báo tiếng Việt `"Chưa có tọa độ GPS hợp lệ..."`; **tuyệt đối không** ghi `(0.0, 0.0)` (Null Island) vào watermark, EXIF hay `patrol_photos`. |
| **TC-E01** | Feature E (Report) | Widget / Integration | Đang ở chế độ ảnh `Thủ công` còn 2 ảnh `pending`, bấm `"Gửi báo cáo tuần tra"` | Chặn gửi thiếu ảnh; hiện hộp thoại `"Còn ảnh chưa đồng bộ"` với nút `"Đồng bộ ảnh & Gửi báo cáo"`. |
| **TC-E02** | Feature E (Adapter) | Integration | Chuyển từ `SupabaseStagingSyncAdapter` sang `DirectServerSyncAdapter` trong `Cài đặt` (khi `sync_outbox` trống & đã xác thực đúng provider) và gửi báo cáo | Toàn bộ dữ liệu `patrol_reports`, `gps_points`, `patrol_photos` đi qua REST API (`PUT /patrols/...`, `POST /submit`) thành công; không thay đổi UI/nghiệp vụ. |
| **TC-E03** | Webhook & Cleanup | Integration (Backend) | Hoàn tất gửi báo cáo trên `SupabaseStagingSyncAdapter` (`status = 'completed'`) | Webhook bắn JSON đủ trường -> Server kéo đủ GPS & ảnh, khớp `file_sha256` -> Storage `patrol-photos` & hàng `patrol_sessions` (cascade) trên Supabase bị xóa sạch. |
| **TC-E04** | SyncCoordinator (Offline Manual Clamp) | Unit / Integration | Đang ở chế độ ảnh `Thủ công` (`manual`) & **ngoại tuyến**: chụp 3 ảnh, bấm `"Gửi báo cáo tuần tra"` (local `status = 'completed'`), sau đó bật mạng lại | Khi có mạng: Bước 1 (`upsertPatrolSession`) clamp local `'completed'` -> remote `'in_progress'` (không kích hoạt sớm Webhook / không lỗi `409`); Bước 2 đẩy `gps_batch`; Bước 3 tự động xả 3 ảnh được báo cáo ủy quyền (không bị kẹt `manual`); **chỉ Bước 4** (`submitCompletedReport`) mới chuyển remote `status = 'completed'`. |
| **TC-E05** | Adapter Switch Guard | Unit / Widget | Cố chuyển `sync_adapter_mode` (`supabase_staging` <-> `direct_server`) khi `sync_outbox` còn mục `pending`/`failed` HOẶC `technician_sessions.auth_provider` không khớp máy chủ đích | Bị chặn với hộp thoại/thông báo tiếng Việt yêu cầu đồng bộ hết hàng đợi và đăng nhập lại đúng máy chủ đích; sau khi đồng bộ xong và đăng nhập lại máy chủ đích mới cho phép chuyển thành công. |
| **TC-F01** | Field (Android/iOS) | Field Test | Chạy tuần tra ngoài trời **30 phút khóa màn hình** (Android OEM + iOS) | Dịch vụ nền không bị kill; dữ liệu GPS liên tục theo chu kỳ `10s \|\| 15m`; thông báo tiếng Việt hiển thị ổn định. |
| **TC-F02** | Field (Dead-zone) | Field Test | Tắt mạng **2 giờ** khi đi tuần tra + chụp ảnh -> bật lại mạng | Mọi dữ liệu nằm an toàn trong SQLite; sau khi bật mạng toàn bộ GPS & ảnh (nếu chế độ Tự động) đồng bộ sạch lên Server. |
| **TC-L01** | Ngôn ngữ 100% VN | QA Audit | Duyệt tất cả 8 màn hình, hộp thoại, thông báo lỗi, `Info.plist`, Android notification | 100% hiển thị tiếng Việt tự nhiên, không lọt chuỗi debug/tiếng Anh kỹ thuật ra UI người dùng. |

---

## 5. Quản lý Rủi ro Kỹ thuật & Biện pháp Giảm thiểu (Technical Risk Register)

| # | Rủi ro kỹ thuật | Mức độ ảnh hưởng | Biện pháp giảm thiểu cụ thể trong Thiết kế & Triển khai |
|---|---|---|---|
| **R1** | **OEM Android (Xiaomi, Oppo, Vivo, Samsung) tự động kill dịch vụ chạy ngầm** sau 5–15 phút tắt màn hình do cơ chế tiết kiệm pin/Doze. | **Rất cao** (mất dấu GPS tuyến cáp) | 1. Dùng `flutter_foreground_task` với `android:foregroundServiceType="location"` và thông báo ưu tiên cao tiếng Việt không thể vuốt tắt.<br>2. Tích hợp màn hình/nhắc nhở kiểm tra `ignoreBatteryOptimizations` ngay trước khi bấm `"Bắt đầu tuần tra"`, kèm hướng dẫn tiếng Việt cho máy Xiaomi/Oppo ("Tắt giới hạn pin / Bật Tự khởi chạy").<br>3. Ghi `patrol_sessions.status = 'active'` vào SQLite trước khi chạy để kích hoạt **Crash Recovery** ngay khi ứng dụng được mở lại. |
| **R2** | **iOS tạm dừng (suspend) cập nhật vị trí chạy ngầm hoặc xung đột với Camera (`AVCaptureSession`)** khi kỹ thuật viên vừa tracking vừa chụp ảnh. | **Cao** | 1. Cấu hình bắt buộc `UIBackgroundModes: location`, `allowsBackgroundLocationUpdates = true`, `pausesLocationUpdatesAutomatically = false`, và `showBackgroundLocationIndicator = true` (thanh xanh trên iOS).<br>2. Yêu cầu quyền `"Luôn cho phép"` (`NSLocationAlwaysAndWhenInUseUsageDescription`) kèm giải thích tiếng Việt rõ ràng.<br>3. Thực hiện test tích hợp riêng cho kịch bản mở `camera` trên iOS khi `geolocator` đang stream nền để đảm bảo stream vị trí không bị ngắt sau khi đóng viewfinder. |
| **R3** | **Hết hạn JWT / Refresh Token khi kỹ thuật viên đi vùng mất sóng kéo dài nhiều giờ/nhiều ngày.** | **Cao** (nguy cơ mất dữ liệu hoặc kẹt màn hình đăng nhập) | 1. Tách biệt **quyền mở khóa cục bộ** (`technician_sessions.is_active == 1` trong SQLite) khỏi trạng thái sống của JWT trong `flutter_secure_storage`.<br>2. Tuyệt đối **không** tự động đăng xuất hay xóa SQLite khi gọi refresh token thất bại lúc ngoại tuyến.<br>3. Khi có mạng trở lại, nếu `refreshSession()` thất bại (`401`), giữ nguyên hàng đợi `gps_points` và `patrol_photos` ở trạng thái `pending`, chỉ hiển thị banner tiếng Việt yêu cầu đăng nhập lại để tiếp tục đồng bộ. |
| **R4** | **Dung lượng ảnh gốc quá lớn gây nghẽn băng thông, timeout upload ở vùng sóng 3G/4G yếu.** | **Trung bình – Cao** | 1. Trong `Isolate.run` ngay sau khi chụp, chuẩn hóa kích thước ảnh hợp lý (ví dụ cạnh dài tối đa `1920px`, nén JPEG chất lượng `85–88`) đảm bảo chữ watermark rõ nét nhưng dung lượng chỉ ~`400 KB – 1.2 MB` mỗi ảnh.<br>2. Tính `file_sha256` trên file cuối cùng sau khi đã gắn watermark và EXIF.<br>3. `SyncCoordinator` tải ảnh tuần tự hoặc tối đa 2 luồng song song với timeout dài + cơ chế retry backoff trong `sync_outbox`. |
| **R5** | **Xung đột truy cập SQLite (`SQLITE_BUSY`) giữa Main UI Isolate và Background GPS Isolate.** | **Cao** (rớt điểm GPS khi người dùng đang thao tác UI) | 1. Bắt buộc bật SQLite **WAL mode** (`PRAGMA journal_mode = WAL;`) khi khởi tạo `AppDatabase`.<br>2. Dùng kiến trúc **`DriftIsolate`** (chia sẻ một kết nối nền duy nhất qua `IsolateNameServer` trong `background_db_bridge.dart`) thay vì mở 2 kết nối `NativeDatabase` độc lập.<br>3. Giữ transaction ghi lô GPS ngắn gọn, tách biệt thao tác đọc/ghi ảnh nặng ra file hệ thống (`Documents/patrol_photos/`). |
| **R6** | **Giới hạn bản quyền & tải tile hàng loạt của OpenStreetMap khi đi vùng mất sóng.** | **Trung bình** | 1. Sử dụng `flutter_map_cache` (**MIT**) + `dio_cache_interceptor` (**Apache-2.0**) thay vì `flutter_map_tile_caching` (GPL-v3) để tránh ràng buộc bản quyền copyleft và không vi phạm chính sách tải hàng loạt của `tile.openstreetmap.org`.<br>2. Giữ tham số `urlTemplate` cấu hình được qua `AppEnv` để doanh nghiệp có thể trỏ sang tile server nội bộ khi cần.<br>3. Thiết kế `PatrolMapView` luôn ưu tiên hiển thị lớp vector tuyến cáp tham chiếu (từ `reference_routes`) và vết GPS hiện tại ngay cả khi nền bản đồ offline trống tile. |
| **R7** | **Sai lệch hệ tọa độ giữa các định dạng file tuyến cáp (`.kml`, `.geojson` dùng `[lng, lat]` vs `.csv` dùng `lat, lng`).** | **Trung bình** | 1. Chuẩn hóa mọi đầu ra parser về cấu trúc `(latitude, longitude)` WGS84 kèm kiểm tra biên (`-90 <= lat <= 90`, `-180 <= lng <= 180`).<br>2. Xây dựng bộ test unit cố định với các mẫu KML/GeoJSON/CSV tại Việt Nam để phát hiện ngay lỗi đảo trục tọa độ (hiển thị lệch sang Ấn Độ Dương/Châu Phi). |
| **R8** | **Chụp ảnh mất kết nối EXIF hoặc in watermark bị sai nội dung (lỡ in tên tuyến/nhãn sự cố).** | **Trung bình** | 1. Đóng gói `WatermarkPayload` chỉ gồm đúng 3 trường: `latitude`, `longitude`, `capturedAt` — kiểu dữ liệu không nhận `routeName` hay `note`, khóa cứng quy tắc ngay tại chữ ký hàm.<br>2. Thực hiện đúng thứ tự pipeline: **Nén/Resize -> In watermark -> Ghi EXIF qua `native_exif` -> Tính SHA-256 -> Lưu SQLite**. |
