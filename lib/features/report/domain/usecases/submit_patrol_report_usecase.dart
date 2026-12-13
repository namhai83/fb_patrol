import '../entities/patrol_summary_entity.dart';
import '../repositories/i_report_repository.dart';

/// UseCase đóng gói và gửi báo cáo tuần tra về Cloud/Server.
class SubmitPatrolReportUseCase {
  const SubmitPatrolReportUseCase(this._repository);

  final IReportRepository _repository;

  Future<ReportSubmissionResult> call({
    required String patrolId,
    required String? summaryNote,
    bool forceSyncManualPhotos = false,
  }) {
    return _repository.submitReport(
      patrolId: patrolId,
      summaryNote: summaryNote,
      forceSyncManualPhotos: forceSyncManualPhotos,
    );
  }

  Future<ReportSubmissionResult> retrySync(String patrolId) {
    return _repository.retryReportSync(patrolId);
  }
}
