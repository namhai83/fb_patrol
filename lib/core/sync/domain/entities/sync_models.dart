/// Thực thể phiên tuần tra phục vụ tầng đồng bộ (Pure Dart).
class PatrolSessionEntity {
  const PatrolSessionEntity({
    required this.id,
    required this.technicianId,
    required this.technicianEmail,
    required this.technicianName,
    required this.routeCode,
    required this.patrolName,
    this.initialNote,
    this.referenceRouteId,
    this.referenceRouteName,
    required this.status,
    required this.gpsIntervalSec,
    required this.gpsDistanceFilterM,
    required this.startedAt,
    this.pausedAt,
    this.endedAt,
    required this.activeDurationSec,
    required this.totalDistanceM,
    required this.currentSegmentIndex,
    this.summaryNote,
    this.submittedAt,
    required this.syncStatus,
    this.lastSyncError,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String technicianId;
  final String technicianEmail;
  final String technicianName;
  final String routeCode;
  final String patrolName;
  final String? initialNote;
  final String? referenceRouteId;
  final String? referenceRouteName;
  final String status;
  final int gpsIntervalSec;
  final double gpsDistanceFilterM;
  final DateTime startedAt;
  final DateTime? pausedAt;
  final DateTime? endedAt;
  final int activeDurationSec;
  final double totalDistanceM;
  final int currentSegmentIndex;
  final String? summaryNote;
  final DateTime? submittedAt;
  final String syncStatus;
  final String? lastSyncError;
  final DateTime createdAt;
  final DateTime updatedAt;
}

/// Thực thể điểm GPS phục vụ đồng bộ lô (Pure Dart).
class GpsPointEntity {
  const GpsPointEntity({
    required this.id,
    required this.patrolId,
    required this.sequenceNo,
    required this.segmentIndex,
    required this.latitude,
    required this.longitude,
    required this.altitude,
    required this.accuracy,
    required this.speed,
    required this.timestamp,
    required this.syncStatus,
    this.syncedAt,
    required this.createdAt,
  });

  final String id;
  final String patrolId;
  final int sequenceNo;
  final int segmentIndex;
  final double latitude;
  final double longitude;
  final double altitude;
  final double accuracy;
  final double speed;
  final DateTime timestamp;
  final String syncStatus;
  final DateTime? syncedAt;
  final DateTime createdAt;
}

/// Thực thể ảnh hiện trường phục vụ tải lên (Pure Dart).
class PatrolPhotoEntity {
  const PatrolPhotoEntity({
    required this.id,
    required this.patrolId,
    required this.technicianId,
    required this.localFilePath,
    required this.localFileDeleted,
    required this.fileName,
    required this.fileSizeBytes,
    required this.fileSha256,
    this.remoteStoragePath,
    required this.latitude,
    required this.longitude,
    this.altitude,
    required this.capturedAt,
    required this.watermarkText,
    required this.exifWritten,
    this.note,
    required this.syncStatus,
    this.lastSyncError,
    this.syncedAt,
    required this.createdAt,
  });

  final String id;
  final String patrolId;
  final String technicianId;
  final String localFilePath;
  final bool localFileDeleted;
  final String fileName;
  final int fileSizeBytes;
  final String fileSha256;
  final String? remoteStoragePath;
  final double latitude;
  final double longitude;
  final double? altitude;
  final DateTime capturedAt;
  final String watermarkText;
  final bool exifWritten;
  final String? note;
  final String syncStatus;
  final String? lastSyncError;
  final DateTime? syncedAt;
  final DateTime createdAt;
}

/// Tham chiếu ảnh đính kèm trong payload gửi báo cáo hoàn tất (Pure Dart).
class PatrolReportPhotoRef {
  const PatrolReportPhotoRef({
    required this.id,
    required this.latitude,
    required this.longitude,
    required this.capturedAt,
    this.note,
    required this.remoteStoragePath,
  });

  final String id;
  final double latitude;
  final double longitude;
  final DateTime capturedAt;
  final String? note;
  final String remoteStoragePath;
}

/// Payload báo cáo tổng hợp gửi ở Bước 4 `submitCompletedReport` (Pure Dart).
class PatrolReportPayload {
  const PatrolReportPayload({
    required this.id,
    required this.patrolId,
    required this.technicianId,
    required this.technicianEmail,
    required this.technicianName,
    required this.routeCode,
    required this.patrolName,
    this.initialNote,
    this.referenceRouteName,
    required this.startedAt,
    required this.endedAt,
    required this.activeDurationSec,
    required this.totalDistanceM,
    required this.gpsPointCount,
    required this.photoCount,
    this.summaryNote,
    required this.submittedAt,
    required this.photos,
    required this.createdAt,
  });

  final String id;
  final String patrolId;
  final String technicianId;
  final String technicianEmail;
  final String technicianName;
  final String routeCode;
  final String patrolName;
  final String? initialNote;
  final String? referenceRouteName;
  final DateTime startedAt;
  final DateTime endedAt;
  final int activeDurationSec;
  final double totalDistanceM;
  final int gpsPointCount;
  final int photoCount;
  final String? summaryNote;
  final DateTime submittedAt;
  final List<PatrolReportPhotoRef> photos;
  final DateTime createdAt;
}

/// Kết quả đẩy lô GPS lên máy chủ (Pure Dart).
class SyncBatchResult {
  const SyncBatchResult({
    required this.patrolId,
    required this.acceptedIds,
    required this.duplicateIds,
    this.serverReceivedAt,
  });

  final String patrolId;
  final List<String> acceptedIds;
  final List<String> duplicateIds;
  final DateTime? serverReceivedAt;

  List<String> get allSyncedIds => <String>[...acceptedIds, ...duplicateIds];
}

/// Kết quả gửi báo cáo hoàn chỉnh ở Bước 4 (Pure Dart).
class ReportSubmitResult {
  const ReportSubmitResult({
    required this.patrolId,
    required this.reportId,
    required this.status,
    this.serverReportCode,
    this.ingestedAt,
  });

  final String patrolId;
  final String reportId;
  final String status;
  final String? serverReportCode;
  final DateTime? ingestedAt;
}

/// Ngoại lệ chuẩn hóa của tầng đồng bộ (Pure Dart).
class SyncException implements Exception {
  const SyncException({
    this.statusCode,
    this.errorCode,
    required this.messageVi,
    this.technicalDetail,
    this.isNetworkError = false,
  });

  final int? statusCode;
  final String? errorCode;
  final String messageVi;
  final String? technicalDetail;
  final bool isNetworkError;

  bool get isBadRequest => statusCode == 400;
  bool get isUnauthorized => statusCode == 401;
  bool get isConflict => statusCode == 409;
  bool get isPayloadTooLarge => statusCode == 413;
  bool get isUnprocessableEntity => statusCode == 422;
  bool get isServerTransient =>
      statusCode == 500 || statusCode == 503 || isNetworkError;

  @override
  String toString() =>
      'SyncException(statusCode: $statusCode, errorCode: $errorCode, messageVi: $messageVi)';
}

/// Kết quả kiểm tra điều kiện chuyển đổi Adapter đồng bộ giữa phiên (Pure Dart).
class AdapterSwitchCheckResult {
  const AdapterSwitchCheckResult({
    required this.allowed,
    this.reasonVi,
    required this.pendingOutboxCount,
    required this.authProviderMismatch,
  });

  final bool allowed;
  final String? reasonVi;
  final int pendingOutboxCount;
  final bool authProviderMismatch;
}

/// Ngoại lệ khi chuyển Adapter đồng bộ bị chặn bởi Mid-Session Switch Guard (Pure Dart).
class AdapterSwitchBlockedException implements Exception {
  const AdapterSwitchBlockedException(this.checkResult);

  final AdapterSwitchCheckResult checkResult;

  String get messageVi =>
      checkResult.reasonVi ??
      'Không thể chuyển đổi máy chủ đồng bộ khi còn dữ liệu chưa đồng bộ hoặc lệch phiên đăng nhập.';

  @override
  String toString() => 'AdapterSwitchBlockedException($messageVi)';
}

/// Tóm tắt kết quả một lượt chạy [SyncCoordinator] (Pure Dart).
class SyncRunSummary {
  const SyncRunSummary({
    required this.syncedSessions,
    required this.syncedGpsPoints,
    required this.syncedPhotos,
    required this.syncedReports,
    required this.pausedDueToAuth,
    required this.errorsVi,
  });

  final int syncedSessions;
  final int syncedGpsPoints;
  final int syncedPhotos;
  final int syncedReports;
  final bool pausedDueToAuth;
  final List<String> errorsVi;

  bool get hasErrors => errorsVi.isNotEmpty || pausedDueToAuth;
}
