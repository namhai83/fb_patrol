import 'dart:async';

import 'package:drift/native.dart';
import 'package:fiber_patrol/core/constants/app_strings_vi.dart';
import 'package:fiber_patrol/core/database/app_database.dart';
import 'package:fiber_patrol/features/patrol/data/datasources/patrol_local_datasource.dart';
import 'package:fiber_patrol/features/patrol/data/repositories/patrol_repository_impl.dart';
import 'package:fiber_patrol/features/patrol/data/services/location_gateway.dart';
import 'package:fiber_patrol/features/patrol/data/services/patrol_background_engine.dart';
import 'package:fiber_patrol/features/patrol/data/services/patrol_foreground_task_handler.dart';
import 'package:fiber_patrol/features/patrol/data/services/patrol_recovery_service.dart';
import 'package:fiber_patrol/features/patrol/domain/constants/patrol_strings_vi.dart';
import 'package:fiber_patrol/features/patrol/domain/entities/gps_point_entity.dart';
import 'package:fiber_patrol/features/patrol/domain/entities/patrol_session_entity.dart';
import 'package:fiber_patrol/features/patrol/domain/services/i_patrol_tracking_gateway.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeRecoveryTrackingGateway implements IPatrolTrackingGateway {
  bool serviceRunning = false;
  int startCount = 0;
  int stopCount = 0;
  DateTime? savedAnchor;
  int savedBaseDuration = 0;

  @override
  Future<LocationPermissionState> ensureTrackingPermissions() async =>
      LocationPermissionState.grantedAlways;

  @override
  Future<bool> isServiceRunning() async => serviceRunning;

  @override
  Future<void> startTracking(PatrolSessionEntity session) async {
    startCount++;
    serviceRunning = true;
  }

  @override
  Future<void> pauseTracking(PatrolSessionEntity session) async {}

  @override
  Future<void> resumeTracking(PatrolSessionEntity session) async {
    serviceRunning = true;
  }

  @override
  Future<void> stopTracking() async {
    stopCount++;
    serviceRunning = false;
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
    savedAnchor = runStartedAtUtc.toUtc();
    savedBaseDuration = baseActiveDurationSec;
  }

  @override
  Future<({DateTime? runStartedAtUtc, int baseActiveDurationSec})>
      readTrackingRunAnchor() async {
    return (
      runStartedAtUtc: savedAnchor,
      baseActiveDurationSec: savedBaseDuration,
    );
  }

  @override
  Future<void> clearTrackingRunAnchor() async {
    savedAnchor = null;
    savedBaseDuration = 0;
  }

  @override
  Stream<LivePatrolTelemetry> watchTelemetry() =>
      const Stream<LivePatrolTelemetry>.empty();
}

class _FakeLocationGateway implements ILocationGateway {
  final StreamController<GpsSample> controller =
      StreamController<GpsSample>.broadcast();

  @override
  Future<LocationPermissionState> ensureLocationPermissions() async =>
      LocationPermissionState.grantedAlways;

  @override
  Future<GpsSample?> getLastKnownSample() async => null;

  @override
  Stream<GpsSample> watchPositions() => controller.stream;

  Future<void> dispose() => controller.close();
}

void main() {
  late AppDatabase db;
  late PatrolRepositoryImpl repository;
  late _FakeRecoveryTrackingGateway gateway;
  late DateTime fakeNowUtc;
  late PatrolRecoveryService recoveryService;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    fakeNowUtc = DateTime.utc(2026, 11, 30, 12, 0, 0);
    gateway = _FakeRecoveryTrackingGateway();
    repository = PatrolRepositoryImpl(
      localDatasource: PatrolLocalDatasource(db),
      clock: () => fakeNowUtc,
    );
    recoveryService = PatrolRecoveryService(
      database: db,
      repository: repository,
      trackingGateway: gateway,
      clock: () => fakeNowUtc,
    );

    await db.technicianSessionDao.upsertActiveSession(
      TechnicianSessionsCompanion.insert(
        technicianId: 'tech_rec',
        technicianEmail: 'rec@fiber.vn',
        technicianName: 'KTV Phục hồi',
        lastOnlineAuthAt: fakeNowUtc.toIso8601String(),
        createdAt: fakeNowUtc.toIso8601String(),
        updatedAt: fakeNowUtc.toIso8601String(),
      ),
    );
  });

  tearDown(() async {
    await db.close();
  });

  test('không có phiên đang mở hoặc ended_local -> trả về PatrolRecoveryOutcome.none và giải phóng bản ghi kẹt', () async {
    final PatrolSessionEntity completed = await repository.createAndStartSession(
      StartPatrolInput(routeCode: 'R-DONE', startedAtUtc: fakeNowUtc),
    );
    await db.patrolSessionDao.updateLifecycleStatus(
      id: completed.id,
      status: 'completed',
      syncStatus: 'syncing',
      updatedAt: fakeNowUtc.toIso8601String(),
    );
    await db.syncOutboxDao.claimTask(
      (await db.syncOutboxDao.getTasksForPatrol(completed.id)).first.id,
      updatedAt: fakeNowUtc.toIso8601String(),
    );

    final PatrolRecoveryResult result = await recoveryService.recoverOnStartup();
    expect(result.outcome, PatrolRecoveryOutcome.none);
    expect(result.session, isNull);

    final PatrolSessionRow? resetRow =
        await db.patrolSessionDao.getById(completed.id);
    expect(resetRow?.syncStatus, 'pending');
    final List<SyncOutboxRow> outbox =
        await db.syncOutboxDao.getTasksForPatrol(completed.id);
    expect(outbox.first.status, 'pending');
  });

  test('active + isRunningService == true -> gắn lại UI không tăng segmentIndex và trả thông báo tiếng Việt', () async {
    final PatrolSessionEntity started = await repository.createAndStartSession(
      StartPatrolInput(routeCode: 'R-ATTACH', startedAtUtc: fakeNowUtc),
    );
    await repository.recordGpsPoint(
      patrolId: started.id,
      sample: GpsSample(latitude: 21.0, longitude: 105.8, timestamp: fakeNowUtc),
      sequenceNo: 1,
      segmentIndex: 0,
      deltaDistanceM: 0.0,
      activeDurationSec: 5,
      nowUtc: fakeNowUtc,
    );

    gateway.serviceRunning = true;
    final PatrolRecoveryResult result = await recoveryService.recoverOnStartup();

    expect(result.outcome, PatrolRecoveryOutcome.attachedRunningActive);
    expect(result.session?.currentSegmentIndex, 0);
    expect(result.nextSequenceNo, 2);
    expect(result.bannerMessageVi, PatrolStringsVi.recoveredActivePatrolNotice);
    expect(result.bannerMessageVi, 'Đã khôi phục phiên tuần tra chưa kết thúc');
    expect(gateway.startCount, 0);
    expect(gateway.stopCount, 0);
  });

  test('active + isRunningService == false -> tăng segmentIndex, sequenceNo = MAX+1 (hoặc 1 khi rỗng), loại trừ thời gian chết và khởi động lại dịch vụ', () async {
    final DateTime tStart = fakeNowUtc.subtract(const Duration(minutes: 30));
    final PatrolSessionEntity started = await repository.createAndStartSession(
      StartPatrolInput(routeCode: 'R-DEAD', startedAtUtc: tStart),
    );

    // Đã lưu 3 điểm ở segment 0 với activeDurationSec = 120, rồi OS kill máy suốt 28 phút
    await repository.recordGpsPoint(
      patrolId: started.id,
      sample: GpsSample(latitude: 21.0, longitude: 105.8, timestamp: tStart),
      sequenceNo: 1,
      segmentIndex: 0,
      deltaDistanceM: 0.0,
      activeDurationSec: 0,
      nowUtc: tStart,
    );
    await repository.recordGpsPoint(
      patrolId: started.id,
      sample: GpsSample(
        latitude: 21.001,
        longitude: 105.8,
        timestamp: tStart.add(const Duration(minutes: 2)),
      ),
      sequenceNo: 2,
      segmentIndex: 0,
      deltaDistanceM: 111.0,
      activeDurationSec: 120,
      nowUtc: tStart.add(const Duration(minutes: 2)),
    );

    // Cho outbox cũ thành 'done' để kiểm tra recovery có re-enqueue 'patrol_start'
    final List<SyncOutboxRow> beforeOutbox =
        await db.syncOutboxDao.getTasksForPatrol(started.id);
    for (final SyncOutboxRow row in beforeOutbox) {
      await db.syncOutboxDao.markDone(
        row.id,
        updatedAt: tStart.add(const Duration(minutes: 2)).toIso8601String(),
      );
    }

    gateway.serviceRunning = false;
    final PatrolRecoveryResult result = await recoveryService.recoverOnStartup();

    expect(result.outcome, PatrolRecoveryOutcome.restartedDeadActive);
    expect(result.session?.currentSegmentIndex, 1);
    expect(result.session?.activeDurationSec, 120); // KHÔNG cộng 28 phút máy chết
    expect(result.nextSequenceNo, 3);
    expect(result.bannerMessageVi, 'Đã khôi phục phiên tuần tra chưa kết thúc');
    expect(gateway.startCount, 1);
    expect(gateway.savedBaseDuration, 120);

    final bool hasNewPatrolStart =
        await db.syncOutboxDao.hasOutboxEntityForPatrol(
      patrolId: started.id,
      entityType: 'patrol_start',
    );
    expect(hasNewPatrolStart, isTrue);

    // Kiểm tra nhánh chưa có điểm GPS nào (MAX(sequence_no) = 0 -> nextSequenceNo = 1)
    await db.patrolSessionDao.updateLifecycleStatus(
      id: started.id,
      status: 'completed',
      updatedAt: fakeNowUtc.toIso8601String(),
    );
    final PatrolSessionEntity emptySession =
        await repository.createAndStartSession(
      StartPatrolInput(routeCode: 'R-EMPTY', startedAtUtc: tStart),
    );
    gateway.serviceRunning = false;
    final PatrolRecoveryResult emptyResult =
        await recoveryService.recoverOnStartup();
    expect(emptyResult.outcome, PatrolRecoveryOutcome.restartedDeadActive);
    expect(emptyResult.session?.id, emptySession.id);
    expect(emptyResult.nextSequenceNo, 1);
    expect(emptyResult.session?.activeDurationSec, 0);
  });

  test('paused & ended_local -> khôi phục đúng nhánh, không ghi GPS khi paused và dừng service lạc nếu còn chạy', () async {
    final PatrolSessionEntity started = await repository.createAndStartSession(
      StartPatrolInput(routeCode: 'R-PAUSED', startedAtUtc: fakeNowUtc),
    );
    await repository.pauseSession(
      patrolId: started.id,
      activeDurationSec: 55,
      nowUtc: fakeNowUtc,
    );

    gateway.serviceRunning = true; // giả lập service chưa dừng kịp
    final PatrolRecoveryResult pausedRes =
        await recoveryService.recoverOnStartup();
    expect(pausedRes.outcome, PatrolRecoveryOutcome.restoredPaused);
    expect(pausedRes.session?.status, 'paused');
    expect(pausedRes.bannerMessageVi, 'Đã khôi phục phiên tuần tra chưa kết thúc');
    expect(gateway.stopCount, 1);
    expect(await db.gpsPointDao.countForPatrol(started.id), 0);

    // Chuyển sang ended_local -> gợi ý màn hình Tổng hợp
    await repository.endSession(
      patrolId: started.id,
      activeDurationSec: 55,
      totalDistanceM: 0.0,
      nowUtc: fakeNowUtc.add(const Duration(seconds: 5)),
    );
    final PatrolRecoveryResult endedRes =
        await recoveryService.recoverOnStartup();
    expect(endedRes.outcome, PatrolRecoveryOutcome.pendingEndedLocalSummary);
    expect(endedRes.session?.id, started.id);
    expect(gateway.startCount, 0);
  });

  test('PatrolForegroundTaskHandler & PatrolBackgroundEngine xử lý stream GPS, cập nhật thông báo tiếng Việt và đóng DB trong onDestroy', () async {
    await db.close();
    final AppDatabase bgDb = AppDatabase.forTesting(NativeDatabase.memory());
    final _FakeLocationGateway locationGateway = _FakeLocationGateway();
    addTearDown(locationGateway.dispose);

    final String t0Iso = fakeNowUtc.toIso8601String();
    await bgDb.technicianSessionDao.upsertActiveSession(
      TechnicianSessionsCompanion.insert(
        technicianId: 'tech_bg',
        technicianEmail: 'bg@fiber.vn',
        technicianName: 'KTV Background',
        lastOnlineAuthAt: t0Iso,
        createdAt: t0Iso,
        updatedAt: t0Iso,
      ),
    );
    final PatrolRepositoryImpl bgRepo = PatrolRepositoryImpl(
      localDatasource: PatrolLocalDatasource(bgDb),
      clock: () => fakeNowUtc,
    );
    final PatrolSessionEntity session = await bgRepo.createAndStartSession(
      StartPatrolInput(routeCode: 'TUYEN-BG-01', startedAtUtc: fakeNowUtc),
    );

    final List<({String title, String text})> notifications =
        <({String title, String text})>[];
    final List<Object> telemetryEvents = <Object>[];

    final PatrolForegroundTaskHandler handler = PatrolForegroundTaskHandler(
      openDatabase: () async => bgDb,
      locationGateway: locationGateway,
      readSharedString: (String key) async {
        if (key == PatrolForegroundStorageKeys.activePatrolId) {
          return session.id;
        }
        if (key == PatrolForegroundStorageKeys.runStartedAtUtc) {
          return t0Iso;
        }
        return null;
      },
      readSharedInt: (String key) async => 0,
      updateNotification: (String title, String text) async {
        notifications.add((title: title, text: text));
      },
      sendToMain: telemetryEvents.add,
      clock: () => fakeNowUtc,
    );

    await handler.onStart(fakeNowUtc, TaskStarter.developer);
    expect(handler.engine.isListeningLocation, isTrue);
    expect(notifications.last.title, AppStringsVi.fgTitleActive('TUYEN-BG-01'));

    // Điểm 1 (neo segment 0) với speed = -1.0 và altitude = NaN -> vẫn lưu sạch
    locationGateway.controller.add(
      GpsSample(
        latitude: 21.0285,
        longitude: 105.8542,
        altitude: double.nan,
        accuracy: 4.0,
        speed: -1.0,
        timestamp: fakeNowUtc,
      ),
    );
    // Điểm 2 sau 4 giây, nhảy 2 mét (<10s && <15m) -> bị lọc bỏ
    locationGateway.controller.add(
      GpsSample(
        latitude: 21.02851,
        longitude: 105.8542,
        accuracy: 4.0,
        timestamp: fakeNowUtc.add(const Duration(seconds: 4)),
      ),
    );
    // Điểm 3 sau 12 giây, nhảy ~111m -> được lưu với sequenceNo = 2
    fakeNowUtc = fakeNowUtc.add(const Duration(seconds: 12));
    locationGateway.controller.add(
      GpsSample(
        latitude: 21.0295,
        longitude: 105.8542,
        altitude: 12.5,
        accuracy: 3.5,
        speed: 5.2,
        timestamp: fakeNowUtc,
      ),
    );

    await Future<void>.delayed(const Duration(milliseconds: 50));
    await handler.engine.flushPendingProcessing();

    final List<GpsPointRow> savedPoints =
        await bgDb.gpsPointDao.getPointsForPatrol(session.id);
    expect(savedPoints.length, 2);
    expect(savedPoints[0].sequenceNo, 1);
    expect(savedPoints[0].speed, 0.0);
    expect(savedPoints[0].altitude, 0.0);
    expect(savedPoints[1].sequenceNo, 2);
    expect(savedPoints[1].syncStatus, 'pending');

    final PatrolSessionRow? updatedSession =
        await bgDb.patrolSessionDao.getById(session.id);
    expect(updatedSession?.totalDistanceM, greaterThan(100.0));
    expect(updatedSession?.activeDurationSec, 12);

    final bool hasGpsOutbox =
        await bgDb.syncOutboxDao.hasOutboxEntityForPatrol(
      patrolId: session.id,
      entityType: 'gps_batch',
    );
    expect(hasGpsOutbox, isTrue);
    expect(telemetryEvents.length, 2);
    expect(
      notifications.last.text,
      AppStringsVi.fgBodyActive(
        PatrolStringsVi.formatKmVi(updatedSession!.totalDistanceM),
      ),
    );

    // Lệnh pause dừng lắng nghe GPS và cập nhật thông báo tạm dừng
    handler.onReceiveData(<String, Object?>{
      'cmd': PatrolTaskCommands.pause,
      'baseActiveDurationSec': 12,
    });
    await handler.engine.flushPendingProcessing();
    expect(handler.engine.isListeningLocation, isFalse);
    expect(notifications.last.title, AppStringsVi.fgTitlePaused('TUYEN-BG-01'));

    // onDestroy đóng DB sạch sẽ
    await handler.onDestroy(fakeNowUtc, false);
    expect(
      () => bgDb.patrolSessionDao.getById(session.id),
      throwsA(anything),
    );
  });

  test('OS auto-restart (TaskStarter.system) trước PatrolRecoveryService loại trừ 1 giờ downtime, tăng segmentIndex và neo deltaDistanceM = 0.0', () async {
    await db.close();
    final AppDatabase bgDb = AppDatabase.forTesting(NativeDatabase.memory());
    final _FakeLocationGateway locationGateway = _FakeLocationGateway();
    addTearDown(locationGateway.dispose);

    final DateTime t0 = DateTime.utc(2026, 11, 30, 8, 0, 0);
    DateTime currentNow = t0;
    final Map<String, String> sharedStrings = <String, String>{};
    final Map<String, int> sharedInts = <String, int>{};

    await bgDb.technicianSessionDao.upsertActiveSession(
      TechnicianSessionsCompanion.insert(
        technicianId: 'tech_os_restart',
        technicianEmail: 'os@fiber.vn',
        technicianName: 'KTV OS Restart',
        lastOnlineAuthAt: t0.toIso8601String(),
        createdAt: t0.toIso8601String(),
        updatedAt: t0.toIso8601String(),
      ),
    );
    final PatrolRepositoryImpl bgRepo = PatrolRepositoryImpl(
      localDatasource: PatrolLocalDatasource(bgDb),
      clock: () => currentNow,
    );

    // Tạo một phiên đã completed trước đó để test stale activePatrolId fallback (Minor Finding 3)
    final PatrolSessionEntity oldCompleted = await bgRepo.createAndStartSession(
      StartPatrolInput(routeCode: 'R-OLD-DONE', startedAtUtc: t0),
    );
    await bgDb.patrolSessionDao.updateLifecycleStatus(
      id: oldCompleted.id,
      status: 'completed',
      updatedAt: t0.toIso8601String(),
    );

    // Phiên đang chạy thực tế: bắt đầu lúc T0, ghi 2 điểm trong 10 giây đầu (cách ~111m)
    final PatrolSessionEntity activeSession = await bgRepo.createAndStartSession(
      StartPatrolInput(routeCode: 'R-SYS-RESTART', startedAtUtc: t0),
    );
    await bgRepo.recordGpsPoint(
      patrolId: activeSession.id,
      sample: GpsSample(latitude: 21.0000, longitude: 105.8000, timestamp: t0),
      sequenceNo: 1,
      segmentIndex: 0,
      deltaDistanceM: 0.0,
      activeDurationSec: 0,
      nowUtc: t0,
    );
    await bgRepo.recordGpsPoint(
      patrolId: activeSession.id,
      sample: GpsSample(
        latitude: 21.0010,
        longitude: 105.8000,
        timestamp: t0.add(const Duration(seconds: 10)),
      ),
      sequenceNo: 2,
      segmentIndex: 0,
      deltaDistanceM: 111.19,
      activeDurationSec: 10,
      nowUtc: t0.add(const Duration(seconds: 10)),
    );

    // Cố tình đặt activePatrolId trỏ nhầm vào phiên completed cũ + anchor pre-crash T0
    sharedStrings[PatrolForegroundStorageKeys.activePatrolId] = oldCompleted.id;
    sharedStrings[PatrolForegroundStorageKeys.runStartedAtUtc] =
        t0.toIso8601String();
    sharedInts[PatrolForegroundStorageKeys.baseActiveDurationSec] = 0;

    // 1 giờ (3600s) sau khi bị OS kill: T0 + 3610s -> Android tự khởi động lại handler với TaskStarter.system
    currentNow = t0.add(const Duration(seconds: 3610));
    final PatrolForegroundTaskHandler handler = PatrolForegroundTaskHandler(
      openDatabase: () async => bgDb,
      locationGateway: locationGateway,
      readSharedString: (String key) async => sharedStrings[key],
      readSharedInt: (String key) async => sharedInts[key],
      writeSharedString: (String key, String value) async {
        sharedStrings[key] = value;
      },
      writeSharedInt: (String key, int value) async {
        sharedInts[key] = value;
      },
      updateNotification: (String _, String _) async {},
      sendToMain: (Object _) {},
      clock: () => currentNow,
    );

    await handler.onStart(currentNow, TaskStarter.system);
    expect(handler.engine.currentSegmentIndex, 1);
    expect(sharedStrings[PatrolForegroundStorageKeys.activePatrolId], activeSession.id);
    expect(sharedInts[PatrolForegroundStorageKeys.baseActiveDurationSec], 10);
    expect(
      sharedStrings[PatrolForegroundStorageKeys.runStartedAtUtc],
      currentNow.toIso8601String(),
    );

    // Điểm GPS đầu tiên sau phục hồi nhảy ~2km sau 5s kể từ khi restart (T0 + 3615s)
    currentNow = currentNow.add(const Duration(seconds: 5));
    locationGateway.controller.add(
      GpsSample(
        latitude: 21.0200,
        longitude: 105.8000,
        accuracy: 4.0,
        timestamp: currentNow,
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 30));
    await handler.engine.flushPendingProcessing();

    final PatrolSessionRow? afterRestartRow =
        await bgDb.patrolSessionDao.getById(activeSession.id);
    expect(afterRestartRow?.currentSegmentIndex, 1);
    expect(afterRestartRow?.activeDurationSec, 15); // 10s trước crash + 5s sau restart, KHÔNG cộng 3600s
    // Tổng quãng đường không được cộng 2km bước nhảy qua đoạn crash
    expect(afterRestartRow?.totalDistanceM, closeTo(111.19, 0.01));

    final List<GpsPointRow> points =
        await bgDb.gpsPointDao.getPointsForPatrol(activeSession.id);
    expect(points.length, 3);
    expect(points.last.segmentIndex, 1);
    expect(points.last.sequenceNo, 3);

    // Khi UI mở lại sau đó và chạy PatrolRecoveryService -> attachedRunningActive giữ nguyên segment=1 & 15s
    final _FakeRecoveryTrackingGateway postRestartGateway =
        _FakeRecoveryTrackingGateway()..serviceRunning = true;
    final PatrolRecoveryService postRestartRecovery = PatrolRecoveryService(
      database: bgDb,
      repository: bgRepo,
      trackingGateway: postRestartGateway,
      clock: () => currentNow,
    );
    final PatrolRecoveryResult rec =
        await postRestartRecovery.recoverOnStartup();
    expect(rec.outcome, PatrolRecoveryOutcome.attachedRunningActive);
    expect(rec.session?.currentSegmentIndex, 1);
    expect(rec.session?.activeDurationSec, 15);

    // Kiểm tra thêm trường hợp PatrolBackgroundEngine.onStart() được gọi trực tiếp sau 1 giờ gap (kể cả isSystemRestart == false)
    currentNow = currentNow.add(const Duration(seconds: 3600));
    final PatrolBackgroundEngine directEngine = PatrolBackgroundEngine(
      openDatabase: () async => bgDb,
      locationGateway: locationGateway,
      readSharedString: (String key) async => sharedStrings[key],
      readSharedInt: (String key) async => sharedInts[key],
      writeSharedString: (String key, String value) async {
        sharedStrings[key] = value;
      },
      writeSharedInt: (String key, int value) async {
        sharedInts[key] = value;
      },
      updateNotification: (String _, String _) async {},
      sendToMain: (Object _) {},
      clock: () => currentNow,
    );
    await directEngine.onStart();
    expect(directEngine.currentSegmentIndex, 2);
    final PatrolSessionRow? afterDirectGap =
        await bgDb.patrolSessionDao.getById(activeSession.id);
    expect(afterDirectGap?.activeDurationSec, 15);

    await handler.onDestroy(currentNow, false);
  });
}
