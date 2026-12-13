import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/connection/database_connection.dart';
import '../../../../core/network/connectivity_monitor.dart';
import '../../../../core/sync/presentation/providers/sync_providers.dart';
import '../../data/repositories/report_repository_impl.dart';
import '../../domain/entities/patrol_summary_entity.dart';
import '../../domain/repositories/i_report_repository.dart';
import '../../domain/usecases/build_patrol_summary_usecase.dart';
import '../../domain/usecases/submit_patrol_report_usecase.dart';

final Provider<IReportRepository> reportRepositoryProvider =
    Provider<IReportRepository>((Ref ref) {
  return ReportRepositoryImpl(
    database: ref.watch(appDatabaseProvider),
    connectivityMonitor: ref.watch(connectivityMonitorProvider),
    syncCoordinator: ref.watch(syncCoordinatorProvider),
  );
});

final patrolSummaryProvider =
    FutureProvider.autoDispose.family<PatrolSummaryEntity, String>(
  (Ref ref, String patrolId) {
    return BuildPatrolSummaryUseCase(ref.watch(reportRepositoryProvider))(
      patrolId,
    );
  },
);

final patrolReportByPatrolProvider =
    StreamProvider.autoDispose.family<PatrolReportEntity?, String>(
  (Ref ref, String patrolId) {
    return ref.watch(reportRepositoryProvider).watchReportForPatrol(patrolId);
  },
);

final patrolReportsHistoryStreamProvider =
    StreamProvider.autoDispose<List<PatrolReportEntity>>((Ref ref) {
  return ref.watch(reportRepositoryProvider).watchAllReports();
});

class PatrolReportActionState {
  const PatrolReportActionState({
    this.isSubmitting = false,
    this.lastResult,
    this.errorMessageVi,
  });

  final bool isSubmitting;
  final ReportSubmissionResult? lastResult;
  final String? errorMessageVi;

  PatrolReportActionState copyWith({
    bool? isSubmitting,
    ReportSubmissionResult? lastResult,
    bool clearLastResult = false,
    String? errorMessageVi,
    bool clearError = false,
  }) {
    return PatrolReportActionState(
      isSubmitting: isSubmitting ?? this.isSubmitting,
      lastResult: clearLastResult ? null : (lastResult ?? this.lastResult),
      errorMessageVi:
          clearError ? null : (errorMessageVi ?? this.errorMessageVi),
    );
  }
}

class PatrolReportController extends Notifier<PatrolReportActionState> {
  @override
  PatrolReportActionState build() => const PatrolReportActionState();

  Future<ReportSubmissionResult?> submitReport({
    required String patrolId,
    required String? summaryNote,
    bool forceSyncManualPhotos = false,
  }) async {
    if (state.isSubmitting) return null;
    state = state.copyWith(
      isSubmitting: true,
      clearError: true,
      clearLastResult: true,
    );
    try {
      final ReportSubmissionResult result = await SubmitPatrolReportUseCase(
        ref.read(reportRepositoryProvider),
      )(
        patrolId: patrolId,
        summaryNote: summaryNote,
        forceSyncManualPhotos: forceSyncManualPhotos,
      );
      if (!ref.mounted) return result;
      state = state.copyWith(isSubmitting: false, lastResult: result);
      return result;
    } catch (e) {
      if (!ref.mounted) return null;
      state = state.copyWith(
        isSubmitting: false,
        errorMessageVi:
            'Không thể gửi báo cáo tuần tra lúc này. Vui lòng thử lại.',
      );
      return null;
    }
  }

  Future<ReportSubmissionResult?> retrySync(String patrolId) async {
    if (state.isSubmitting) return null;
    state = state.copyWith(
      isSubmitting: true,
      clearError: true,
      clearLastResult: true,
    );
    try {
      final ReportSubmissionResult result = await SubmitPatrolReportUseCase(
        ref.read(reportRepositoryProvider),
      ).retrySync(patrolId);
      if (!ref.mounted) return result;
      state = state.copyWith(isSubmitting: false, lastResult: result);
      return result;
    } catch (e) {
      if (!ref.mounted) return null;
      state = state.copyWith(
        isSubmitting: false,
        errorMessageVi: 'Không thể đồng bộ lại báo cáo. Vui lòng thử lại.',
      );
      return null;
    }
  }
}

final NotifierProvider<PatrolReportController, PatrolReportActionState>
    patrolReportControllerProvider =
    NotifierProvider.autoDispose<PatrolReportController, PatrolReportActionState>(
  PatrolReportController.new,
);
