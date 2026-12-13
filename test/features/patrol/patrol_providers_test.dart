import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:fiber_patrol/core/database/app_database.dart';
import 'package:fiber_patrol/core/database/connection/database_connection.dart';
import 'package:fiber_patrol/core/network/connectivity_monitor.dart';
import 'package:fiber_patrol/core/sync/domain/entities/sync_models.dart';
import 'package:fiber_patrol/core/sync/domain/repositories/i_sync_repository.dart';
import 'package:fiber_patrol/core/sync/presentation/providers/sync_providers.dart';
import 'package:fiber_patrol/features/auth/domain/entities/technician_entity.dart';
import 'package:fiber_patrol/features/auth/presentation/providers/auth_provider.dart';
import 'package:fiber_patrol/features/patrol/domain/constants/patrol_strings_vi.dart';
import 'package:fiber_patrol/features/patrol/domain/entities/gps_point_entity.dart';
import 'package:fiber_patrol/features/patrol/domain/entities/patrol_session_entity.dart';
import 'package:fiber_patrol/features/patrol/domain/services/i_patrol_tracking_gateway.dart';
import 'package:fiber_patrol/features/patrol/presentation/providers/active_patrol_telemetry_provider.dart';
import 'package:fiber_patrol/features/patrol/presentation/providers/patrol_session_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAuthController extends AuthController {
  _FakeAuthController(this._initial);
  final AuthViewState _initial;

  @override
  AuthViewState build() => _initial;
}

class _FakeConnectivity extends ConnectivityMonitor {
  final StreamController<bool> _ctrl = StreamController<bool>.broadcast();

  @override
  Stream<bool> watchHasNetworkTransport() => _ctrl.stream;

  @override
  Future<bool> hasNetworkTransportNow() async => false;

  @override
  bool hasNetworkFromResults(List<ConnectivityResult> results) => false;

  Future<void> dispose() => _ctrl.close();
}

class _FakeSyncRepo implements ISyncRepository {
  @override
  Future<bool> pingServer() async => false;

  @override
  Future<void> upsertPatrolSession(PatrolSessionEntity session) async {}

  @override
  Future<SyncBatchResult> pushGpsPointsBatch({
    required String patrolId,
    required List<GpsPointEntity> points,
  }) async =>
      SyncBatchResult(
        patrolId: patrolId,
        acceptedIds: const <String>[],
        duplicateIds: const <String>[],
      );

  @override
  Future<String> uploadPhoto({
    required PatrolPhotoEntity photo,
    void Function(int sentBytes, int totalBytes)? onProgress,
  }) async =>
      '';

  @override
  Future<ReportSubmitResult> submitCompletedReport({
    required PatrolReportPayload payload,
  }) async =>
      throw UnimplementedError();
}

class _FakeProviderTrackingGateway implements IPatrolTrackingGateway {
  bool running = false;
  DateTime? anchor;
  int baseDuration = 0;
  final StreamController<LivePatrolTelemetry> telemetryController =
      StreamController<LivePatrolTelemetry>.broadcast();

  @override
  Future<LocationPermissionState> ensureTrackingPermissions() async =>
      LocationPermissionState.grantedAlways;

  @override
  Future<bool> isServiceRunning() async => running;

  @override
  Future<void> startTracking(PatrolSessionEntity session) async {
    running = true;
  }

  @override
  Future<void> pauseTracking(PatrolSessionEntity session) async {}

  @override
  Future<void> resumeTracking(PatrolSessionEntity session) async {
    running = true;
  }

  @override
  Future<void> stopTracking() async {
    running = false;
  }

  @override
  Future<void> updateThresholds({
    required int gpsIntervalSec,
    required double gpsDistanceFilterM,
  }) async {}

  @override
  Future<void> saveTrackingRunAnchor({
    required DateTime runStartedAtUtc,
    required int baseActiveDurationSec,
  }) async {
    anchor = runStartedAtUtc.toUtc();
    baseDuration = baseActiveDurationSec;
  }

  @override
  Future<({DateTime? runStartedAtUtc, int baseActiveDurationSec})>
      readTrackingRunAnchor() async {
    return (runStartedAtUtc: anchor, baseActiveDurationSec: baseDuration);
  }

  @override
  Future<void> clearTrackingRunAnchor() async {
    anchor = null;
    baseDuration = 0;
  }

  @override
  Stream<LivePatrolTelemetry> watchTelemetry() => telemetryController.stream;

  Future<void> dispose() => telemetryController.close();
}

void main() {
  late AppDatabase db;
  late _FakeConnectivity connectivity;
  late _FakeProviderTrackingGateway gateway;
  late ProviderContainer container;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    connectivity = _FakeConnectivity();
    gateway = _FakeProviderTrackingGateway();

    final DateTime nowUtc = DateTime.utc(2026, 11, 30, 15, 0, 0);
    await db.technicianSessionDao.upsertActiveSession(
      TechnicianSessionsCompanion.insert(
        technicianId: 'tech_prov',
        technicianEmail: 'prov@fiber.vn',
        technicianName: 'KTV Provider',
        lastOnlineAuthAt: nowUtc.toIso8601String(),
        createdAt: nowUtc.toIso8601String(),
        updatedAt: nowUtc.toIso8601String(),
      ),
    );

    final TechnicianEntity tech = TechnicianEntity(
      technicianId: 'tech_prov',
      technicianEmail: 'prov@fiber.vn',
      technicianName: 'KTV Provider',
      authProvider: 'supabase',
      lastOnlineAuthAt: nowUtc,
      isActive: true,
      createdAt: nowUtc,
      updatedAt: nowUtc,
    );

    container = ProviderContainer(
      retry: (int _, Object _) => null,
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        connectivityMonitorProvider.overrideWithValue(connectivity),
        syncRepositoryProvider.overrideWithValue(_FakeSyncRepo()),
        patrolTrackingGatewayProvider.overrideWithValue(gateway),
        authControllerProvider.overrideWith(
          () => _FakeAuthController(
            AuthViewState(
              status: AuthStatus.authenticated,
              technician: tech,
              cachedOfflineTechnician: tech,
            ),
          ),
        ),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await gateway.dispose();
    await connectivity.dispose();
    await db.close();
  });

  test('PatrolController + SSOT streams + activePatrolTelemetryProvider phản ứng chính xác qua vòng đời Start/Pause/Resume/End và Recovery', () async {
    final ProviderSubscription<AsyncValue<PatrolSessionEntity?>> ongoingSub =
        container.listen(ongoingPatrolStreamProvider, (_, _) {});
    final ProviderSubscription<ActivePatrolTelemetryState?> telemetrySub =
        container.listen(activePatrolTelemetryProvider, (_, _) {});
    final ProviderSubscription<AsyncValue<List<PatrolSessionEntity>>> histSub =
        container.listen(patrolHistoryStreamProvider, (_, _) {});
    addTearDown(ongoingSub.close);
    addTearDown(telemetrySub.close);
    addTearDown(histSub.close);

    final PatrolController controller =
        container.read(patrolControllerProvider.notifier);

    // Lỗi validation khi routeCode rỗng
    final PatrolSessionEntity? invalid =
        await controller.startPatrol(routeCode: '');
    expect(invalid, isNull);
    expect(
      container.read(patrolControllerProvider).errorMessageVi,
      PatrolStringsVi.routeCodeRequiredError,
    );
    controller.clearError();
    expect(container.read(patrolControllerProvider).errorMessageVi, isNull);

    // Bắt đầu tuần tra hợp lệ
    final PatrolSessionEntity? started = await controller.startPatrol(
      routeCode: 'TUYEN-PROV-01',
      initialNote: 'Khởi hành',
    );
    expect(started, isNotNull);
    await Future<void>.delayed(const Duration(milliseconds: 30));

    expect(ongoingSub.read().value?.id, started!.id);
    expect(telemetrySub.read()?.routeCode, 'TUYEN-PROV-01');
    expect(telemetrySub.read()?.isActive, isTrue);

    // Phát live telemetry từ background isolate
    gateway.telemetryController.add(
      LivePatrolTelemetry(
        patrolId: started.id,
        status: 'active',
        segmentIndex: 0,
        sequenceNo: 1,
        totalDistanceM: 42.5,
        activeDurationSec: 12,
        latitude: 21.02,
        longitude: 105.85,
        accuracy: 3.8,
        speed: 4.1,
        timestamp: DateTime.now().toUtc(),
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(telemetrySub.read()?.totalDistanceM, 42.5);
    expect(telemetrySub.read()?.currentAccuracyM, 3.8);

    // Tạm dừng -> Tiếp tục -> Khôi phục banner
    await controller.pausePatrol(started.id);
    await Future<void>.delayed(const Duration(milliseconds: 30));
    expect(ongoingSub.read().value?.isPaused, isTrue);
    expect(telemetrySub.read()?.isPaused, isTrue);

    await controller.resumePatrol(started.id);
    await Future<void>.delayed(const Duration(milliseconds: 30));
    expect(ongoingSub.read().value?.currentSegmentIndex, 1);

    final PatrolRecoveryResult rec = await controller.recoverOngoingPatrol();
    expect(rec.outcome, PatrolRecoveryOutcome.attachedRunningActive);
    expect(
      container.read(patrolControllerProvider).recoveryBannerMessageVi,
      'Đã khôi phục phiên tuần tra chưa kết thúc',
    );
    expect(
      telemetrySub.read()?.recoveryBannerMessageVi,
      'Đã khôi phục phiên tuần tra chưa kết thúc',
    );

    // Kết thúc phiên
    final PatrolSessionEntity? ended = await controller.endPatrol(started.id);
    expect(ended?.status, 'ended_local');
    await Future<void>.delayed(const Duration(milliseconds: 30));

    expect(ongoingSub.read().value, isNull);
    expect(telemetrySub.read(), isNull);
    expect(
      container.read(patrolControllerProvider).pendingEndedLocalSession?.id,
      started.id,
    );

    final ProviderSubscription<AsyncValue<PatrolSessionEntity?>> byIdSub =
        container.listen(patrolSessionByIdProvider(started.id), (_, _) {});
    addTearDown(byIdSub.close);
    final PatrolSessionEntity? byId =
        await container.read(patrolSessionByIdProvider(started.id).future);
    expect(byId?.status, 'ended_local');

    final ProviderSubscription<AsyncValue<List<PatrolSessionEntity>>> endedSub =
        container.listen(endedLocalPatrolsProvider, (_, _) {});
    addTearDown(endedSub.close);
    final List<PatrolSessionEntity> endedList =
        await container.read(endedLocalPatrolsProvider.future);
    expect(endedList.map((PatrolSessionEntity e) => e.id), contains(started.id));
    expect(histSub.read().value?.length, 1);
  });

  test('ActivePatrolTelemetryNotifier tiếp tục đếm giây 1s sau khi patrolGpsPointsStreamProvider và pendingGpsCountStreamProvider rebuild', () async {
    final ProviderSubscription<AsyncValue<PatrolSessionEntity?>> ongoingSub =
        container.listen(ongoingPatrolStreamProvider, (_, _) {});
    final ProviderSubscription<ActivePatrolTelemetryState?> telemetrySub =
        container.listen(activePatrolTelemetryProvider, (_, _) {});
    addTearDown(ongoingSub.close);
    addTearDown(telemetrySub.close);

    final PatrolController controller =
        container.read(patrolControllerProvider.notifier);
    final PatrolSessionEntity? started = await controller.startPatrol(
      routeCode: 'TUYEN-TIMER-01',
    );
    expect(started, isNotNull);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(telemetrySub.read()?.isActive, isTrue);

    // Chèn điểm GPS mới vào DB -> kích hoạt cả patrolGpsPointsStreamProvider & pendingGpsCountStreamProvider rebuild
    final String tsIso = DateTime.now().toUtc().toIso8601String();
    await db.gpsPointDao.insertPointAndUpdatePatrol(
      point: GpsPointsCompanion.insert(
        id: 'pt_timer_1',
        patrolId: started!.id,
        sequenceNo: 1,
        segmentIndex: const Value<int>(0),
        latitude: 21.0285,
        longitude: 105.8542,
        timestamp: tsIso,
        syncStatus: const Value<String>('pending'),
        createdAt: tsIso,
      ),
      deltaDistanceM: 0.0,
      activeDurationSec: 0,
      updatedAt: tsIso,
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(telemetrySub.read()?.pointCount, 1);
    expect(telemetrySub.read()?.pendingGpsCount, 1);

    // Đợi ~2.3 giây và xác nhận timer vẫn tiếp tục tăng activeDurationSec >= 2
    await Future<void>.delayed(const Duration(milliseconds: 2300));
    final ActivePatrolTelemetryState? afterWait = telemetrySub.read();
    expect(afterWait, isNotNull);
    expect(afterWait!.activeDurationSec, greaterThanOrEqualTo(2));
  });
}
