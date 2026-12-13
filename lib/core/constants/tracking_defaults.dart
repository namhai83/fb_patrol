/// Hằng số mặc định cho hệ thống định vị, hàng đợi đồng bộ, CSDL và camera.
abstract final class TrackingDefaults {
  /// Chu kỳ ghi nhận tọa độ GPS mặc định (giây).
  static const int gpsIntervalSec = 10;

  /// Khoảng cách tối thiểu ghi nhận tọa độ GPS mặc định (mét).
  static const double gpsDistanceFilterM = 15.0;

  /// Bộ lọc OS distanceFilter = 0 để thực thi chính xác logic Dual-Trigger OR.
  static const int gpsStreamDistanceFilterM = 0;

  /// Chu kỳ lấy mẫu từ OS Android Location (giây).
  static const int androidLocationIntervalSec = 5;

  /// Số lượng điểm GPS tối đa trong mỗi lô đồng bộ.
  static const int gpsBatchSize = 100;

  /// Chuỗi thời gian backoff (giây) khi thử lại hàng đợi đồng bộ.
  static const List<int> retryBackoffSeconds = <int>[5, 15, 45, 120, 300];

  /// Tên file cơ sở dữ liệu SQLite cục bộ (Drift WAL).
  static const String dbFileName = 'fiber_patrol.sqlite';

  /// Tên cổng IsolateNameServer phục vụ cầu nối DriftIsolate giữa UI và Background.
  static const String dbIsolatePortName = 'fiber_patrol_db_port';

  /// Thời gian chờ tối đa khi kết nối SendPort của DriftIsolate.
  static const Duration dbPortConnectTimeout = Duration(seconds: 1);

  /// SQLite busy_timeout (mili-giây) khi chạy ở WAL mode.
  static const int dbBusyTimeoutMs = 5000;

  /// Định dạng ngày giờ hiển thị UI & watermark (giờ địa phương VN).
  static const String watermarkDateFormat = 'dd/MM/yyyy HH:mm:ss';

  /// Tên thư mục lưu trữ ảnh hiện trường bền vững trong ApplicationDocumentsDirectory.
  static const String photoFolderName = 'patrol_photos';

  /// Chiều rộng/cao tối đa khi nén ảnh JPEG hiện trường (px).
  static const int maxPhotoDimensionPx = 1920;

  /// Chất lượng nén JPEG (0–100).
  static const int jpegQuality = 86;

  /// ID kênh thông báo Android Foreground Service.
  static const String fgChannelId = 'fiber_patrol_gps_channel';

  /// ID thông báo Android Foreground Service.
  static const int fgNotificationId = 256;

  /// Đường dẫn URL mặc định cho Server nội bộ (giả lập/staging).
  static const String defaultDirectServerBaseUrl =
      'https://patrol-api.internal.vn/api/v1';

  /// Template URL bản đồ OpenStreetMap mặc định.
  static const String defaultMapTileUrl =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
}
