import '../../../../core/constants/app_strings_vi.dart';

/// Chuỗi hiển thị, trạng thái GPS, thông báo tiến trình và lỗi tiếng Việt cho tính năng Camera (Pure Dart).
abstract final class CameraStringsVi {
  static const String watermarkLatPrefix = 'Vĩ độ';
  static const String watermarkLngPrefix = 'Kinh độ';

  static String gpsReadyStatus(double latitude, double longitude) =>
      'GPS sẵn sàng: ${latitude.toStringAsFixed(6)}, ${longitude.toStringAsFixed(6)}';

  static String gpsLastKnownStatus(double latitude, double longitude) =>
      'Đang dùng vị trí gần nhất: ${latitude.toStringAsFixed(6)}, ${longitude.toStringAsFixed(6)}';

  static const String gpsSearchingStatus = 'Đang tìm tín hiệu GPS...';

  static const String zeroGpsFixWarning = AppStringsVi.zeroGpsFixWarning;

  static String uploadingPhotoProgress(int current, int total) =>
      'Đang tải ảnh $current/$total';

  static String pendingPhotosCountLabel(int count) => '$count ảnh chờ đồng bộ';

  static String syncCompletedLabel(int synced, int total) =>
      'Đã đồng bộ $synced/$total ảnh';

  static const String syncPausedDueToAuthWarning = AppStringsVi.syncError401;

  static const String cameraInitError =
      'Không thể khởi tạo camera trên thiết bị.';

  static const String simulatorCameraFallbackHint =
      'Thiết bị không có camera vật lý (ví dụ iOS Simulator). Bạn có thể chọn ảnh từ máy hoặc tạo ảnh mẫu để kiểm thử đóng dấu GPS & đồng bộ.';

  static const String pickPhotoFromDeviceButton = 'Chọn ảnh từ thiết bị';

  static const String createSamplePhotoButton = 'Tạo ảnh mẫu (Simulator)';

  static const String cameraNotInitializedError =
      'Camera chưa sẵn sàng để chụp ảnh.';

  static const String cameraCaptureError =
      'Không thể chụp ảnh. Vui lòng thử lại.';

  static const String cameraFlashError =
      'Thiết bị không hỗ trợ thay đổi chế độ đèn flash.';

  static const String photoDeleteError =
      'Không thể xóa tệp ảnh khỏi bộ nhớ thiết bị. Vui lòng thử lại.';

  static const String photoSyncUnexpectedError =
      'Quá trình đồng bộ ảnh gặp sự cố ngoài dự kiến. Vui lòng thử lại.';

  static const String photoFileNotFoundError =
      'Không tìm thấy tệp ảnh trên thiết bị.';

  static const String watermarkProcessError =
      'Không thể xử lý và đóng dấu tọa độ lên ảnh.';

  static const String patrolSessionNotFoundError =
      'Không tìm thấy phiên tuần tra để lưu ảnh.';

  static const String manualDeleteConfirmationRequiredError =
      'Vui lòng xác nhận trước khi xóa ảnh gốc khỏi thiết bị.';

  static String unsyncedPhotoDeleteBlocked(int skippedCount) =>
      'Không thể xóa $skippedCount ảnh chưa đồng bộ lên máy chủ. Ảnh gốc chưa đồng bộ được giữ an toàn trên thiết bị.';

  static String syncedPhotosDeletedNotice(int deletedCount) =>
      'Đã xóa $deletedCount ảnh gốc đã đồng bộ khỏi bộ nhớ thiết bị.';
}
