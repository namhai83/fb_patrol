import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:ui';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/isolate.dart';
import 'package:drift/native.dart';
import 'package:fiber_patrol/core/database/app_database.dart';
import 'package:fiber_patrol/core/database/connection/database_connection.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late AppDatabase db;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test('tạo đủ 9 bảng và đúng 16 chỉ mục đặt tên theo lược đồ 02', () async {
    final List<QueryRow> tableRows = await db.customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%' ORDER BY name;",
    ).get();
    final Set<String> tableNames =
        tableRows.map((QueryRow r) => r.read<String>('name')).toSet();

    expect(tableNames, <String>{
      'app_settings',
      'gps_points',
      'patrol_photos',
      'patrol_reports',
      'patrol_sessions',
      'reference_routes',
      'reference_waypoints',
      'sync_outbox',
      'technician_sessions',
    });

    final List<QueryRow> indexRows = await db.customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'index' AND name NOT LIKE 'sqlite_autoindex_%' ORDER BY name;",
    ).get();
    final Set<String> indexNames =
        indexRows.map((QueryRow r) => r.read<String>('name')).toSet();

    expect(indexNames.length, 16);
    expect(indexNames, <String>{
      'idx_tech_sessions_active',
      'idx_ref_routes_imported',
      'idx_ref_waypoints_route_seq',
      'idx_patrol_status',
      'idx_patrol_sync',
      'idx_patrol_tech_started',
      'uq_gps_patrol_seq',
      'idx_gps_sync_queue',
      'idx_gps_patrol_seg',
      'idx_photos_patrol_captured',
      'idx_photos_sync_queue',
      'idx_photos_retention',
      'idx_reports_sync_queue',
      'idx_reports_tech_submitted',
      'idx_outbox_dispatch',
      'idx_outbox_patrol',
    });
  });

  test('cấu hình đúng PRAGMA và WAL mode trên tệp SQLite', () async {
    final Directory tempDir = await Directory.systemTemp.createTemp(
      'fiber_patrol_wal_test_',
    );
    addTearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    final File dbFile = File(p.join(tempDir.path, 'wal_check.sqlite'));
    final AppDatabase fileDb = AppDatabase.forTesting(NativeDatabase(dbFile));
    addTearDown(() async => fileDb.close());

    final QueryRow fk = await fileDb.customSelect('PRAGMA foreign_keys;').getSingle();
    final QueryRow jm = await fileDb.customSelect('PRAGMA journal_mode;').getSingle();
    final QueryRow syncMode =
        await fileDb.customSelect('PRAGMA synchronous;').getSingle();
    final QueryRow busy =
        await fileDb.customSelect('PRAGMA busy_timeout;').getSingle();
    final QueryRow tempStore =
        await fileDb.customSelect('PRAGMA temp_store;').getSingle();

    expect(fk.data.values.first, 1);
    expect(jm.data.values.first.toString().toLowerCase(), 'wal');
    expect(syncMode.data.values.first, 1); // NORMAL
    expect(busy.data.values.first, 5000);
    expect(tempStore.data.values.first, 2); // MEMORY
  });

  test('seed sẵn app_settings id=1 khi tạo mới và chặn id!=1 / CHECK constraints', () async {
    final AppSettingsRow settings = await db.appSettingsDao.getSettings();
    expect(settings.id, 1);
    expect(settings.syncAdapterMode, 'supabase_staging');
    expect(settings.gpsIntervalSec, 10);
    expect(settings.gpsDistanceFilterM, 15.0);
    expect(settings.photoSyncMode, 'auto');

    // Chặn id = 2
    await expectLater(
      () => db.customStatement(
        "INSERT INTO app_settings (id, updated_at) VALUES (2, '2026-11-30T00:00:00.000Z');",
      ),
      throwsA(anything),
    );

    // Chặn enum sai ở technician_sessions
    await expectLater(
      () => db.customStatement(
        "INSERT INTO technician_sessions (technician_id, technician_email, technician_name, auth_provider, last_online_auth_at, is_active, created_at, updated_at) VALUES ('t1', 'a@b.vn', 'An', 'invalid_provider', '2026-11-30T00:00:00.000Z', 1, '2026-11-30T00:00:00.000Z', '2026-11-30T00:00:00.000Z');",
      ),
      throwsA(anything),
    );

    // Chặn SHA-256 không đủ 64 ký tự ở patrol_photos
    await db.patrolSessionDao.insertSession(
      PatrolSessionsCompanion.insert(
        id: 'p1',
        technicianId: 't1',
        technicianEmail: 'a@b.vn',
        technicianName: 'An',
        routeCode: 'R1',
        patrolName: 'Tuyến 1',
        startedAt: '2026-11-30T00:00:00.000Z',
        createdAt: '2026-11-30T00:00:00.000Z',
        updatedAt: '2026-11-30T00:00:00.000Z',
      ),
    );
    await expectLater(
      () => db.patrolPhotoDao.insertPhoto(
        PatrolPhotosCompanion.insert(
          id: 'ph1',
          patrolId: 'p1',
          localFilePath: '/tmp/ph1.jpg',
          fileName: 'ph1.jpg',
          fileSizeBytes: 1024,
          fileSha256: 'short_sha',
          latitude: 21.0,
          longitude: 105.8,
          capturedAt: '2026-11-30T00:00:00.000Z',
          watermarkText: '21.0, 105.8',
          createdAt: '2026-11-30T00:00:00.000Z',
        ),
      ),
      throwsA(anything),
    );

    // Chặn latitude ngoài [-90, 90] và trùng uq_gps_patrol_seq
    await expectLater(
      () => db.customStatement(
        "INSERT INTO gps_points (id, patrol_id, sequence_no, latitude, longitude, timestamp, created_at) VALUES ('g_bad', 'p1', 1, 95.0, 105.0, '2026-11-30T00:00:00.000Z', '2026-11-30T00:00:00.000Z');",
      ),
      throwsA(anything),
    );

    await db.customStatement(
      "INSERT INTO gps_points (id, patrol_id, sequence_no, latitude, longitude, timestamp, created_at) VALUES ('g1', 'p1', 1, 21.0, 105.0, '2026-11-30T00:00:00.000Z', '2026-11-30T00:00:00.000Z');",
    );
    await expectLater(
      () => db.customStatement(
        "INSERT INTO gps_points (id, patrol_id, sequence_no, latitude, longitude, timestamp, created_at) VALUES ('g2', 'p1', 1, 21.1, 105.1, '2026-11-30T00:00:10.000Z', '2026-11-30T00:00:10.000Z');",
      ),
      throwsA(anything),
    );
  });

  test('khóa ngoại ON DELETE CASCADE và ON DELETE SET NULL hoạt động đúng', () async {
    await db.referenceRouteDao.saveRouteWithWaypoints(
      route: ReferenceRoutesCompanion.insert(
        id: 'r1',
        name: 'Tuyến HN-HP',
        sourceFormat: 'kml',
        originalFileName: 'tuyen.kml',
        polylinesJson: '[[[21.0,105.8]]]',
        waypointCount: const Value<int>(1),
        minLat: 21.0,
        maxLat: 21.0,
        minLng: 105.8,
        maxLng: 105.8,
        importedAt: '2026-11-30T00:00:00.000Z',
      ),
      waypoints: <ReferenceWaypointsCompanion>[
        ReferenceWaypointsCompanion.insert(
          id: 'w1',
          routeId: 'r1',
          sequenceNo: 0,
          name: const Value<String?>('Cột 1'),
          waypointType: const Value<String>('pole'),
          latitude: 21.0,
          longitude: 105.8,
        ),
      ],
    );

    await db.patrolSessionDao.insertSession(
      PatrolSessionsCompanion.insert(
        id: 'p1',
        technicianId: 't1',
        technicianEmail: 'a@b.vn',
        technicianName: 'An',
        routeCode: 'R1',
        patrolName: 'Tuyến 1',
        referenceRouteId: const Value<String?>('r1'),
        referenceRouteName: const Value<String?>('Tuyến HN-HP'),
        startedAt: '2026-11-30T00:00:00.000Z',
        createdAt: '2026-11-30T00:00:00.000Z',
        updatedAt: '2026-11-30T00:00:00.000Z',
      ),
    );

    // Xóa route -> reference_waypoints cascade delete, patrol_sessions.reference_route_id -> NULL
    await db.referenceRouteDao.deleteRouteById('r1');
    expect(await db.referenceRouteDao.getWaypointsForRoute('r1'), isEmpty);
    final PatrolSessionRow? patrolAfterRouteDelete =
        await db.patrolSessionDao.getById('p1');
    expect(patrolAfterRouteDelete, isNotNull);
    expect(patrolAfterRouteDelete!.referenceRouteId, isNull);
    expect(patrolAfterRouteDelete.referenceRouteName, 'Tuyến HN-HP');

    // Tạo dữ liệu con của patrol_sessions rồi xóa patrol_sessions -> cascade sạch
    final String sha = List<String>.filled(64, 'a').join();
    await db.gpsPointDao.insertPoint(
      GpsPointsCompanion.insert(
        id: 'g1',
        patrolId: 'p1',
        sequenceNo: 1,
        latitude: 21.0,
        longitude: 105.8,
        timestamp: '2026-11-30T00:00:00.000Z',
        createdAt: '2026-11-30T00:00:00.000Z',
      ),
    );
    await db.patrolPhotoDao.insertPhoto(
      PatrolPhotosCompanion.insert(
        id: 'ph1',
        patrolId: 'p1',
        localFilePath: '/docs/ph1.jpg',
        fileName: 'ph1.jpg',
        fileSizeBytes: 512,
        fileSha256: sha,
        latitude: 21.0,
        longitude: 105.8,
        capturedAt: '2026-11-30T00:00:00.000Z',
        watermarkText: '21.0 | 105.8',
        createdAt: '2026-11-30T00:00:00.000Z',
      ),
    );
    await db.patrolReportDao.upsertReportFromPatrolSnapshot(
      reportId: 'rep1',
      patrolId: 'p1',
      summaryNote: 'Ổn định',
      utcNow: '2026-11-30T00:10:00.000Z',
    );
    await db.syncOutboxDao.enqueueTask(
      SyncOutboxCompanion.insert(
        id: 'ob1',
        entityType: 'patrol_complete',
        entityId: 'rep1',
        patrolId: 'p1',
        createdAt: '2026-11-30T00:10:00.000Z',
        updatedAt: '2026-11-30T00:10:00.000Z',
      ),
    );

    await (db.delete(db.patrolSessions)
          ..where(($PatrolSessionsTable t) => t.id.equals('p1')))
        .go();

    expect(await db.gpsPointDao.getPointsForPatrol('p1'), isEmpty);
    expect(await db.patrolPhotoDao.getPhotosForPatrol('p1'), isEmpty);
    expect(await db.patrolReportDao.getByPatrolId('p1'), isNull);
    expect(await db.syncOutboxDao.getTasksForPatrol('p1'), isEmpty);
  });

  test('8 DAO: .watch() streams, claimPendingBatch, markLocalFilesDeleted & resetAllStuckSyncStates', () async {
    await db.technicianSessionDao.upsertActiveSession(
      TechnicianSessionsCompanion.insert(
        technicianId: 't1',
        technicianEmail: 't1@vn.vn',
        technicianName: 'Nguyễn Văn An',
        lastOnlineAuthAt: '2026-11-30T00:00:00.000Z',
        createdAt: '2026-11-30T00:00:00.000Z',
        updatedAt: '2026-11-30T00:00:00.000Z',
      ),
    );
    expect((await db.technicianSessionDao.getActiveSession())?.technicianId, 't1');

    // Chuyển phiên active sang t2 -> t1 bị deactivate
    await db.technicianSessionDao.upsertActiveSession(
      TechnicianSessionsCompanion.insert(
        technicianId: 't2',
        technicianEmail: 't2@vn.vn',
        technicianName: 'Trần Bình',
        lastOnlineAuthAt: '2026-11-30T00:01:00.000Z',
        createdAt: '2026-11-30T00:01:00.000Z',
        updatedAt: '2026-11-30T00:01:00.000Z',
      ),
    );
    expect((await db.technicianSessionDao.getActiveSession())?.technicianId, 't2');
    expect((await db.technicianSessionDao.findById('t1'))?.isActive, 0);

    await db.patrolSessionDao.insertSession(
      PatrolSessionsCompanion.insert(
        id: 'p1',
        technicianId: 't2',
        technicianEmail: 't2@vn.vn',
        technicianName: 'Trần Bình',
        routeCode: 'R-01',
        patrolName: 'Tuần tra 1',
        startedAt: '2026-11-30T00:00:00.000Z',
        createdAt: '2026-11-30T00:00:00.000Z',
        updatedAt: '2026-11-30T00:00:00.000Z',
      ),
    );

    final List<int> pendingCounts = <int>[];
    final StreamSubscription<int> sub =
        db.gpsPointDao.watchPendingCountForPatrol('p1').listen(pendingCounts.add);
    addTearDown(sub.cancel);

    await db.gpsPointDao.insertPointAndUpdatePatrol(
      point: GpsPointsCompanion.insert(
        id: 'g1',
        patrolId: 'p1',
        sequenceNo: 1,
        latitude: 21.0,
        longitude: 105.8,
        timestamp: '2026-11-30T00:00:10.000Z',
        createdAt: '2026-11-30T00:00:10.000Z',
      ),
      deltaDistanceM: 42.5,
      activeDurationSec: 10,
      updatedAt: '2026-11-30T00:00:10.000Z',
    );
    await Future<void>.delayed(const Duration(milliseconds: 30));

    final PatrolSessionRow? updatedSession = await db.patrolSessionDao.getById('p1');
    expect(updatedSession?.totalDistanceM, 42.5);
    expect(updatedSession?.activeDurationSec, 10);
    expect(pendingCounts, contains(1));

    // Atomic claimPendingBatch: lần 1 lấy g1, lần 2 trả rỗng vì đã chuyển sang 'syncing'
    final List<GpsPointRow> batch1 =
        await db.gpsPointDao.claimPendingBatch(patrolId: 'p1', limit: 10);
    final List<GpsPointRow> batch2 =
        await db.gpsPointDao.claimPendingBatch(patrolId: 'p1', limit: 10);
    expect(batch1.length, 1);
    expect(batch1.first.syncStatus, 'syncing');
    expect(batch2, isEmpty);

    // Reset kẹt 'syncing' / 'in_progress'
    await db.resetAllStuckSyncStates();
    final List<GpsPointRow> afterReset =
        await db.gpsPointDao.getPointsForPatrol('p1');
    expect(afterReset.first.syncStatus, 'pending');

    // markLocalFilesDeleted giữ nguyên dòng trong patrol_photos
    final String sha = List<String>.filled(64, 'b').join();
    await db.patrolPhotoDao.insertPhoto(
      PatrolPhotosCompanion.insert(
        id: 'ph1',
        patrolId: 'p1',
        localFilePath: '/docs/ph1.jpg',
        fileName: 'ph1.jpg',
        fileSizeBytes: 2048,
        fileSha256: sha,
        latitude: 21.0,
        longitude: 105.8,
        capturedAt: '2026-11-30T00:00:15.000Z',
        watermarkText: '21.0 | 105.8',
        createdAt: '2026-11-30T00:00:15.000Z',
      ),
    );
    await db.patrolPhotoDao.markSynced(
      id: 'ph1',
      remoteStoragePath: 't2/p1/ph1.jpg',
      syncedAt: '2026-11-30T00:01:00.000Z',
    );
    await db.patrolPhotoDao.markLocalFilesDeleted(<String>['ph1']);
    final PatrolPhotoRow? photoRow = await db.patrolPhotoDao.getById('ph1');
    expect(photoRow, isNotNull);
    expect(photoRow!.syncStatus, 'synced');
    expect(photoRow.localFileDeleted, 1);
  });

  test('DriftIsolate: đồng bộ .watch() giữa 2 client và phục hồi SendPort chết', () async {
    final Directory tempDir = await Directory.systemTemp.createTemp(
      'fiber_patrol_iso_test_',
    );
    const String testPortName = 'fiber_patrol_db_port_test_only';
    addTearDown(() async {
      final SendPort? port = IsolateNameServer.lookupPortByName(testPortName);
      IsolateNameServer.removePortNameMapping(testPortName);
      if (port != null) {
        try {
          await DriftIsolate.fromConnectPort(port)
              .shutdownAll()
              .timeout(const Duration(seconds: 1));
        } catch (_) {}
      }
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    final String dbPath = p.join(tempDir.path, 'iso_bridge.sqlite');

    // Đăng ký SendPort đã đóng để mô phỏng UI Isolate bị OS kill
    final ReceivePort deadReceivePort = ReceivePort();
    final SendPort staleSendPort = deadReceivePort.sendPort;
    deadReceivePort.close();
    IsolateNameServer.removePortNameMapping(testPortName);
    IsolateNameServer.registerPortWithName(staleSendPort, testPortName);

    final DatabaseConnection conn1 = await connectOrSpawnDriftIsolate(
      dbPath: dbPath,
      portName: testPortName,
      connectTimeout: const Duration(milliseconds: 300),
    );
    final AppDatabase client1 = AppDatabase(conn1);
    addTearDown(() async => client1.close());

    final DatabaseConnection conn2 = await connectOrSpawnDriftIsolate(
      dbPath: dbPath,
      portName: testPortName,
      connectTimeout: const Duration(seconds: 1),
    );
    final AppDatabase client2 = AppDatabase(conn2);
    addTearDown(() async => client2.close());

    final Completer<TechnicianSessionRow> watchCompleter =
        Completer<TechnicianSessionRow>();
    final StreamSubscription<TechnicianSessionRow?> sub =
        client1.technicianSessionDao.watchActiveSession().listen((
      TechnicianSessionRow? row,
    ) {
      if (row != null && !watchCompleter.isCompleted) {
        watchCompleter.complete(row);
      }
    });
    addTearDown(sub.cancel);

    await client2.technicianSessionDao.upsertActiveSession(
      TechnicianSessionsCompanion.insert(
        technicianId: 'tech_iso_1',
        technicianEmail: 'iso@vn.vn',
        technicianName: 'Kỹ thuật viên Isolate',
        lastOnlineAuthAt: '2026-11-30T00:00:00.000Z',
        createdAt: '2026-11-30T00:00:00.000Z',
        updatedAt: '2026-11-30T00:00:00.000Z',
      ),
    );

    final TechnicianSessionRow propagated =
        await watchCompleter.future.timeout(const Duration(seconds: 3));
    expect(propagated.technicianId, 'tech_iso_1');
  });

  test('Future.wait([connectOrSpawnDriftIsolate, connectOrSpawnDriftIsolate]) không lỗi SQLITE_BUSY và đồng bộ .watch()', () async {
    final Directory tempDir = await Directory.systemTemp.createTemp(
      'fiber_patrol_concurrent_iso_',
    );
    const String portName = 'fiber_patrol_concurrent_iso_test_port';
    addTearDown(() async {
      final SendPort? port = IsolateNameServer.lookupPortByName(portName);
      IsolateNameServer.removePortNameMapping(portName);
      if (port != null) {
        try {
          await DriftIsolate.fromConnectPort(port)
              .shutdownAll()
              .timeout(const Duration(seconds: 1));
        } catch (_) {}
      }
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    final String dbPath = p.join(tempDir.path, 'concurrent_iso.sqlite');
    final List<DatabaseConnection> conns = await Future.wait<DatabaseConnection>(
      <Future<DatabaseConnection>>[
        connectOrSpawnDriftIsolate(dbPath: dbPath, portName: portName),
        connectOrSpawnDriftIsolate(dbPath: dbPath, portName: portName),
      ],
    );

    final AppDatabase c1 = AppDatabase(conns[0]);
    final AppDatabase c2 = AppDatabase(conns[1]);
    addTearDown(() async {
      await c1.close();
      await c2.close();
    });

    final Completer<TechnicianSessionRow> watchCompleter =
        Completer<TechnicianSessionRow>();
    final StreamSubscription<TechnicianSessionRow?> sub =
        c1.technicianSessionDao.watchActiveSession().listen((
      TechnicianSessionRow? row,
    ) {
      if (row != null && !watchCompleter.isCompleted) {
        watchCompleter.complete(row);
      }
    });
    addTearDown(sub.cancel);

    await c2.technicianSessionDao.upsertActiveSession(
      TechnicianSessionsCompanion.insert(
        technicianId: 'tech_conc_iso',
        technicianEmail: 'conc@vn.vn',
        technicianName: 'Concurrent Isolate',
        lastOnlineAuthAt: '2026-11-30T00:00:00.000Z',
        createdAt: '2026-11-30T00:00:00.000Z',
        updatedAt: '2026-11-30T00:00:00.000Z',
      ),
    );

    final TechnicianSessionRow propagated =
        await watchCompleter.future.timeout(const Duration(seconds: 3));
    expect(propagated.technicianId, 'tech_conc_iso');
  });

  test('PatrolReportDao.upsertReportFromPatrolSnapshot đặt lại failed -> pending & xóa lastSyncError (giữ nguyên nếu đã synced)', () async {
    const String now = '2026-11-30T00:00:00.000Z';
    await db.patrolSessionDao.insertSession(
      PatrolSessionsCompanion.insert(
        id: 'p_rep_reset',
        technicianId: 't1',
        technicianEmail: 'a@b.vn',
        technicianName: 'An',
        routeCode: 'R1',
        patrolName: 'Tuyến 1',
        startedAt: now,
        createdAt: now,
        updatedAt: now,
      ),
    );

    await db.patrolReportDao.upsertReportFromPatrolSnapshot(
      reportId: 'rep_reset_1',
      patrolId: 'p_rep_reset',
      summaryNote: 'Lần 1',
      utcNow: now,
    );
    await db.patrolReportDao.markFailed(
      id: 'rep_reset_1',
      error: 'Lỗi thử',
    );
    final PatrolReportRow? failedRow =
        await db.patrolReportDao.getByPatrolId('p_rep_reset');
    expect(failedRow?.syncStatus, 'failed');
    expect(failedRow?.lastSyncError, 'Lỗi thử');

    // Gửi lại -> phải reset về pending & xóa lastSyncError
    final PatrolReportRow resubmitted =
        await db.patrolReportDao.upsertReportFromPatrolSnapshot(
      reportId: 'rep_reset_1',
      patrolId: 'p_rep_reset',
      summaryNote: 'Lần 2',
      utcNow: '2026-11-30T00:05:00.000Z',
    );
    expect(resubmitted.syncStatus, 'pending');
    expect(resubmitted.lastSyncError, isNull);
    expect(resubmitted.summaryNote, 'Lần 2');

    // Nếu đã synced -> giữ nguyên synced
    await db.patrolReportDao.markSynced(
      id: 'rep_reset_1',
      serverReportCode: 'BC-1',
      syncedAt: '2026-11-30T00:06:00.000Z',
    );
    final PatrolReportRow afterSynced =
        await db.patrolReportDao.upsertReportFromPatrolSnapshot(
      reportId: 'rep_reset_1',
      patrolId: 'p_rep_reset',
      summaryNote: 'Lần 3',
      utcNow: '2026-11-30T00:07:00.000Z',
    );
    expect(afterSynced.syncStatus, 'synced');
  });

  test('Probe 2D: SyncOutboxDao.enqueueTask đặt lại retryCount = 0 và xóa lastError khi hồi sinh dòng failed', () async {
    const String now = '2026-11-30T00:00:00.000Z';
    await db.patrolSessionDao.insertSession(
      PatrolSessionsCompanion.insert(
        id: 'p_2d',
        technicianId: 't1',
        technicianEmail: 'a@b.vn',
        technicianName: 'An',
        routeCode: 'R1',
        patrolName: 'Probe 2D',
        startedAt: now,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await db.syncOutboxDao.enqueueTask(
      SyncOutboxCompanion.insert(
        id: 'ob_2d',
        entityType: 'gps_batch',
        entityId: 'p_2d',
        patrolId: 'p_2d',
        createdAt: now,
        updatedAt: now,
      ),
    );
    await db.syncOutboxDao.markFailed(
      id: 'ob_2d',
      retryCount: 6,
      nextRetryAt: null,
      lastError: 'Lỗi cũ trước khi xếp hàng lại',
      updatedAt: '2026-11-30T00:05:00.000Z',
    );

    final SyncOutboxRow failedRow =
        (await db.syncOutboxDao.getTasksForPatrol('p_2d')).single;
    expect(failedRow.status, 'failed');
    expect(failedRow.retryCount, 6);
    expect(failedRow.lastError, 'Lỗi cũ trước khi xếp hàng lại');

    const String reenqueueAt = '2026-11-30T00:10:00.000Z';
    await db.syncOutboxDao.enqueueTask(
      SyncOutboxCompanion.insert(
        id: 'ob_2d_new',
        entityType: 'gps_batch',
        entityId: 'p_2d',
        patrolId: 'p_2d',
        createdAt: reenqueueAt,
        updatedAt: reenqueueAt,
      ),
    );

    final SyncOutboxRow revivedRow =
        (await db.syncOutboxDao.getTasksForPatrol('p_2d')).single;
    expect(revivedRow.status, 'pending');
    expect(revivedRow.retryCount, 0);
    expect(revivedRow.lastError, isNull);
    expect(revivedRow.nextRetryAt, isNull);
    expect(revivedRow.updatedAt, reenqueueAt);
  });
}
