# FiberPatrol — Ứng dụng Tuần tra Cáp quang (Offline-First)

**FiberPatrol** (`fiber_patrol`, phiên bản `1.0.0+1`) là ứng dụng di động đa nền tảng (Android / iOS) hỗ trợ kỹ thuật viên tuần tra tuyến cáp quang theo kiến trúc **Offline-First** với giao diện 100% tiếng Việt. Mọi dữ liệu tuần tra (tuyến tham chiếu, tọa độ GPS nền, ảnh hiện trường có watermark/EXIF, báo cáo và hàng đợi đồng bộ) được lưu trữ cục bộ an toàn trên SQLite (Drift WAL) làm Single Source of Truth (SSOT), sau đó đồng bộ tự động khi có mạng.

---

## 1. Kiến trúc & Công nghệ chính

- **Kiến trúc:** Clean Architecture theo feature (`lib/core/`, `lib/features/`, `lib/routing/`).
- **Quản lý trạng thái & DI:** Riverpod 3 (`flutter_riverpod`, `riverpod_annotation`).
- **Điều hướng:** `go_router` với 8 màn hình chuẩn:
  - `/login` — Đăng nhập (hỗ trợ cả chế độ trực tuyến và khôi phục phiên ngoại tuyến).
  - `/home` — Màn hình chính, trạng thái hàng đợi đồng bộ & cảnh báo phiên.
  - `/patrol/active` — Tuần tra trực tiếp: bản đồ tuyến cáp, ghi GPS nền, điểm dừng/tạm dừng/tiếp tục.
  - `/patrol/camera` — Chụp ảnh hiện trường trong ứng dụng, tự động đóng dấu watermark & ghi EXIF GPS.
  - `/patrol/photos` — Quản lý ảnh của phiên tuần tra.
  - `/patrol/summary` — Tổng kết & chốt báo cáo tuần tra.
  - `/settings` — Cấu hình GPS, chế độ đồng bộ ảnh, chuyển đổi `Supabase Staging` / `Direct Server`.
  - `/history` — Lịch sử các phiên tuần tra & trạng thái đồng bộ.
- **Lưu trữ cục bộ:** Drift SQLite (`drift`, `drift_flutter`, chế độ WAL, 9 bảng, 8 DAO) + `flutter_secure_storage` (chỉ lưu token xác thực).
- **GPS nền:** `geolocator` + `flutter_foreground_task` (Foreground Service `location` trên Android).
- **Bản đồ & Cache offline:** `flutter_map` + `flutter_map_cache` + `dio_cache_interceptor` + `http_cache_file_store`.
- **Nạp tuyến tham chiếu:** `file_picker` + bộ phân tích KML (`xml`), GeoJSON, CSV chạy trong `Isolate.run`.
- **Đồng bộ 2 chế độ:** `SyncCoordinator` điều phối 4 bước (`patrol_start` → `gps_batch` → `photo` → `patrol_complete`) qua `SupabaseStagingSyncAdapter` hoặc `DirectServerSyncAdapter`.

---

## 2. Yêu cầu môi trường

- **Flutter SDK:** khuyến nghị bản ổn định tương thích **Dart SDK `^3.12.2`** (xem `pubspec.yaml`).
- **Android Studio:** phiên bản mới (khuyến nghị Jellyfish / Ladybug / Meerkat trở lên) kèm plugin **Flutter** và **Dart**.
- **JDK:** **Java 17 trở lên** (Gradle wrapper đang dùng `gradle-9.1.0-all.zip`, `sourceCompatibility`/`targetCompatibility = VERSION_17`, hỗ trợ tốt với JDK 17 hoặc OpenJDK 21).
- **Android SDK:**
  - `compileSdk = 36`
  - `targetSdk = 36`
  - `minSdk = 24` (Android 7.0+)
- **iOS (nếu chạy trên macOS):** Xcode + CocoaPods.

---

## 3. Cấu hình biến môi trường

Ứng dụng đọc cấu hình qua lớp `AppEnv` (`lib/core/config/app_env.dart`) theo thứ tự ưu tiên:
1. Tham số `--dart-define` lúc biên dịch/chạy.
2. Giá trị fallback trong `assets/config/default_env.json`.
3. Giá trị mặc định trong `TrackingDefaults`.

Các biến hỗ trợ:

| Biến | Ý nghĩa | Giá trị mặc định (`default_env.json`) |
| --- | --- | --- |
| `APP_ENV` | Tên môi trường (`staging`, `prod`, ...) | `staging` |
| `DEFAULT_SYNC_ADAPTER` | Adapter đồng bộ mặc định (`supabase_staging` hoặc `direct_server`) | `supabase_staging` |
| `SUPABASE_URL` | URL project Supabase | `""` |
| `SUPABASE_ANON_KEY` | Anon key của Supabase | `""` |
| `DIRECT_SERVER_BASE_URL` | Base URL của máy chủ nội bộ (Direct REST) | `https://patrol-api.internal.vn/api/v1` |
| `MAP_TILE_URL_TEMPLATE` | URL tile bản đồ OSM | `https://tile.openstreetmap.org/{z}/{x}/{y}.png` |

> **Lưu ý:** Không commit secret thật lên `assets/config/default_env.json`; khi cần cấu hình nhanh ở local/staging, ưu tiên truyền qua `--dart-define` hoặc chỉnh trong màn hình **Cài đặt** (`/settings`) lúc chạy.

---

## 4. Hướng dẫn mở và chạy trên Android Studio

### Bước 1: Chuẩn bị mã nguồn & dependencies
Mở terminal tại thư mục gốc của dự án (`fb_Patrol/`) và chạy:

```bash
flutter pub get
```

Nếu bạn có chỉnh sửa các file `@DriftDatabase`, `@DriftAccessor`, `@riverpod`, hãy sinh lại code:

```bash
dart run build_runner build --delete-conflicting-outputs
```

### Bước 2: Mở dự án trong Android Studio
1. Mở **Android Studio** → chọn **Open** → trỏ tới thư mục gốc `fb_Patrol/` (thư mục chứa `pubspec.yaml`, **không** mở thư mục `android/` riêng lẻ nếu muốn chạy bằng Flutter plugin).
2. Khi được hỏi bật hỗ trợ Flutter/Dart hoặc **Pub get**, chọn **Get dependencies**.
3. Kiểm tra SDK trong **Settings / Preferences**:
   - **Languages & Frameworks → Flutter**: trỏ đúng đường dẫn `Flutter SDK path`.
   - **Languages & Frameworks → Dart**: tự động nhận theo Flutter SDK.
   - **Build, Execution, Deployment → Build Tools → Gradle → Gradle JDK**: chọn **JDK 17** hoặc **JDK 21** (bắt buộc để tương thích Gradle 9.1.0 và `compileSdk = 36`).
4. Đảm bảo trong **Android Studio → Tools → SDK Manager**:
   - Đã cài **Android SDK Platform 36** (`compileSdk = 36`).
   - Đã cài **Android SDK Build-Tools** và **Android Emulator** (nếu chạy trên máy ảo).

### Bước 3: Chọn thiết bị chạy (Emulator hoặc máy thật)
- **Máy ảo (Android Emulator):** Mở **Device Manager** → tạo/khởi động máy ảo Android API 24 trở lên (khuyến nghị API 34–36, có Google Play/Location).
- **Máy thật Android:** Bật **Developer options** → bật **USB debugging** → cắm cáp USB và chấp nhận ủy quyền RSA trên điện thoại.
- Kiểm tra thiết bị đã nhận trên thanh toolbar của Android Studio hoặc chạy `flutter devices` trong Terminal.

### Bước 4: Cấu hình Run Configuration & Chạy ứng dụng
1. Trên thanh toolbar của Android Studio, mở dropdown cạnh nút **Run** → chọn **Edit Configurations...**.
2. Chọn cấu hình `main.dart` (hoặc tạo mới kiểu **Flutter**):
   - **Dart entrypoint:** `<thư_mục_dự_án>/lib/main.dart`
   - **Additional run args** (tùy chọn, nếu muốn nối tới Supabase hoặc Mock Server):
     ```text
     --dart-define=DEFAULT_SYNC_ADAPTER=direct_server --dart-define=DIRECT_SERVER_BASE_URL=http://10.0.2.2:8080/api/v1
     ```
     *(Nếu dùng máy thật qua USB và chạy Mock Server trên máy tính, thay `10.0.2.2` bằng IP LAN của máy tính hoặc chạy `adb reverse tcp:8080 tcp:8080` rồi dùng `http://127.0.0.1:8080/api/v1`.)*
3. Nhấn **Apply → OK**, sau đó bấm nút **Run (▶)** hoặc **Debug (🐞)** trên thanh toolbar.

### Bước 5: Quyền cần cấp khi chạy lần đầu trên Android
Ứng dụng khai báo trong `android/app/src/main/AndroidManifest.xml` các quyền sau — hãy cấp đầy đủ khi hộp thoại hệ thống hiện lên để test trọn vẹn GPS nền và Camera:
- **Vị trí chính xác & Vị trí nền** (`ACCESS_FINE_LOCATION`, `ACCESS_BACKGROUND_LOCATION`) + **Foreground Service** để ghi GPS khi tắt màn hình.
- **Máy ảnh** (`CAMERA`) để chụp ảnh hiện trường trong `/patrol/camera`.
- **Thông báo** (`POST_NOTIFICATIONS`) trên Android 13+ để hiển thị thông báo dịch vụ ghi GPS nền.

### Xử lý sự cố thường gặp khi build trên Android Studio
- **Lỗi Java version / Gradle không tương thích:** Kiểm tra lại **Gradle JDK** phải là JDK 17 hoặc 21. Nếu chạy bằng dòng lệnh trong `android/`:
  ```bash
  cd android
  ./gradlew assembleDebug -Dorg.gradle.java.home=/path/to/jdk-21
  ```
- **Lỗi `compileSdk 36` chưa tải:** Vào **SDK Manager** cài **Android 16 (API 36)** hoặc chạy `flutter doctor --android-licenses`.
- **Máy ảo Android không nhận kết nối tới Mock Server `127.0.0.1`:** Android Emulator ánh xạ loopback máy host qua địa chỉ **`10.0.2.2`**, không phải `127.0.0.1`.

---

## 5. Hướng dẫn mở, ký và chạy trên macOS / Xcode (iOS Simulator & iPhone XR thật)

Dự án hỗ trợ từ **iOS 14.0+** (`ios/Podfile`), tương thích đầy đủ với **iPhone XR trở lên**. Giao diện giữ nguyên Material 3 mặc định của Flutter.

### Bước 1: Cài dependencies và CocoaPods
Tại thư mục gốc `fb_Patrol/`, chạy:

```bash
flutter pub get
cd ios && pod install && cd ..
```

### Bước 2: Mở workspace trong Xcode & cấu hình Apple Developer Signing
1. Mở **`ios/Runner.xcworkspace`** bằng Xcode (**không** mở `Runner.xcodeproj` để tránh thiếu Pods).
2. Trong Project Navigator bên trái, chọn **Runner → Targets: Runner → tab Signing & Capabilities**:
   - Bật **Automatically manage signing** (đã bật sẵn `CODE_SIGN_STYLE = Automatic`).
   - Ở mục **Team**, chọn tài khoản **Apple Developer / Apple ID** của bạn.
   - Kiểm tra **Bundle Identifier** (`vn.fiberpatrol.fiberPatrol`); nếu dùng Apple ID miễn phí (Personal Team) và bị báo trùng Bundle ID toàn cầu, đổi tạm sang dạng duy nhất (ví dụ `vn.fiberpatrol.<ten_cua_ban>`).
3. Kiểm tra nhanh **Minimum Deployments** là **14.0**.

### Bước 3: Chạy trên iOS Simulator (Xcode)
1. Khởi chạy Mock Server local trước (nếu test Direct Server):
   ```bash
   cd mock_server
   dart run bin/server.dart --host 0.0.0.0 --port 8080
   ```
2. Chạy ứng dụng lên iOS Simulator từ Terminal (hoặc nhấn Run ▶ trong Xcode sau khi đã build qua Flutter):
   ```bash
   flutter run \
     --dart-define=DEFAULT_SYNC_ADAPTER=direct_server \
     --dart-define=DIRECT_SERVER_BASE_URL=http://127.0.0.1:8080/api/v1
   ```
   *(Lưu ý: Khi chạy từ Xcode bằng nút ▶ sau khi đổi `--dart-define`, cần chạy `flutter build ios --simulator --debug --dart-define=...` hoặc `flutter run` một lần để Flutter cập nhật `ios/Flutter/Generated.xcconfig`.)*
3. **Giả lập GPS & Camera trên Simulator:**
   - **GPS:** Trên thanh menu Simulator chọn **Features → Location** (chọn *City Run* hoặc *Custom Location* để tạo tín hiệu GPS hợp lệ).
   - **Camera:** Vì Simulator không có camera phần cứng, màn hình `/patrol/camera` tự động hiển thị chế độ fallback cho phép **Chọn ảnh từ thiết bị** hoặc **Tạo ảnh mẫu (Simulator)** để kiểm thử trọn vẹn pipeline Watermark + EXIF + SQLite + đồng bộ.

### Bước 4: Cài đặt & kiểm thử trên iPhone XR thật
1. Cắm **iPhone XR** vào máy Mac qua cáp USB, bấm **Trust This Computer** trên iPhone và bật **Developer Mode** (*Cài đặt → Quyền riêng tư & Bảo mật → Chế độ nhà phát triển*).
2. Trong Xcode, chọn thiết bị **iPhone XR** ở thanh chọn thiết bị phía trên và bấm **Run (▶)** (hoặc chạy `flutter run -d <iphone_xr_id> --dart-define=...`).
3. Nếu cài bằng Personal Team lần đầu và iPhone báo chưa tin cậy nhà phát triển: vào **Cài đặt → Cài đặt chung → Quản lý VPN & Thiết bị** → chọn Apple ID của bạn → **Tin cậy**.
4. **Kết nối tới Mock Server trên máy Mac:**
   - Đảm bảo iPhone XR và máy Mac dùng chung mạng Wi-Fi, chạy `mock_server` với `--host 0.0.0.0 --port 8080`.
   - Lấy IP LAN của máy Mac (ví dụ `192.168.1.50`) và truyền vào:
     ```bash
     --dart-define=DEFAULT_SYNC_ADAPTER=direct_server --dart-define=DIRECT_SERVER_BASE_URL=http://192.168.1.50:8080/api/v1
     ```
   - File `ios/Runner/Info.plist` đã bật `NSAllowsLocalNetworking = true` để cho phép kết nối HTTP tới Mock Server trong mạng nội bộ.

---

## 6. Chạy Mock Server nội bộ & Hướng dẫn xây dựng API Server thật (iPhone & Android)

Thư mục `mock_server/` cung cấp sẵn máy chủ giả lập chuẩn API Direct REST (`/api/v1`) khớp 100% với `DirectServerSyncAdapter` và `SyncCoordinator` trong app. Bạn có thể dùng `mock_server` để kiểm thử trên **iPhone (Simulator / máy thật)** và **Android (Emulator / máy thật)**, đồng thời lấy làm **bản mẫu hợp đồng API** khi tự xây dựng Backend Server thật.

### 6.1. Tài khoản mặc định & Khởi chạy Mock Server

- **Tài khoản kỹ thuật viên mặc định** (khai báo trong `mock_server/lib/src/mock_direct_server.dart`):
  - **Email:** `kythuat01@company.vn`
  - **Mật khẩu:** `MatKhauBaoMat123!`
  - **Technician ID:** `a1b2c3d4-1111-4222-8333-444455556666` (`Nguyễn Văn An`)
- **Khởi chạy Mock Server trên máy tính:**
  ```bash
  cd mock_server
  dart pub get

  # Lắng nghe trên mọi interface (bắt buộc nếu test từ Android Emulator, iPhone thật hoặc Android thật qua LAN)
  dart run bin/server.dart --host 0.0.0.0 --port 8080
  ```
  *(Tùy chọn: truyền `--webhook-secret <secret>` nếu muốn đổi khóa HMAC-SHA256 cho webhook).*

### 6.2. Cách kết nối Mock Server trên iPhone (iOS) và Android

| Thiết bị kiểm thử | Lệnh chạy Mock Server | `DIRECT_SERVER_BASE_URL` cấu hình trên App | Ghi chú |
| --- | --- | --- | --- |
| **iOS Simulator (macOS)** | `--host 127.0.0.1 --port 8080` (hoặc `0.0.0.0`) | `http://127.0.0.1:8080/api/v1` | Simulator dùng chung loopback với máy Mac. |
| **iPhone thật (Wi-Fi LAN)** | `--host 0.0.0.0 --port 8080` | `http://<IP_LAN_MAC>:8080/api/v1` | Lấy IP Mac bằng `ipconfig getifaddr en0`. `ios/Runner/Info.plist` đã bật `NSAllowsLocalNetworking = true`. |
| **Android Emulator** | `--host 0.0.0.0 --port 8080` | `http://10.0.2.2:8080/api/v1` | Emulator ánh xạ localhost của máy host qua `10.0.2.2`. |
| **Android thật (USB)** | `--host 127.0.0.1 --port 8080` | `http://127.0.0.1:8080/api/v1` | Chạy `adb reverse tcp:8080 tcp:8080` trên máy tính trước khi mở app. |
| **Android thật (Wi-Fi LAN)** | `--host 0.0.0.0 --port 8080` | `http://<IP_LAN_MAY_TINH>:8080/api/v1` | Đảm bảo điện thoại & máy tính cùng Wi-Fi, mở port `8080` trên Firewall. |

**2 cách trỏ App vào Mock Server (hoặc API Server thật):**
1. **Đổi trực tiếp trên giao diện App (không cần build lại):**
   Mở màn hình **Cài đặt** (`/settings`) → chọn chế độ đồng bộ **Direct Server** → nhập **Direct Server Base URL** tương ứng trong bảng trên → kiểm tra kết nối → quay lại màn hình **Đăng nhập** (`/login`) và đăng nhập bằng tài khoản `kythuat01@company.vn` / `MatKhauBaoMat123!`.
2. **Truyền lúc chạy / build bằng `--dart-define`:**
   ```bash
   flutter run \
     --dart-define=DEFAULT_SYNC_ADAPTER=direct_server \
     --dart-define=DIRECT_SERVER_BASE_URL=http://<HOST>:8080/api/v1
   ```
   > **Lưu ý về HTTP (cleartext) cho Server thật:** Trên môi trường production, API Server thật **bắt buộc dùng HTTPS**. Nếu cần test nội bộ qua `http://` trên Android 9+, hãy dùng `adb reverse` (`http://127.0.0.1:8080/api/v1`) hoặc cấu hình `network_security_config.xml` cho tên miền nội bộ.

### 6.3. Đặc tả API Endpoints cần triển khai khi xây dựng API Server thật

Tất cả các endpoint dưới đây đều nằm dưới prefix `/api/v1` (tham chiếu chi tiết hợp đồng JSON trong `03_hop_dong_json_va_luong_webhook.md` và mã nguồn `mock_server/lib/src/mock_direct_server.dart`):

| STT | Method & Path | Xác thực | Chức năng & Yêu cầu xử lý phía Server |
| --- | --- | --- | --- |
| 1 | `GET /api/v1/health` | Không | Trả `200 OK` với `{"status": "ok", ...}` để app kiểm tra kết nối máy chủ. |
| 2 | `POST /api/v1/auth/login` | Không | Nhận `{"email", "password"}`. Trả `access_token`, `refresh_token`, `token_type: "Bearer"`, `expires_at` (ISO-8601 UTC) và object `technician` (`technician_id`, `technician_email`, `technician_name`). |
| 3 | `POST /api/v1/auth/refresh` | Không | Nhận `{"refresh_token"}`. Cấp cặp `access_token` / `refresh_token` mới; trả `401` nếu token hết hạn/thu hồi. |
| 4 | `PUT /api/v1/patrols/{patrol_id}` | `Bearer` | Tạo mới (`201`) hoặc cập nhật (`200`) phiên tuần tra (`status`: `in_progress` hoặc `paused`). Trả `409 PATROL_ALREADY_COMPLETED` nếu phiên đã chốt `completed`. |
| 5 | `POST /api/v1/patrols/{patrol_id}/gps-batch` | `Bearer` | Nhận `{"patrol_id", "points": [...]}`. Kiểm tra tọa độ WGS84 (`-90..90`, `-180..180`), xử lý **idempotent theo `point.id`** và trả về `accepted_ids`, `duplicate_ids`. |
| 6 | `POST /api/v1/patrols/{patrol_id}/photos` | `Bearer` | Nhận `multipart/form-data` gồm part `file` (JPEG hợp lệ SOI/EOI `0xFF 0xD8 ... 0xFF 0xD9`) và part `metadata` (JSON). Đối chiếu `file_size_bytes` và `file_sha256`, xử lý **idempotent theo `photo_id`**, trả `remote_storage_path`. |
| 7 | `POST /api/v1/patrols/{patrol_id}/submit` | `Bearer` | Chốt báo cáo tuần tra (`completed`). Đối chiếu `gps_point_count` & `photo_count` với dữ liệu đã nhận (trả `422 COUNT_MISMATCH` nếu chưa đủ), sinh `server_report_code` và trả `200 OK`. |
| 8 | `POST /api/v1/webhook/patrol-completed` | HMAC-SHA256 | *(Tùy chọn cho luồng Supabase Staging)* Xác thực header `X-Webhook-Signature: sha256=<hex>` bằng `webhookSecret` trước khi ingest dữ liệu. |

**Quy ước quan trọng cho Backend Server thật:**
- **Idempotency:** Các request `PUT`/`POST` đều gửi kèm header `X-Idempotency-Key` và ID bản ghi (`id`, `photo_id`, `report_id`). Server cần xử lý trùng lặp an toàn (trả `200 OK` nếu đã lưu trước đó) để app retry khi mạng chập chờn không tạo dữ liệu trùng.
- **Định dạng lỗi thống nhất:** Trả JSON dạng `{"error": {"code": "...", "message": "...", "request_id": "...", "details": {...}}}`. App sẽ tự động **refresh token** khi gặp `401`, **backoff & retry** khi gặp `500`/`503`, và dừng đánh dấu lỗi vĩnh viễn khi gặp `400`/`403`/`409`/`413`/`422`.

---

## 7. Hướng dẫn sử dụng ứng dụng (Luồng nghiệp vụ)

1. **Đăng nhập (`/login`):**
   - Nhập email & mật khẩu kỹ thuật viên theo adapter đang chọn (`Supabase` hoặc `Direct Server`).
   - Khi thiết bị mất mạng nhưng trước đó đã đăng nhập hợp lệ, ứng dụng tự khôi phục phiên ngoại tuyến vào thẳng màn hình chính.
2. **Màn hình chính (`/home`):**
   - Xem thông tin kỹ thuật viên, trạng thái hàng đợi đồng bộ (`SyncQueueBanner`) và cảnh báo nếu phiên hết hạn cần đăng nhập lại khi có mạng.
   - Bấm bắt đầu tuần tra mới hoặc mở **Lịch sử** (`/history`) / **Cài đặt** (`/settings`).
3. **Tuần tra trực tiếp (`/patrol/active`):**
   - Nhập mã tuyến / tên phiên tuần tra hoặc nạp tệp tuyến tham chiếu (**KML / GeoJSON / CSV**).
   - Theo dõi vị trí thời gian thực trên bản đồ (`PatrolMapView`), bật/tạm dừng/tiếp tục ghi tọa độ GPS nền.
   - Chuyển nhanh sang chụp ảnh hiện trường (`/patrol/camera`) hoặc xem danh sách ảnh đã chụp (`/patrol/photos`).
4. **Chụp ảnh & quản lý ảnh (`/patrol/camera`, `/patrol/photos`):**
   - Ảnh chụp được tự động đóng dấu thời gian/tọa độ và gắn thẻ EXIF GPS; lưu cục bộ trước khi xếp hàng đồng bộ.
5. **Tổng kết & hoàn tất (`/patrol/summary`):**
   - Kiểm tra lại quãng đường, số điểm GPS, số ảnh, nhập ghi chú và chốt báo cáo (`patrol_complete`) để `SyncCoordinator` đẩy dữ liệu lên máy chủ.
6. **Cài đặt (`/settings`) & Chuyển đổi tài khoản:**
   - Điều chỉnh chu kỳ lấy mẫu GPS, khoảng cách lọc, chế độ đồng bộ ảnh (`Tự động` / `Chỉ khi hoàn tất` / `Thủ công`), và cấu hình URL Direct Server.
   - Cơ chế **Account Switch Guard** sẽ chặn đăng xuất / đổi tài khoản nếu vẫn còn dữ liệu GPS, ảnh hoặc `sync_outbox` chưa đồng bộ xong để tránh mất dữ liệu hiện trường.

---

## 8. Kiểm tra chất lượng mã nguồn & chạy Test

Chạy phân tích tĩnh:
```bash
flutter analyze
```

Chạy toàn bộ bộ test (Unit, Integration, Widget và E2E Tier 1 & Tier 2):
```bash
env NO_PROXY="127.0.0.1,localhost" no_proxy="127.0.0.1,localhost" \
  flutter test test/core test/features test/widget_test.dart \
  test/e2e/tier1_feature_coverage_e2e_test.dart \
  test/e2e/tier2_boundary_corner_e2e_test.dart
```

*(Biến `NO_PROXY="127.0.0.1,localhost"` giúp tránh lỗi WebSocket HTTP 403 trên máy có cấu hình proxy hệ thống khi `flutter test` hoặc loopback server kết nối nội bộ.)*

Chạy bộ test của `mock_server`:
```bash
cd mock_server
env NO_PROXY="127.0.0.1,localhost" no_proxy="127.0.0.1,localhost" dart test
```

---

## 9. Build bản Release (Android & iOS)

- **Android (APK):**
  ```bash
  flutter build apk --release
  ```
  File đầu ra: `build/app/outputs/flutter-apk/app-release.apk` *(mặc định đang ký bằng debug key để test nhanh; khi phát hành lên Google Play cần cấu hình keystore riêng trong `android/app/build.gradle.kts` hoặc dùng `flutter build appbundle --release`).*

- **iOS (App bundle / IPA):**
  ```bash
  # Build kiểm tra không ký (chưa cần chứng chỉ phân phối):
  flutter build ios --release --no-codesign

  # Hoặc build kèm cấu hình Team đã ký trong Xcode để cài lên iPhone thật / xuất IPA:
  flutter build ipa --release
  ```
  File đầu ra: `build/ios/iphoneos/Runner.app` (với `build ios`) hoặc `build/ios/ipa/*.ipa` (với `build ipa`). Nếu muốn trỏ sẵn tới API Server thật hoặc Supabase khi build release, truyền thêm các tham số `--dart-define=...` vào lệnh `flutter build`.

---

## 10. Chạy API Server thật (PostgreSQL) & Web App Quản lý

### 10.1. API Server (`backend_api/` + PostgreSQL `localhost`)

1. Cấu hình kết nối PostgreSQL trong `backend_api/.env` (mẫu tại `backend_api/.env.example`):
   ```bash
   cd backend_api
   npm install
   npm run migrate   # Tạo 6 bảng + seed tài khoản mặc định
   npm run dev       # Chạy API Server tại http://0.0.0.0:8080/api/v1
   ```
2. **Tài khoản mặc định sau khi migrate:**
   - **Web Admin:** `admin` / `Admin@123!` (vai trò `admin`).
   - **App Mobile (Android & iPhone):** `kythuat01@company.vn` (hoặc `kythuat01`) / `MatKhauBaoMat123!` (vai trò `technician`).
3. **Kết nối từ Android & iPhone:** Dùng đúng địa chỉ như bảng ở **Mục 6.2** (`http://127.0.0.1:8080/api/v1` cho iOS Simulator, `http://10.0.2.2:8080/api/v1` cho Android Emulator, hoặc `http://<IP_LAN>:8080/api/v1` cho máy thật).
4. **Chạy kiểm thử tích hợp API + PostgreSQL:**
   ```bash
   cd backend_api
   env NO_PROXY="127.0.0.1,localhost" no_proxy="127.0.0.1,localhost" npx tsx tests/api.integration.ts
   ```

### 10.2. Web App Quản lý (`web_admin/`)

1. Khởi chạy giao diện web (tự động proxy `/api` tới `http://127.0.0.1:8080`):
   ```bash
   cd web_admin
   npm install
   npm run dev
   ```
2. Mở trình duyệt tại `http://localhost:5173` và đăng nhập bằng `admin` / `Admin@123!`.
3. **Hai chức năng chính:**
   - **Giám sát trực tuyến:** Bản đồ OpenStreetMap (Leaflet) cập nhật real-time qua SSE (`/api/v1/admin/stream`) hiển thị các tuyến đang tuần tra (`in_progress` / `paused`), lộ trình GPS, vị trí hiện tại của kỹ thuật viên và ảnh hiện trường đã chụp.
   - **Cấp quyền người dùng:** Tạo mới tài khoản (`username`, `password`, `role`: `Kỹ thuật viên` / `Điều hành` / `Quản trị viên`), đổi mật khẩu, sửa quyền và khóa/mở khóa tài khoản.
