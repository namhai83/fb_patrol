import '../../../../core/utils/geo_math.dart';
import '../constants/camera_strings_vi.dart';

/// Nguồn tọa độ GPS dùng khi chụp ảnh hiện trường (Pure Dart).
enum PhotoGpsFixSource {
  live,
  sessionLastPoint,
  deviceLastKnown,
}

/// Tọa độ GPS hợp lệ gắn vào ảnh hiện trường (Pure Dart).
class PhotoGpsFix {
  const PhotoGpsFix({
    required this.latitude,
    required this.longitude,
    this.altitude,
    this.accuracy,
    required this.capturedAt,
    required this.source,
  });

  final double latitude;
  final double longitude;
  final double? altitude;
  final double? accuracy;
  final DateTime capturedAt;
  final PhotoGpsFixSource source;

  bool get isLastKnown => source != PhotoGpsFixSource.live;

  bool get isValid =>
      GeoMath.isValidWgs84(latitude, longitude) &&
      !GeoMath.isNullIsland(latitude, longitude);

  String get statusMessageVi => isLastKnown
      ? CameraStringsVi.gpsLastKnownStatus(latitude, longitude)
      : CameraStringsVi.gpsReadyStatus(latitude, longitude);
}

/// Dữ liệu đầu vào đóng dấu Watermark:
/// CHỈ nhận Vĩ độ, Kinh độ và Thời gian chụp (TUYỆT ĐỐI KHÔNG chứa mã tuyến, tên KTV hoặc ghi chú).
class WatermarkPayload {
  const WatermarkPayload({
    required this.latitude,
    required this.longitude,
    required this.capturedAt,
  });

  final double latitude;
  final double longitude;
  final DateTime capturedAt;
}

/// Tiến trình đồng bộ hàng đợi ảnh hiện trường (`X/Y`) (Pure Dart).
class PhotoSyncProgress {
  const PhotoSyncProgress({
    required this.isSyncing,
    required this.totalPhotos,
    required this.syncedPhotos,
    required this.failedPhotos,
    required this.pendingPhotos,
    required this.currentIndex,
    this.currentFileName,
    required this.pausedDueToAuth,
    required this.errorsVi,
  });

  const PhotoSyncProgress.idle()
      : isSyncing = false,
        totalPhotos = 0,
        syncedPhotos = 0,
        failedPhotos = 0,
        pendingPhotos = 0,
        currentIndex = 0,
        currentFileName = null,
        pausedDueToAuth = false,
        errorsVi = const <String>[];

  final bool isSyncing;
  final int totalPhotos;
  final int syncedPhotos;
  final int failedPhotos;
  final int pendingPhotos;
  final int currentIndex;
  final String? currentFileName;
  final bool pausedDueToAuth;
  final List<String> errorsVi;

  int get processedPhotos => syncedPhotos + failedPhotos;

  double get fraction =>
      totalPhotos <= 0 ? 0.0 : (processedPhotos / totalPhotos).clamp(0.0, 1.0);
}

/// Kết quả thao tác xóa thủ công ảnh gốc đã đồng bộ trên thiết bị (Pure Dart).
class ManualPhotoDeleteResult {
  const ManualPhotoDeleteResult({
    required this.deletedIds,
    required this.skippedUnsyncedIds,
    required this.missingFileIds,
    this.warningMessageVi,
  });

  final List<String> deletedIds;
  final List<String> skippedUnsyncedIds;
  final List<String> missingFileIds;
  final String? warningMessageVi;

  bool get hasSkippedUnsynced => skippedUnsyncedIds.isNotEmpty;
}

/// Ngoại lệ nghiệp vụ tính năng Camera & Đồng bộ ảnh (Pure Dart).
sealed class CameraDomainException implements Exception {
  const CameraDomainException(this.messageVi);

  final String messageVi;

  @override
  String toString() => '$runtimeType($messageVi)';
}

/// Chặn chụp ảnh khi không có tọa độ GPS hợp lệ hoặc rơi vào Null Island `(0.0, 0.0)`.
class MissingValidGpsFixException extends CameraDomainException {
  const MissingValidGpsFixException([
    super.messageVi = CameraStringsVi.zeroGpsFixWarning,
  ]);
}

/// Lỗi giải mã/xử lý ảnh hoặc đóng dấu Watermark.
class PhotoProcessingException extends CameraDomainException {
  const PhotoProcessingException([
    super.messageVi = CameraStringsVi.watermarkProcessError,
  ]);
}

/// Chặn xóa ảnh gốc khi người dùng chưa xác nhận hoặc ảnh chưa đồng bộ.
class UnsyncedPhotoDeletionBlockedException extends CameraDomainException {
  const UnsyncedPhotoDeletionBlockedException(super.messageVi);
}

/// Lỗi khởi tạo hoặc thao tác chụp từ Camera.
class CameraCaptureException extends CameraDomainException {
  const CameraCaptureException([
    super.messageVi = CameraStringsVi.cameraCaptureError,
  ]);
}

/// Lỗi không tìm thấy phiên tuần tra đích khi lưu ảnh.
class PatrolSessionMissingException extends CameraDomainException {
  const PatrolSessionMissingException([
    super.messageVi = CameraStringsVi.patrolSessionNotFoundError,
  ]);
}
