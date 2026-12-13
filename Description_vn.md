/teamwork Xây dựng ứng dụng di động đa nền tảng chạy trên cả Android và iOS bằng Flutter có tên "FiberPatrol" (Tuần tra cáp quang) phục vụ kỹ thuật viên viễn thông tuần tra tuyến cáp quang. Toàn bộ giao diện người dùng, thông báo và nhãn hiển thị phải bằng tiếng Việt.

### 1. Kiến trúc kỹ thuật & Công nghệ (Offline-First)
- **Framework:** Flutter (phiên bản ổn định mới nhất), áp dụng Clean Architecture và Riverpod để quản lý trạng thái.
- **Cơ sở dữ liệu cục bộ trên thiết bị:** SQLite (dùng `drift` hoặc `sqflite`) đóng vai trò nguồn dữ liệu gốc (Single Source of Truth) giúp ứng dụng hoạt động trơn tru khi mất sóng.
- **Tầng đồng bộ dữ liệu linh hoạt (`ISyncRepository`):**
  1. **`SupabaseStagingSyncAdapter` (Mặc định - Cloud trung gian):** Sử dụng Supabase (Auth, PostgreSQL, Storage) làm bộ đệm lưu trữ tạm thời. Thiết kế kèm cơ chế đánh dấu phiên hoàn tất (`completed`) và tài liệu hóa hợp đồng JSON / Webhook để Server quản lý web nội bộ tự động kéo toàn bộ dữ liệu + hình ảnh về và gọi API xóa sạch dữ liệu tạm trên Supabase ngay sau khi đồng bộ thành công.
  2. **`DirectServerSyncAdapter` (Dự phòng chuyển đổi trực tiếp):** Chuẩn bị sẵn file adapter hoàn chỉnh kết nối trực tiếp tới REST API của Server nội bộ (cấu hình qua Base URL và Token) để có thể chuyển đổi từ Cloud trung gian sang bắn thẳng về Server nội bộ bất cứ lúc nào mà không phải sửa logic nghiệp vụ.
- **Bản đồ & Định vị chạy ngầm:** `geolocator` kết hợp Foreground Service / Background Location (`flutter_background_geolocation` hoặc `workmanager` + platform location stream) để ghi nhận tọa độ liên tục khi khóa màn hình hoặc chạy ngầm; `flutter_map` (OpenStreetMap) hoặc `google_maps_flutter` để hiển thị bản đồ và lộ trình.

### 2. Các chức năng cốt lõi

#### A. Đăng nhập & Định danh kỹ thuật viên
- Đăng nhập bằng tài khoản **Email và Mật khẩu** (qua Supabase Auth), lưu phiên đăng nhập cục bộ để kỹ thuật viên vẫn mở và sử dụng được ứng dụng ở khu vực không có sóng.
- Tự động gắn thông tin định danh (Email, User ID, Tên kỹ thuật viên) vào mọi phiên tuần tra và báo cáo kết thúc.

#### B. Nạp trước tuyến cáp tham chiếu (Tùy chọn)
- Cho phép kỹ thuật viên chủ động chọn và nạp trước file tuyến cáp tham chiếu từ bộ nhớ thiết bị lên bản đồ trước khi xuất phát để quan sát và bám tuyến trong quá trình di chuyển, hỗ trợ đầy đủ 3 định dạng:
  1. **`.kml`:** Phân tích thẻ `<LineString>` để vẽ đường tuyến cáp và `<Placemark>` để đánh dấu các điểm mốc (cột, măng xông, trạm).
  2. **`.geojson`:** Phân tích các đối tượng `LineString`, `MultiLineString` và `Point`.
  3. **`.csv` (Danh sách tọa độ điểm):** Đọc danh sách tọa độ các điểm theo thứ tự tuyến (tự động nhận diện các cột phổ biến như `lat`/`latitude`, `lng`/`lon`/`longitude`, và cột tùy chọn `name`/`stt`/`note`), tự động nối các điểm thành đường tuyến (polyline) trên bản đồ kèm các điểm đánh dấu (marker).
- Lưu cache tuyến cáp đã nạp vào bộ nhớ cục bộ để hiển thị ngay cả khi mất mạng.

#### C. Tracking GPS chạy ngầm & Lưu đệm khi mất sóng
- Cho phép Bắt đầu, Tạm dừng, Tiếp tục và Kết thúc một phiên tuần tra (nhập/chọn mã tuyến hoặc tên đợt tuần tra và ghi chú ban đầu).
- Ghi nhận tọa độ GPS thô (`latitude`, `longitude`, `altitude`, `accuracy`, `speed`, `timestamp`) theo chu kỳ cấu hình (mặc định 10 giây hoặc 15 mét) ngay cả khi ứng dụng chạy ngầm hoặc tắt màn hình.
- **Xử lý vùng mất sóng di động:** Khi mất kết nối mạng, ứng dụng âm thầm lưu toàn bộ tọa độ GPS thô vào hàng đợi SQLite cục bộ với trạng thái `sync_status = pending`. Theo dõi kết nối mạng (`connectivity_plus`) và tự động đồng bộ hàng loạt các tọa độ tồn đọng lên Cloud ngay khi có sóng trở lại.

#### D. Chụp ảnh hiện trường gắn Watermark & Đồng bộ linh hoạt
- Cho phép chụp ảnh trực tiếp trong ứng dụng trong suốt quá trình di chuyển (có thể nhập ghi chú ngắn cho ảnh nếu cần).
- Tự động xử lý ảnh sau khi chụp để **in chìm (watermark)** trực tiếp lên góc ảnh JPEG **chỉ gồm thông tin tọa độ GPS (Vĩ độ, Kinh độ) và Ngày/Giờ chụp** (không in tên tuyến cáp hay nhãn sự cố lên ảnh; đồng thời lưu tọa độ/thời gian vào EXIF).
- Hỗ trợ 2 chế độ đồng bộ ảnh (cho phép chuyển đổi dễ dàng trên giao diện):
  1. **Đồng bộ tự động:** Tự động tải ảnh đã gắn watermark lên Cloud ngay khi có kết nối mạng.
  2. **Đồng bộ thủ công:** Lưu ảnh trong hàng đợi trên máy, hiển thị số lượng ảnh chờ đồng bộ và cho phép kỹ thuật viên bấm nút **"Đồng bộ ảnh ngay"** kèm thanh tiến trình.
- **Quản lý bộ nhớ thiết bị:** Sau khi ảnh và báo cáo đã đồng bộ thành công lên Cloud/Server, ứng dụng **không tự động xóa ảnh gốc trên điện thoại**, chỉ đánh dấu trạng thái "Đã đồng bộ" và cung cấp chức năng để người dùng chủ động chọn xóa thủ công khi cần.

#### E. Kết thúc tuần tra & Gửi báo cáo về Server
- Khi bấm Kết thúc tuần tra, hiển thị màn hình tổng hợp toàn bộ quá trình: quãng đường di chuyển, thời gian thực hiện, bản đồ lộ trình đầy đủ, danh sách ảnh đã chụp và ô nhập **Ghi chú báo cáo tổng hợp**.
- Khi kỹ thuật viên xác nhận **"Gửi báo cáo tuần tra"**, ứng dụng đóng gói toàn bộ dữ liệu (thông tin kỹ thuật viên, toàn bộ chuỗi tọa độ GPS đã ghi nhận, danh sách ảnh kèm tọa độ/thời gian và ghi chú) đẩy lên Cloud/Server để hoàn tất quy trình bàn giao dữ liệu cho hệ thống web quản lý.

### 3. Yêu cầu thực thi cho nhóm Agent (`/teamwork`)
Phân chia công việc rõ ràng cho các agent chuyên trách (Kiến trúc & Tầng dữ liệu/Sync Adapter, Dịch vụ GPS chạy ngầm & Hàng đợi Offline, Bộ đọc tuyến cáp KML/GeoJSON/CSV & Bản đồ, Pipeline Camera & Watermark, Giao diện & Báo cáo tiếng Việt).
**Bước đầu tiên, hãy trình bày chi tiết: (1) Cấu trúc thư mục dự án, (2) Lược đồ cơ sở dữ liệu SQLite, (3) Hợp đồng dữ liệu JSON & luồng Webhook/Xóa dữ liệu tạm từ Supabase về Server nội bộ, và (4) Kế hoạch triển khai từng giai đoạn để tôi duyệt trước khi bắt đầu viết code.**

