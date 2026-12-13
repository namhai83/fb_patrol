import 'dart:async';

import 'package:drift/native.dart';
import 'package:fiber_patrol/core/database/app_database.dart';
import 'package:fiber_patrol/core/utils/geo_math.dart';
import 'package:fiber_patrol/features/patrol/data/datasources/patrol_local_datasource.dart';
import 'package:fiber_patrol/features/patrol/data/repositories/patrol_repository_impl.dart';
import 'package:fiber_patrol/features/patrol/domain/entities/gps_point_entity.dart';
import 'package:fiber_patrol/features/patrol/domain/entities/patrol_session_entity.dart';
import 'package:fiber_patrol/features/patrol/domain/services/i_patrol_tracking_gateway.dart';
import 'package:fiber_patrol/features/patrol/domain/usecases/end_patrol_usecase.dart';
import 'package:fiber_patrol/features/patrol/domain/usecases/pause_patrol_usecase.dart';
import 'package:fiber_patrol/features/patrol/domain/usecases/resume_patrol_usecase.dart';
import 'package:fiber_patrol/features/patrol/domain/usecases/start_patrol_usecase.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeTrackingGateway implements IPatrolTrackingGateway {
  LocationPermissionState permissionState = LocationPermissionState.grantedAlways;
  bool running = false;
  bool throwOnStart = false;
  bool asyncThrowOnStart = false;
  bool throwOnPause = false;
  bool throwOnResume = false;
  final List<String> calls = <String>[];
  DateTime? _runAnchor;
  int _baseDurationSec = 0;

  @override
  Future<LocationPermissionState> ensureTrackingPermissions() async =>
      permissionState;

  @override
  Future<bool> isServiceRunning() async => running;

  @override
  Future<void> startTracking(PatrolSessionEntity session) async {
    calls.add('start:${session.id}');
    if (asyncThrowOnStart) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
      throw StateError('Simulated async foreground start failure');
    }
    if (throwOnStart) {
      throw StateError('Simulated foreground start failure');
    }
    running = true;
  }

  @override
  Future<void> pauseTracking(PatrolSessionEntity session) async {
    calls.add('pause:${session.id}');
    if (throwOnPause) {
      throw StateError('Simulated pause tracking failure');
    }
  }

  @override
  Future<void> resumeTracking(PatrolSessionEntity session) async {
    calls.add('resume:${session.id}:seg=${session.currentSegmentIndex}');
    if (throwOnResume) {
      throw StateError('Simulated resume tracking failure');
    }
    running = true;
  }

  @override
  Future<void> stopTracking() async {
    calls.add('stop');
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
    _runAnchor = runStartedAtUtc.toUtc();
    _baseDurationSec = baseActiveDurationSec;
  }

  @override
  Future<({DateTime? runStartedAtUtc, int baseActiveDurationSec})>
      readTrackingRunAnchor() async {
    return (
      runStartedAtUtc: _runAnchor,
      baseActiveDurationSec: _baseDurationSec,
    );
  }

  @override
  Future<void> clearTrackingRunAnchor() async {
    _runAnchor = null;
    _baseDurationSec = 0;
  }

  @override
  Stream<LivePatrolTelemetry> watchTelemetry() =>
      const Stream<LivePatrolTelemetry>.empty();
}

void main() {
  late AppDatabase db;
  late _FakeTrackingGateway gateway;
  late DateTime fakeNowUtc;
  late int syncTriggerCount;
  late PatrolRepositoryImpl repository;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    gateway = _FakeTrackingGateway();
    fakeNowUtc = DateTime.utc(2026, 11, 30, 9, 0, 0);
    syncTriggerCount = 0;

    await db.technicianSessionDao.upsertActiveSession(
      TechnicianSessionsCompanion.insert(
        technicianId: 'tech_01',
        technicianEmail: 'ktv01@fiber.vn',
        technicianName: 'Nguyễn Văn A',
        lastOnlineAuthAt: fakeNowUtc.toIso8601String(),
        createdAt: fakeNowUtc.toIso8601String(),
        updatedAt: fakeNowUtc.toIso8601String(),
      ),
    );
    await db.appSettingsDao.updateSettings(
      gpsIntervalSec: 12,
      gpsDistanceFilterM: 25.0,
      updatedAt: fakeNowUtc.toIso8601String(),
    );

    repository = PatrolRepositoryImpl(
      localDatasource: PatrolLocalDatasource(db),
      clock: () => fakeNowUtc,
      onTriggerSync: () {
        syncTriggerCount++;
      },
    );
  });

  tearDown(() async {
    await db.close();
  });

  test('StartPatrolUseCase kiểm tra mã tuyến, quyền vị trí, rollback khi lỗi và snapshot technician/settings', () async {
    final StartPatrolUseCase startUseCase = StartPatrolUseCase(
      repository: repository,
      trackingGateway: gateway,
    );

    // Mã tuyến trống -> ném lỗi tiếng Việt
    await expectLater(
      () => startUseCase(const StartPatrolInput(routeCode: '   ')),
      throwsA(
        isA<PatrolDomainException>().having(
          (PatrolDomainException e) => e.code,
          'code',
          'route_code_required',
        ),
      ),
    );

    // Chưa cấp quyền GPS -> chặn trước khi ghi DB
    gateway.permissionState = LocationPermissionState.denied;
    await expectLater(
      () => startUseCase(const StartPatrolInput(routeCode: 'TUYEN-01')),
      throwsA(
        isA<PatrolDomainException>().having(
          (PatrolDomainException e) => e.code,
          'code',
          'location_permission_denied',
        ),
      ),
    );
    expect(await db.patrolSessionDao.getOngoingSession(), isNull);

    // Lỗi khởi chạy foreground service -> rollback sạch DB
    gateway.permissionState = LocationPermissionState.grantedAlways;
    gateway.throwOnStart = true;
    await expectLater(
      () => startUseCase(const StartPatrolInput(routeCode: 'TUYEN-01')),
      throwsA(
        isA<PatrolDomainException>().having(
          (PatrolDomainException e) => e.code,
          'code',
          'foreground_service_start_failed',
        ),
      ),
    );
    expect(await db.patrolSessionDao.getOngoingSession(), isNull);

    // Thành công
    gateway.throwOnStart = false;
    await Future<void>.delayed(Duration.zero);
    syncTriggerCount = 0;
    final PatrolSessionEntity session = await startUseCase(
      StartPatrolInput(
        routeCode: 'TUYEN-HCM-01',
        initialNote: 'Kiểm tra măng xông',
        startedAtUtc: fakeNowUtc,
      ),
    );

    expect(session.technicianId, 'tech_01');
    expect(session.technicianEmail, 'ktv01@fiber.vn');
    expect(session.technicianName, 'Nguyễn Văn A');
    expect(session.status, 'active');
    expect(session.currentSegmentIndex, 0);
    expect(session.gpsIntervalSec, 12);
    expect(session.gpsDistanceFilterM, 25.0);
    expect(session.syncStatus, 'pending');
    expect(gateway.running, isTrue);

    await Future<void>.delayed(Duration.zero);
    expect(syncTriggerCount, 1);

    final List<SyncOutboxRow> outbox =
        await db.syncOutboxDao.getTasksForPatrol(session.id);
    expect(outbox.length, 1);
    expect(outbox.first.entityType, 'patrol_start');
    expect(outbox.first.status, 'pending');
  });

  test('Vòng đời Tạm dừng / Tiếp tục nhiều lần (segment 0 -> 1 -> 2) không cộng bước nhảy GPS và loại trừ thời gian nghỉ', () async {
    final StartPatrolUseCase startUseCase = StartPatrolUseCase(
      repository: repository,
      trackingGateway: gateway,
    );
    final PausePatrolUseCase pauseUseCase = PausePatrolUseCase(
      repository: repository,
      trackingGateway: gateway,
      clock: () => fakeNowUtc,
    );
    final ResumePatrolUseCase resumeUseCase = ResumePatrolUseCase(
      repository: repository,
      trackingGateway: gateway,
      clock: () => fakeNowUtc,
    );
    final EndPatrolUseCase endUseCase = EndPatrolUseCase(
      repository: repository,
      trackingGateway: gateway,
      clock: () => fakeNowUtc,
    );

    final PatrolSessionEntity started = await startUseCase(
      StartPatrolInput(routeCode: 'R-MULTI', startedAtUtc: fakeNowUtc),
    );
    final String patrolId = started.id;

    // Đoạn 0: ghi 2 điểm cách nhau ~111m trong 30 giây
    const double seg0Lat1 = 21.0000;
    const double seg0Lat2 = 21.0010;
    final double seg0Dist = GeoMath.haversineMeters(seg0Lat1, 105.8, seg0Lat2, 105.8);
    await repository.recordGpsPoint(
      patrolId: patrolId,
      sample: GpsSample(latitude: seg0Lat1, longitude: 105.8, accuracy: 4.0, timestamp: fakeNowUtc),
      sequenceNo: 1,
      segmentIndex: 0,
      deltaDistanceM: 0.0,
      activeDurationSec: 0,
      nowUtc: fakeNowUtc,
    );
    fakeNowUtc = fakeNowUtc.add(const Duration(seconds: 30));
    await repository.recordGpsPoint(
      patrolId: patrolId,
      sample: GpsSample(latitude: seg0Lat2, longitude: 105.8, accuracy: 4.0, timestamp: fakeNowUtc),
      sequenceNo: 2,
      segmentIndex: 0,
      deltaDistanceM: seg0Dist,
      activeDurationSec: 30,
      nowUtc: fakeNowUtc,
    );

    // Tạm dừng sau 40 giây hoạt động
    fakeNowUtc = fakeNowUtc.add(const Duration(seconds: 10));
    final PatrolSessionEntity paused1 = await pauseUseCase(patrolId);
    expect(paused1.status, 'paused');
    expect(paused1.currentSegmentIndex, 0);
    expect(paused1.activeDurationSec, 40);
    expect(paused1.pausedAt, isNotNull);

    // Nghỉ 15 phút (900 giây) và di chuyển ~2 km sang vị trí mới -> KHÔNG được tính vào thời gian/quãng đường
    fakeNowUtc = fakeNowUtc.add(const Duration(minutes: 15));
    final PatrolSessionEntity resumed1 = await resumeUseCase(patrolId);
    expect(resumed1.status, 'active');
    expect(resumed1.currentSegmentIndex, 1);
    expect(resumed1.pausedAt, isNull);

    const double seg1Lat1 = 21.0200; // nhảy ~2.1 km
    const double seg1Lat2 = 21.0215;
    final double seg1Dist = GeoMath.haversineMeters(seg1Lat1, 105.8, seg1Lat2, 105.8);
    await repository.recordGpsPoint(
      patrolId: patrolId,
      sample: GpsSample(latitude: seg1Lat1, longitude: 105.8, accuracy: 5.0, timestamp: fakeNowUtc),
      sequenceNo: 3,
      segmentIndex: 1,
      deltaDistanceM: 0.0,
      activeDurationSec: 40,
      nowUtc: fakeNowUtc,
    );
    fakeNowUtc = fakeNowUtc.add(const Duration(seconds: 25));
    await repository.recordGpsPoint(
      patrolId: patrolId,
      sample: GpsSample(latitude: seg1Lat2, longitude: 105.8, accuracy: 5.0, timestamp: fakeNowUtc),
      sequenceNo: 4,
      segmentIndex: 1,
      deltaDistanceM: seg1Dist,
      activeDurationSec: 65,
      nowUtc: fakeNowUtc,
    );

    // Tạm dừng lần 2 rồi nghỉ thêm 10 phút
    final PatrolSessionEntity paused2 = await pauseUseCase(patrolId);
    expect(paused2.activeDurationSec, 65);
    fakeNowUtc = fakeNowUtc.add(const Duration(minutes: 10));

    // Tiếp tục đoạn 2 -> thêm 2 điểm và kết thúc sau 20 giây hoạt động
    final PatrolSessionEntity resumed2 = await resumeUseCase(patrolId);
    expect(resumed2.currentSegmentIndex, 2);

    const double seg2Lat1 = 21.0400; // nhảy thêm ~2 km
    const double seg2Lat2 = 21.0408;
    final double seg2Dist = GeoMath.haversineMeters(seg2Lat1, 105.8, seg2Lat2, 105.8);
    await repository.recordGpsPoint(
      patrolId: patrolId,
      sample: GpsSample(latitude: seg2Lat1, longitude: 105.8, accuracy: 4.0, timestamp: fakeNowUtc),
      sequenceNo: 5,
      segmentIndex: 2,
      deltaDistanceM: 0.0,
      activeDurationSec: 65,
      nowUtc: fakeNowUtc,
    );
    fakeNowUtc = fakeNowUtc.add(const Duration(seconds: 20));
    await repository.recordGpsPoint(
      patrolId: patrolId,
      sample: GpsSample(latitude: seg2Lat2, longitude: 105.8, accuracy: 4.0, timestamp: fakeNowUtc),
      sequenceNo: 6,
      segmentIndex: 2,
      deltaDistanceM: seg2Dist,
      activeDurationSec: 85,
      nowUtc: fakeNowUtc,
    );

    final PatrolSessionEntity ended = await endUseCase(patrolId);
    expect(ended.status, 'ended_local');
    expect(ended.endedAt, fakeNowUtc);
    expect(ended.activeDurationSec, 85); // 40 + 25 + 20, loại bỏ hoàn toàn 25 phút nghỉ
    expect(gateway.running, isFalse);

    final double expectedTotal = seg0Dist + seg1Dist + seg2Dist;
    expect(ended.totalDistanceM, closeTo(expectedTotal, 0.01));
    // Khoảng nhảy > 4 km trong lúc tạm dừng không bao giờ bị cộng vào
    expect(ended.totalDistanceM, lessThan(1000.0));
  });

  test('StartPatrolUseCase khi startTracking() ném lỗi bất đồng bộ không kích hoạt sync sớm và rollback sạch patrol_sessions + sync_outbox', () async {
    final StartPatrolUseCase startUseCase = StartPatrolUseCase(
      repository: repository,
      trackingGateway: gateway,
    );

    gateway.asyncThrowOnStart = true;
    syncTriggerCount = 0;

    await expectLater(
      () => startUseCase(
        StartPatrolInput(routeCode: 'R-FAIL-ASYNC', startedAtUtc: fakeNowUtc),
      ),
      throwsA(
        isA<PatrolDomainException>().having(
          (PatrolDomainException e) => e.code,
          'code',
          'foreground_service_start_failed',
        ),
      ),
    );

    // Đợi hết microtask queue để chắc chắn onTriggerSync không bao giờ được gọi
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(syncTriggerCount, 0);
    expect(await db.select(db.patrolSessions).get(), isEmpty);
    expect(await db.select(db.syncOutbox).get(), isEmpty);
  });

  test('PausePatrolUseCase & EndPatrolUseCase bảo toàn thời gian đoạn tiếp tục (currentSegmentIndex == 1) khi mất tracking anchor', () async {
    final StartPatrolUseCase startUseCase = StartPatrolUseCase(
      repository: repository,
      trackingGateway: gateway,
    );
    final PausePatrolUseCase pauseUseCase = PausePatrolUseCase(
      repository: repository,
      trackingGateway: gateway,
      clock: () => fakeNowUtc,
    );
    final ResumePatrolUseCase resumeUseCase = ResumePatrolUseCase(
      repository: repository,
      trackingGateway: gateway,
      clock: () => fakeNowUtc,
    );
    final EndPatrolUseCase endUseCase = EndPatrolUseCase(
      repository: repository,
      trackingGateway: gateway,
      clock: () => fakeNowUtc,
    );

    final PatrolSessionEntity started = await startUseCase(
      StartPatrolInput(routeCode: 'R-ANCHOR-LOSS', startedAtUtc: fakeNowUtc),
    );

    // Chạy 30s ở segment 0 rồi pause -> activeDurationSec = 30
    fakeNowUtc = fakeNowUtc.add(const Duration(seconds: 30));
    await pauseUseCase(started.id);

    // Nghỉ 5 phút rồi resume sang segment 1 (updatedAt = T_resume)
    fakeNowUtc = fakeNowUtc.add(const Duration(minutes: 5));
    await resumeUseCase(started.id);

    // Giả lập mất tracking anchor trong shared storage, chạy thêm 45s rồi Pause
    await gateway.clearTrackingRunAnchor();
    fakeNowUtc = fakeNowUtc.add(const Duration(seconds: 45));
    final PatrolSessionEntity pausedAfterLoss = await pauseUseCase(started.id);
    expect(pausedAfterLoss.currentSegmentIndex, 1);
    expect(pausedAfterLoss.activeDurationSec, 75);

    // Resume sang segment 2, mất anchor lần nữa, chạy thêm 20s rồi End
    await resumeUseCase(started.id);
    await gateway.clearTrackingRunAnchor();
    fakeNowUtc = fakeNowUtc.add(const Duration(seconds: 20));
    final PatrolSessionEntity endedAfterLoss = await endUseCase(started.id);
    expect(endedAfterLoss.currentSegmentIndex, 2);
    expect(endedAfterLoss.activeDurationSec, 95);
  });

  test('PausePatrolUseCase & ResumePatrolUseCase rollback sạch trạng thái DB và anchor khi tracking gateway ném lỗi', () async {
    final StartPatrolUseCase startUseCase = StartPatrolUseCase(
      repository: repository,
      trackingGateway: gateway,
    );
    final PausePatrolUseCase pauseUseCase = PausePatrolUseCase(
      repository: repository,
      trackingGateway: gateway,
      clock: () => fakeNowUtc,
    );
    final ResumePatrolUseCase resumeUseCase = ResumePatrolUseCase(
      repository: repository,
      trackingGateway: gateway,
      clock: () => fakeNowUtc,
    );

    final PatrolSessionEntity started = await startUseCase(
      StartPatrolInput(routeCode: 'R-GATEWAY-FAIL', startedAtUtc: fakeNowUtc),
    );
    await Future<void>.delayed(Duration.zero);
    syncTriggerCount = 0;

    // Đánh dấu outbox ban đầu là 'done' để kiểm tra outbox từ lần transition lỗi cũng bị dọn
    final List<SyncOutboxRow> initialOutbox =
        await db.syncOutboxDao.getTasksForPatrol(started.id);
    for (final SyncOutboxRow r in initialOutbox) {
      await db.syncOutboxDao.markDone(
        r.id,
        updatedAt: fakeNowUtc.toIso8601String(),
      );
    }

    // 1. Lỗi khi Pause -> DB vẫn phải là 'active', activeDurationSec == 0, anchor giữ nguyên T0
    fakeNowUtc = fakeNowUtc.add(const Duration(seconds: 25));
    gateway.throwOnPause = true;
    await expectLater(
      () => pauseUseCase(started.id),
      throwsA(isA<StateError>()),
    );
    await Future<void>.delayed(Duration.zero);
    expect(syncTriggerCount, 0);

    final PatrolSessionRow? afterFailedPause =
        await db.patrolSessionDao.getById(started.id);
    expect(afterFailedPause?.status, 'active');
    expect(afterFailedPause?.pausedAt, isNull);
    expect(afterFailedPause?.activeDurationSec, 0);
    expect(
      (await gateway.readTrackingRunAnchor()).runStartedAtUtc,
      started.startedAt,
    );
    expect(
      (await db.syncOutboxDao.getTasksForPatrol(started.id))
          .where((SyncOutboxRow r) => r.status == 'pending'),
      isEmpty,
    );

    // Pause thành công để test Resume lỗi
    gateway.throwOnPause = false;
    final PatrolSessionEntity paused = await pauseUseCase(started.id);
    expect(paused.status, 'paused');
    expect(paused.activeDurationSec, 25);
    await Future<void>.delayed(Duration.zero);
    expect(syncTriggerCount, 1);

    final List<SyncOutboxRow> pauseOutbox =
        await db.syncOutboxDao.getTasksForPatrol(started.id);
    for (final SyncOutboxRow r in pauseOutbox) {
      await db.syncOutboxDao.markDone(
        r.id,
        updatedAt: fakeNowUtc.toIso8601String(),
      );
    }

    // 2. Lỗi khi Resume -> DB phải quay lại 'paused', currentSegmentIndex == 0, pausedAt giữ nguyên
    fakeNowUtc = fakeNowUtc.add(const Duration(minutes: 2));
    gateway.throwOnResume = true;
    await expectLater(
      () => resumeUseCase(started.id),
      throwsA(isA<StateError>()),
    );
    await Future<void>.delayed(Duration.zero);
    expect(syncTriggerCount, 1);

    final PatrolSessionRow? afterFailedResume =
        await db.patrolSessionDao.getById(started.id);
    expect(afterFailedResume?.status, 'paused');
    expect(afterFailedResume?.currentSegmentIndex, 0);
    expect(afterFailedResume?.pausedAt, paused.pausedAt!.toIso8601String());
    expect(afterFailedResume?.activeDurationSec, 25);
    expect(
      (await db.syncOutboxDao.getTasksForPatrol(started.id))
          .where((SyncOutboxRow r) => r.status == 'pending'),
      isEmpty,
    );
  });
}
