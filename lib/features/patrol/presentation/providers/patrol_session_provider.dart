import 'dart:async';

import 'package:fiber_patrol/core/config/sync_config_provider.dart';
import 'package:fiber_patrol/core/database/app_database.dart';
import 'package:fiber_patrol/core/database/connection/database_connection.dart';
import 'package:fiber_patrol/core/network/connectivity_monitor.dart';
import 'package:fiber_patrol/core/sync/application/sync_coordinator.dart';
import 'package:fiber_patrol/core/sync/domain/entities/sync_models.dart';
import 'package:fiber_patrol/core/sync/presentation/providers/sync_providers.dart';
import 'package:fiber_patrol/features/auth/presentation/providers/auth_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/datasources/patrol_local_datasource.dart';
import '../../data/repositories/patrol_repository_impl.dart';
import '../../data/services/foreground_tracking_gateway.dart';
import '../../data/services/location_gateway.dart';
import '../../data/services/patrol_recovery_service.dart';
import '../../data/services/patrol_sync_trigger_service.dart';
import '../../domain/entities/patrol_session_entity.dart';
import '../../domain/repositories/i_patrol_repository.dart';
import '../../domain/services/i_patrol_tracking_gateway.dart';
import '../../domain/usecases/end_patrol_usecase.dart';
import '../../domain/usecases/pause_patrol_usecase.dart';
import '../../domain/usecases/resume_patrol_usecase.dart';
import '../../domain/usecases/start_patrol_usecase.dart';

/// Provider cổng định vị thiết bị (`geolocator`).
final Provider<ILocationGateway> locationGatewayProvider =
    Provider<ILocationGateway>(
  (Ref ref) => const GeolocatorLocationGateway(),
);

/// Provider cổng dịch vụ Foreground Tracking (`flutter_foreground_task`).
final Provider<IPatrolTrackingGateway> patrolTrackingGatewayProvider =
    Provider<IPatrolTrackingGateway>(
  (Ref ref) => ForegroundTrackingGateway(
    locationGateway: ref.watch(locationGatewayProvider),
  ),
);

/// Provider dịch vụ tự động kích hoạt đồng bộ khi mạng khôi phục.
final Provider<PatrolSyncTriggerService> patrolSyncTriggerServiceProvider =
    Provider<PatrolSyncTriggerService>((Ref ref) {
  final AppDatabase db = ref.watch(appDatabaseProvider);
  final ConnectivityMonitor connectivity =
      ref.watch(connectivityMonitorProvider);
  final SyncCoordinator coordinator = ref.watch(syncCoordinatorProvider);

  final PatrolSyncTriggerService service = PatrolSyncTriggerService(
    database: db,
    connectivityMonitor: connectivity,
    syncCoordinator: coordinator,
  );
  service.start(checkImmediately: true);
  ref.onDispose(() {
    unawaited(service.dispose());
  });
  return service;
});

/// Provider kho lưu trữ phiên tuần tra & hàng đợi GPS (SQLite Drift SSOT).
final Provider<IPatrolRepository> patrolRepositoryProvider =
    Provider<IPatrolRepository>((Ref ref) {
  final AppDatabase db = ref.watch(appDatabaseProvider);
  final PatrolSyncTriggerService syncTrigger =
      ref.watch(patrolSyncTriggerServiceProvider);

  return PatrolRepositoryImpl(
    localDatasource: PatrolLocalDatasource(db),
    onTriggerSync: () {
      unawaited(
        syncTrigger.triggerSyncIfOnline().then((_) {}, onError: (_) {}),
      );
    },
  );
});

/// Provider dịch vụ khôi phục phiên tuần tra chưa kết thúc sau Crash / OS Kill.
final Provider<PatrolRecoveryService> patrolRecoveryServiceProvider =
    Provider<PatrolRecoveryService>((Ref ref) {
  return PatrolRecoveryService(
    database: ref.watch(appDatabaseProvider),
    repository: ref.watch(patrolRepositoryProvider),
    trackingGateway: ref.watch(patrolTrackingGatewayProvider),
  );
});

/// Luồng phiên tuần tra đang mở (`active` hoặc `paused`) từ Drift SSOT.
final StreamProvider<PatrolSessionEntity?> ongoingPatrolStreamProvider =
    StreamProvider<PatrolSessionEntity?>(
  (Ref ref) => ref.watch(patrolRepositoryProvider).watchOngoingSession(),
);

/// Luồng chi tiết một phiên tuần tra theo `patrolId` (dùng cho màn hình Tổng hợp / Lịch sử).
final patrolSessionByIdProvider =
    StreamProvider.autoDispose.family<PatrolSessionEntity?, String>(
  (Ref ref, String patrolId) =>
      ref.watch(patrolRepositoryProvider).watchSessionById(patrolId),
);

/// Danh sách các phiên đã kết thúc cục bộ (`ended_local`) chờ gửi báo cáo.
final endedLocalPatrolsProvider =
    FutureProvider.autoDispose<List<PatrolSessionEntity>>(
  (Ref ref) => ref.watch(patrolRepositoryProvider).getEndedLocalSessions(),
);

/// Luồng lịch sử các phiên tuần tra của kỹ thuật viên đang đăng nhập.
final patrolHistoryStreamProvider =
    StreamProvider.autoDispose<List<PatrolSessionEntity>>((Ref ref) {
  final String? technicianId = ref.watch(
    authControllerProvider.select((AuthViewState s) => s.technician?.technicianId),
  );
  final IPatrolRepository repo = ref.watch(patrolRepositoryProvider);
  if (technicianId == null) {
    return Stream<List<PatrolSessionEntity>>.value(
      const <PatrolSessionEntity>[],
    );
  }
  return repo.watchHistoryForTechnician(technicianId);
});

/// Luồng chuỗi tọa độ GPS của một phiên tuần tra (sắp xếp theo `sequenceNo ASC`).
final patrolGpsPointsStreamProvider =
    StreamProvider.autoDispose.family<List<GpsPointEntity>, String>(
  (Ref ref, String patrolId) =>
      ref.watch(patrolRepositoryProvider).watchPointsForPatrol(patrolId),
);

/// Luồng đếm số điểm GPS còn ở trạng thái `pending` / `failed` của một phiên.
final pendingGpsCountStreamProvider =
    StreamProvider.autoDispose.family<int, String>(
  (Ref ref, String patrolId) =>
      ref.watch(patrolRepositoryProvider).watchPendingGpsCount(patrolId),
);

/// Trạng thái điều khiển vòng đời Tuần tra & Khôi phục phiên.
class PatrolControllerState {
  const PatrolControllerState({
    this.isBusy = false,
    this.errorMessageVi,
    this.recoveryBannerMessageVi,
    this.recoveryOutcome = PatrolRecoveryOutcome.none,
    this.pendingEndedLocalSession,
    this.lastSyncSummary,
  });

  final bool isBusy;
  final String? errorMessageVi;
  final String? recoveryBannerMessageVi;
  final PatrolRecoveryOutcome recoveryOutcome;
  final PatrolSessionEntity? pendingEndedLocalSession;
  final SyncRunSummary? lastSyncSummary;

  PatrolControllerState copyWith({
    bool? isBusy,
    String? errorMessageVi,
    bool clearError = false,
    String? recoveryBannerMessageVi,
    bool clearRecoveryBanner = false,
    PatrolRecoveryOutcome? recoveryOutcome,
    PatrolSessionEntity? pendingEndedLocalSession,
    bool clearPendingEndedLocalSession = false,
    SyncRunSummary? lastSyncSummary,
  }) {
    return PatrolControllerState(
      isBusy: isBusy ?? this.isBusy,
      errorMessageVi:
          clearError ? null : (errorMessageVi ?? this.errorMessageVi),
      recoveryBannerMessageVi: clearRecoveryBanner
          ? null
          : (recoveryBannerMessageVi ?? this.recoveryBannerMessageVi),
      recoveryOutcome: recoveryOutcome ?? this.recoveryOutcome,
      pendingEndedLocalSession: clearPendingEndedLocalSession
          ? null
          : (pendingEndedLocalSession ?? this.pendingEndedLocalSession),
      lastSyncSummary: lastSyncSummary ?? this.lastSyncSummary,
    );
  }
}

/// Controller điều khiển Bắt đầu / Tạm dừng / Tiếp tục / Kết thúc / Khôi phục Tuần tra.
class PatrolController extends Notifier<PatrolControllerState> {
  @override
  PatrolControllerState build() {
    ref.listen<SyncConfigState>(syncConfigProvider, (
      SyncConfigState? previous,
      SyncConfigState next,
    ) {
      if (previous == null ||
          previous.gpsIntervalSec != next.gpsIntervalSec ||
          previous.gpsDistanceFilterM != next.gpsDistanceFilterM) {
        unawaited(
          ref
              .read(patrolTrackingGatewayProvider)
              .updateThresholds(
                gpsIntervalSec: next.gpsIntervalSec,
                gpsDistanceFilterM: next.gpsDistanceFilterM,
              )
              .then((_) {}, onError: (_) {}),
        );
      }
    });

    return const PatrolControllerState();
  }

  Future<PatrolSessionEntity?> startPatrol({
    required String routeCode,
    String? patrolName,
    String? initialNote,
    String? referenceRouteId,
    String? referenceRouteName,
  }) async {
    state = state.copyWith(isBusy: true, clearError: true);
    final StartPatrolUseCase useCase = StartPatrolUseCase(
      repository: ref.read(patrolRepositoryProvider),
      trackingGateway: ref.read(patrolTrackingGatewayProvider),
    );

    try {
      final PatrolSessionEntity session = await useCase(
        StartPatrolInput(
          routeCode: routeCode,
          patrolName: patrolName,
          initialNote: initialNote,
          referenceRouteId: referenceRouteId,
          referenceRouteName: referenceRouteName,
        ),
      );
      if (!ref.mounted) return session;
      state = state.copyWith(
        isBusy: false,
        clearRecoveryBanner: true,
        clearPendingEndedLocalSession: true,
      );
      return session;
    } on PatrolDomainException catch (e) {
      if (!ref.mounted) return null;
      state = state.copyWith(isBusy: false, errorMessageVi: e.messageVi);
      return null;
    } catch (_) {
      if (!ref.mounted) return null;
      state = state.copyWith(
        isBusy: false,
        errorMessageVi:
            'Không thể bắt đầu phiên tuần tra lúc này. Vui lòng thử lại.',
      );
      return null;
    }
  }

  Future<PatrolSessionEntity?> pausePatrol(String patrolId) async {
    state = state.copyWith(isBusy: true, clearError: true);
    final PausePatrolUseCase useCase = PausePatrolUseCase(
      repository: ref.read(patrolRepositoryProvider),
      trackingGateway: ref.read(patrolTrackingGatewayProvider),
    );

    try {
      final PatrolSessionEntity updated = await useCase(patrolId);
      if (!ref.mounted) return updated;
      state = state.copyWith(isBusy: false);
      return updated;
    } on PatrolDomainException catch (e) {
      if (!ref.mounted) return null;
      state = state.copyWith(isBusy: false, errorMessageVi: e.messageVi);
      return null;
    } catch (_) {
      if (!ref.mounted) return null;
      state = state.copyWith(
        isBusy: false,
        errorMessageVi: 'Không thể tạm dừng phiên tuần tra. Vui lòng thử lại.',
      );
      return null;
    }
  }

  Future<PatrolSessionEntity?> resumePatrol(String patrolId) async {
    state = state.copyWith(isBusy: true, clearError: true);
    final ResumePatrolUseCase useCase = ResumePatrolUseCase(
      repository: ref.read(patrolRepositoryProvider),
      trackingGateway: ref.read(patrolTrackingGatewayProvider),
    );

    try {
      final PatrolSessionEntity updated = await useCase(patrolId);
      if (!ref.mounted) return updated;
      state = state.copyWith(isBusy: false);
      return updated;
    } on PatrolDomainException catch (e) {
      if (!ref.mounted) return null;
      state = state.copyWith(isBusy: false, errorMessageVi: e.messageVi);
      return null;
    } catch (_) {
      if (!ref.mounted) return null;
      state = state.copyWith(
        isBusy: false,
        errorMessageVi: 'Không thể tiếp tục phiên tuần tra. Vui lòng thử lại.',
      );
      return null;
    }
  }

  Future<PatrolSessionEntity?> endPatrol(String patrolId) async {
    state = state.copyWith(isBusy: true, clearError: true);
    final EndPatrolUseCase useCase = EndPatrolUseCase(
      repository: ref.read(patrolRepositoryProvider),
      trackingGateway: ref.read(patrolTrackingGatewayProvider),
    );

    try {
      final PatrolSessionEntity updated = await useCase(patrolId);
      if (!ref.mounted) return updated;
      state = state.copyWith(
        isBusy: false,
        clearRecoveryBanner: true,
        pendingEndedLocalSession: updated,
      );
      return updated;
    } on PatrolDomainException catch (e) {
      if (!ref.mounted) return null;
      state = state.copyWith(isBusy: false, errorMessageVi: e.messageVi);
      return null;
    } catch (_) {
      if (!ref.mounted) return null;
      state = state.copyWith(
        isBusy: false,
        errorMessageVi: 'Không thể kết thúc phiên tuần tra. Vui lòng thử lại.',
      );
      return null;
    }
  }

  Future<PatrolRecoveryResult> recoverOngoingPatrol() async {
    state = state.copyWith(isBusy: true, clearError: true);
    try {
      final PatrolRecoveryResult result =
          await ref.read(patrolRecoveryServiceProvider).recoverOnStartup();
      if (!ref.mounted) return result;
      state = state.copyWith(
        isBusy: false,
        recoveryOutcome: result.outcome,
        recoveryBannerMessageVi: result.bannerMessageVi,
        clearRecoveryBanner: result.bannerMessageVi == null,
        pendingEndedLocalSession:
            result.outcome == PatrolRecoveryOutcome.pendingEndedLocalSummary
                ? result.session
                : null,
        clearPendingEndedLocalSession:
            result.outcome != PatrolRecoveryOutcome.pendingEndedLocalSummary,
      );
      return result;
    } catch (_) {
      if (!ref.mounted) return const PatrolRecoveryResult.none();
      state = state.copyWith(
        isBusy: false,
        errorMessageVi:
            'Không thể khôi phục phiên tuần tra trước đó. Vui lòng kiểm tra lại.',
      );
      return const PatrolRecoveryResult.none();
    }
  }

  Future<SyncRunSummary?> triggerSyncNow({
    String? patrolId,
    bool ignoreBackoff = true,
  }) async {
    try {
      final SyncRunSummary? summary = await ref
          .read(patrolSyncTriggerServiceProvider)
          .triggerSyncIfOnline(
            patrolId: patrolId,
            ignoreBackoff: ignoreBackoff,
          );
      if (!ref.mounted) return summary;
      if (summary != null) {
        state = state.copyWith(lastSyncSummary: summary);
      }
      return summary;
    } catch (_) {
      return null;
    }
  }

  void clearRecoveryBanner() {
    if (state.recoveryBannerMessageVi != null) {
      state = state.copyWith(clearRecoveryBanner: true);
    }
  }

  void clearPendingEndedLocalSession() {
    if (state.pendingEndedLocalSession != null) {
      state = state.copyWith(clearPendingEndedLocalSession: true);
    }
  }

  void clearError() {
    if (state.errorMessageVi != null) {
      state = state.copyWith(clearError: true);
    }
  }
}

/// Provider điều khiển vòng đời phiên tuần tra (Riverpod 3 manual `NotifierProvider`).
final NotifierProvider<PatrolController, PatrolControllerState>
    patrolControllerProvider =
    NotifierProvider<PatrolController, PatrolControllerState>(
  PatrolController.new,
);
