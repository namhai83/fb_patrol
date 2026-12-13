import '../entities/patrol_summary_entity.dart';

/// Giao diện kho lưu trữ báo cáo tổng hợp tuần tra (Pure Dart).
abstract interface class IReportRepository {
  Future<PatrolSummaryEntity> buildSummaryForPatrol(String patrolId);

  Stream<PatrolReportEntity?> watchReportForPatrol(String patrolId);

  Stream<List<PatrolReportEntity>> watchAllReports();

  Future<ReportSubmissionResult> submitReport({
    required String patrolId,
    required String? summaryNote,
    bool forceSyncManualPhotos = false,
  });

  Future<ReportSubmissionResult> retryReportSync(String patrolId);
}
