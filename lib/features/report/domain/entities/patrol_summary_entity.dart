/// Thực thể tổng hợp dữ liệu cho màn hình Tổng hợp kết quả tuần tra (Pure Dart).
class PatrolSummaryEntity {
  const PatrolSummaryEntity({
    required this.patrolId,
    required this.technicianId,
    required this.technicianEmail,
    required this.technicianName,
    required this.routeCode,
    this.patrolName,
    this.initialNote,
    this.referenceRouteId,
    this.referenceRouteName,
    required this.status,
    required this.startedAt,
    this.endedAt,
    required this.totalDistanceM,
    required this.activeDurationSec,
    required this.gpsPointCount,
    required this.pendingGpsCount,
    required this.photoCount,
    required this.pendingPhotoCount,
    this.existingSummaryNote,
    this.reportSyncStatus,
  });

  final String patrolId;
  final String technicianId;
  final String technicianEmail;
  final String technicianName;
  final String routeCode;
  final String? patrolName;
  final String? initialNote;
  final String? referenceRouteId;
  final String? referenceRouteName;
  final String status;
  final String startedAt;
  final String? endedAt;
  final double totalDistanceM;
  final int activeDurationSec;
  final int gpsPointCount;
  final int pendingGpsCount;
  final int photoCount;
  final int pendingPhotoCount;
  final String? existingSummaryNote;
  final String? reportSyncStatus;

  bool get isSubmitted => reportSyncStatus == 'synced';
}

/// Thực thể báo cáo kết thúc tuần tra đã lưu cục bộ (Pure Dart).
class PatrolReportEntity {
  const PatrolReportEntity({
    required this.id,
    required this.patrolId,
    required this.technicianId,
    required this.technicianEmail,
    required this.technicianName,
    required this.routeCode,
    required this.totalDistanceM,
    required this.activeDurationSec,
    required this.gpsPointCount,
    required this.photoCount,
    this.summaryNote,
    required this.startedAt,
    required this.endedAt,
    required this.submittedAt,
    required this.syncStatus,
    this.syncError,
  });

  final String id;
  final String patrolId;
  final String technicianId;
  final String technicianEmail;
  final String technicianName;
  final String routeCode;
  final double totalDistanceM;
  final int activeDurationSec;
  final int gpsPointCount;
  final int photoCount;
  final String? summaryNote;
  final String startedAt;
  final String endedAt;
  final String submittedAt;
  final String syncStatus;
  final String? syncError;
}

/// Kết quả nghiệp vụ khi gửi báo cáo tuần tra.
enum ReportSubmissionOutcome {
  syncedOnline,
  savedOfflinePendingSync,
  syncFailedSavedLocally,
  requiresManualPhotoSyncConfirmation,
}

/// Kết quả trả về từ `SubmitPatrolReportUseCase`.
class ReportSubmissionResult {
  const ReportSubmissionResult({
    required this.outcome,
    this.report,
    this.pendingPhotoCount = 0,
    this.messageVi,
  });

  final ReportSubmissionOutcome outcome;
  final PatrolReportEntity? report;
  final int pendingPhotoCount;
  final String? messageVi;
}
