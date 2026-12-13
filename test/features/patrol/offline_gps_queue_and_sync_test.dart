import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:drift/native.dart';
import 'package:fiber_patrol/core/database/app_database.dart';
import 'package:fiber_patrol/core/network/connectivity_monitor.dart';
import 'package:fiber_patrol/core/sync/application/sync_coordinator.dart';
import 'package:fiber_patrol/core/sync/domain/entities/sync_models.dart';
import 'package:fiber_patrol/core/sync/domain/repositories/i_sync_repository.dart';
import 'package:fiber_patrol/features/patrol/data/datasources/patrol_local_datasource.dart';
import 'package:fiber_patrol/features/patrol/data/repositories/patrol_repository_impl.dart';
import 'package:fiber_patrol/features/patrol/data/services/patrol_sync_trigger_service.dart';
import 'package:fiber_patrol/features/patrol/domain/entities/gps_point_entity.dart';
import 'package:fiber_patrol/features/patrol/domain/entities/patrol_session_entity.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeConnectivityMonitor extends ConnectivityMonitor {
  _FakeConnectivityMonitor({bool initialOnline = false})
      : _online = initialOnline;

  final StreamController<bool> _controller = StreamController<bool>.broadcast();
  bool _online;

  void emitOnline(bool online) {
    _online = online;
    if (!_controller.isClosed) {
      _controller.add(online);
    }
  }

  @override
  Stream<bool> watchHasNetworkTransport() => _controller.stream;

  @override
  Future<bool> hasNetworkTransportNow() async => _online;

  @override
  bool hasNetworkFromResults(List<ConnectivityResult> results) => _online;

  Future<void> dispose() => _controller.close();
}

class _FakeSyncRepository implements ISyncRepository {
  final List<String> callOrder = <String>[];
  final List<int> batchSizes = <int>[];
  final List<int> pushedSequences = <int>[];
  final List<String> step1Statuses = <String>[];

  @override
  Future<bool> pingServer() async => true;

  @override
  Future<void> upsertPatrolSession(PatrolSessionEntity session) async {
    callOrder.add('patrol_start:${session.id}');
    step1Statuses.add(session.status);
  }

  @override
  Future<SyncBatchResult> pushGpsPointsBatch({
    required String patrolId,
    required List<GpsPointEntity> points,
  }) async {
    callOrder.add('gps_batch:${points.length}');
    batchSizes.add(points.length);
    for (final GpsPointEntity p in points) {
      pushedSequences.add(p.sequenceNo);
    }
    return SyncBatchResult(
      patrolId: patrolId,
      acceptedIds: points.map((GpsPointEntity p) => p.id).toList(),
      duplicateIds: const <String>[],
      serverReceivedAt: DateTime.now().toUtc(),
    );
  }

  @override
  Future<String> uploadPhoto({
    required PatrolPhotoEntity photo,
    void Function(int sentBytes, int totalBytes)? onProgress,
  }) async =>
      'unused';

  @override
  Future<ReportSubmitResult> submitCompletedReport({
    required PatrolReportPayload payload,
  }) async =>
      throw UnimplementedError();
}

void main() {
  late AppDatabase db;
  late _FakeConnectivityMonitor connectivity;
  late _FakeSyncRepository syncRepo;
  late SyncCoordinator syncCoordinator;
  late PatrolRepositoryImpl patrolRepo;
  late PatrolSyncTriggerService syncTrigger;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    connectivity = _FakeConnectivityMonitor(initialOnline: false);
    syncRepo = _FakeSyncRepository();
    syncCoordinator = SyncCoordinator(
      database: db,
      syncRepositoryProvider: () => syncRepo,
      onRefreshSession: () async => true,
      connectivityMonitor: connectivity,
    );
    patrolRepo = PatrolRepositoryImpl(localDatasource: PatrolLocalDatasource(db));
    syncTrigger = PatrolSyncTriggerService(
      database: db,
      connectivityMonitor: connectivity,
      syncCoordinator: syncCoordinator,
    );

    final String nowIso = DateTime.utc(2026, 11, 30, 10, 0, 0).toIso8601String();
    await db.technicianSessionDao.upsertActiveSession(
      TechnicianSessionsCompanion.insert(
        technicianId: 'tech_offline',
        technicianEmail: 'offline@fiber.vn',
        technicianName: 'KTV Offline',
        lastOnlineAuthAt: nowIso,
        createdAt: nowIso,
        updatedAt: nowIso,
      ),
    );
  });

  tearDown(() async {
    await syncTrigger.dispose();
    await connectivity.dispose();
    await db.close();
  });

  test('500 điểm GPS offline -> đồng bộ theo lô 100 điểm qua SyncCoordinator khi có mạng trở lại', () async {
    final DateTime t0 = DateTime.utc(2026, 11, 30, 10, 0, 0);
    final PatrolSessionEntity session = await patrolRepo.createAndStartSession(
      StartPatrolInput(routeCode: 'OFFLINE-500', startedAtUtc: t0),
    );

    // Chèn 500 điểm GPS ở trạng thái pending khi mất mạng
    for (int seq = 1; seq <= 500; seq++) {
      final DateTime ts = t0.add(Duration(seconds: seq * 10));
      await patrolRepo.recordGpsPoint(
        patrolId: session.id,
        sample: GpsSample(
          latitude: 21.0 + (seq * 0.0001),
          longitude: 105.8,
          accuracy: 5.0,
          speed: 2.5,
          timestamp: ts,
        ),
        sequenceNo: seq,
        segmentIndex: 0,
        deltaDistanceM: seq == 1 ? 0.0 : 11.1,
        activeDurationSec: seq * 10,
        nowUtc: ts,
      );
    }

    expect(
      await patrolRepo.watchPendingGpsCount(session.id).first,
      500,
    );

    // Khởi chạy listener khi offline -> chưa đẩy lô nào
    syncTrigger.start(checkImmediately: true);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(syncRepo.callOrder, isEmpty);

    // Phát sự kiện có mạng trở lại (false -> true) + lặp true
    connectivity.emitOnline(true);
    connectivity.emitOnline(true);
    await Future<void>.delayed(const Duration(milliseconds: 250));

    // Bước 1 patrol_start chạy trước 5 lô gps_batch (100 điểm/lô)
    expect(syncRepo.callOrder.first, 'patrol_start:${session.id}');
    expect(syncRepo.step1Statuses, <String>['in_progress']);
    expect(syncRepo.batchSizes, <int>[100, 100, 100, 100, 100]);
    expect(syncRepo.pushedSequences, List<int>.generate(500, (int i) => i + 1));
    expect(await patrolRepo.watchPendingGpsCount(session.id).first, 0);

    final List<SyncOutboxRow> outboxAfter500 =
        await db.syncOutboxDao.getTasksForPatrol(session.id);
    expect(
      outboxAfter500.every((SyncOutboxRow r) => r.status == 'done'),
      isTrue,
    );

    // Khi có thêm 10 điểm mới (501..510) sau khi outbox trước đã 'done', phải tự xếp hàng mới
    for (int seq = 501; seq <= 510; seq++) {
      final DateTime ts = t0.add(Duration(seconds: seq * 10));
      await patrolRepo.recordGpsPoint(
        patrolId: session.id,
        sample: GpsSample(
          latitude: 21.0 + (seq * 0.0001),
          longitude: 105.8,
          accuracy: 5.0,
          timestamp: ts,
        ),
        sequenceNo: seq,
        segmentIndex: 0,
        deltaDistanceM: 11.1,
        activeDurationSec: seq * 10,
        nowUtc: ts,
      );
    }
    expect(await patrolRepo.watchPendingGpsCount(session.id).first, 10);

    final SyncRunSummary? summary2 = await syncTrigger.triggerSyncIfOnline();
    expect(summary2, isNotNull);
    expect(summary2!.syncedGpsPoints, 10);
    expect(syncRepo.batchSizes, <int>[100, 100, 100, 100, 100, 10]);
    expect(await patrolRepo.watchPendingGpsCount(session.id).first, 0);
  });
}
