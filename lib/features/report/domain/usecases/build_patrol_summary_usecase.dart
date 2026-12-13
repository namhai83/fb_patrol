import '../entities/patrol_summary_entity.dart';
import '../repositories/i_report_repository.dart';

/// UseCase tổng hợp số liệu phiên tuần tra cho màn hình Tổng hợp kết quả.
class BuildPatrolSummaryUseCase {
  const BuildPatrolSummaryUseCase(this._repository);

  final IReportRepository _repository;

  Future<PatrolSummaryEntity> call(String patrolId) {
    return _repository.buildSummaryForPatrol(patrolId);
  }
}
