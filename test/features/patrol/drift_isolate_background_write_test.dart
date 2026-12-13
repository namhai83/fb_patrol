import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:ui';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/isolate.dart';
import 'package:fiber_patrol/core/database/app_database.dart';
import 'package:fiber_patrol/core/database/connection/database_connection.dart';
import 'package:fiber_patrol/features/patrol/data/services/location_gateway.dart';
import 'package:fiber_patrol/features/patrol/data/services/patrol_background_engine.dart';
import 'package:fiber_patrol/features/patrol/domain/entities/gps_point_entity.dart';
import 'package:fiber_patrol/features/patrol/domain/services/i_patrol_tracking_gateway.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _IsolateFakeLocationGateway implements ILocationGateway {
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

Future<void> _backgroundIsolateEntryPoint(
  ({SendPort connectPort, SendPort replyPort, String patrolId}) args,
) async {
  final DriftIsolate remoteIsolate =
      DriftIsolate.fromConnectPort(args.connectPort);
  final DatabaseConnection conn = await remoteIsolate.connect();
  final AppDatabase bgDb = AppDatabase(conn);
  final _IsolateFakeLocationGateway locationGateway =
      _IsolateFakeLocationGateway();

  final DateTime baseTime = DateTime.utc(2026, 11, 30, 14, 0, 0);
  int step = 0;

  final PatrolBackgroundEngine engine = PatrolBackgroundEngine(
    openDatabase: () async => bgDb,
    locationGateway: locationGateway,
    readSharedString: (String key) async {
      if (key == PatrolForegroundStorageKeys.activePatrolId) {
        return args.patrolId;
      }
      if (key == PatrolForegroundStorageKeys.runStartedAtUtc) {
        return baseTime.toIso8601String();
      }
      return null;
    },
    readSharedInt: (String key) async => 0,
    updateNotification: (String _, String _) async {},
    sendToMain: (Object _) {},
    clock: () => baseTime.add(Duration(seconds: step * 10)),
  );

  try {
    await engine.onStart();
    for (int i = 0; i < 20; i++) {
      step = i;
      locationGateway.controller.add(
        GpsSample(
          latitude: 21.0 + (i * 0.0002),
          longitude: 105.8,
          accuracy: 4.0,
          speed: 3.0,
          timestamp: baseTime.add(Duration(seconds: i * 10)),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    await engine.flushPendingProcessing();
    await engine.onDestroy();
    await locationGateway.dispose();
    args.replyPort.send('OK');
  } catch (e, st) {
    await locationGateway.dispose();
    args.replyPort.send('ERR:$e\n$st');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('DriftIsolate: background Isolate ghi đồng thời qua SendPort, UI .watch() cập nhật và phục hồi SendPort chết', () async {
    final Directory tempDir = await Directory.systemTemp.createTemp(
      'fiber_patrol_m2_iso_',
    );
    const String testPortName = 'fiber_patrol_m2_bg_write_test_port';

    addTearDown(() async {
      final SendPort? port = IsolateNameServer.lookupPortByName(testPortName);
      IsolateNameServer.removePortNameMapping(testPortName);
      if (port != null) {
        try {
          await DriftIsolate.fromConnectPort(port)
              .shutdownAll()
              .timeout(const Duration(seconds: 2));
        } catch (_) {}
      }
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    final String dbPath = p.join(tempDir.path, 'patrol_m2_iso.sqlite');

    // Mô phỏng SendPort chết còn sót lại trong IsolateNameServer
    final ReceivePort deadReceivePort = ReceivePort();
    final SendPort staleSendPort = deadReceivePort.sendPort;
    deadReceivePort.close();
    IsolateNameServer.removePortNameMapping(testPortName);
    IsolateNameServer.registerPortWithName(staleSendPort, testPortName);

    final DatabaseConnection uiConn = await connectOrSpawnDriftIsolate(
      dbPath: dbPath,
      portName: testPortName,
      connectTimeout: const Duration(milliseconds: 350),
    );
    final AppDatabase uiDb = AppDatabase(uiConn);
    addTearDown(() async => uiDb.close());

    final SendPort? liveConnectPort =
        IsolateNameServer.lookupPortByName(testPortName);
    expect(liveConnectPort, isNotNull);
    expect(identical(liveConnectPort, staleSendPort), isFalse);

    const String nowIso = '2026-11-30T14:00:00.000Z';
    const String patrolId = 'patrol_iso_bg_01';
    await uiDb.patrolSessionDao.insertSession(
      PatrolSessionsCompanion.insert(
        id: patrolId,
        technicianId: 'tech_iso',
        technicianEmail: 'iso@fiber.vn',
        technicianName: 'KTV Isolate',
        routeCode: 'R-ISO',
        patrolName: 'Tuần tra Isolate',
        startedAt: nowIso,
        createdAt: nowIso,
        updatedAt: nowIso,
      ),
    );

    final Completer<List<GpsPointRow>> twentyPointsCompleter =
        Completer<List<GpsPointRow>>();
    final StreamSubscription<List<GpsPointRow>> watchSub =
        uiDb.gpsPointDao.watchPointsForPatrol(patrolId).listen(
      (List<GpsPointRow> rows) {
        if (rows.length >= 20 && !twentyPointsCompleter.isCompleted) {
          twentyPointsCompleter.complete(rows);
        }
      },
    );
    addTearDown(watchSub.cancel);

    final ReceivePort replyPort = ReceivePort();
    addTearDown(replyPort.close);

    final Isolate bgIsolate = await Isolate.spawn<
        ({SendPort connectPort, SendPort replyPort, String patrolId})>(
      _backgroundIsolateEntryPoint,
      (
        connectPort: liveConnectPort!,
        replyPort: replyPort.sendPort,
        patrolId: patrolId,
      ),
    );
    addTearDown(() => bgIsolate.kill(priority: Isolate.immediate));

    // Ghi/đọc đồng thời ở Main UI Isolate trong khi Background Isolate đang ghi
    int totalSyncedFromUi = 0;
    final Completer<String> bgDoneCompleter = Completer<String>();
    final StreamSubscription<dynamic> replySub = replyPort.listen((dynamic msg) {
      if (!bgDoneCompleter.isCompleted) {
        bgDoneCompleter.complete(msg.toString());
      }
    });
    addTearDown(replySub.cancel);

    while (!bgDoneCompleter.isCompleted) {
      final List<GpsPointRow> claimed = await uiDb.gpsPointDao.claimPendingBatch(
        patrolId: patrolId,
        limit: 5,
      );
      if (claimed.isNotEmpty) {
        await uiDb.gpsPointDao.markBatchSynced(
          ids: claimed.map((GpsPointRow r) => r.id).toList(),
          syncedAt: nowIso,
        );
        totalSyncedFromUi += claimed.length;
      }
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }

    final String bgResult = await bgDoneCompleter.future.timeout(
      const Duration(seconds: 10),
    );
    expect(bgResult, 'OK');

    // Đồng bộ nốt phần còn lại sau khi background isolate ghi xong
    while (true) {
      final List<GpsPointRow> claimed = await uiDb.gpsPointDao.claimPendingBatch(
        patrolId: patrolId,
        limit: 10,
      );
      if (claimed.isEmpty) break;
      await uiDb.gpsPointDao.markBatchSynced(
        ids: claimed.map((GpsPointRow r) => r.id).toList(),
        syncedAt: nowIso,
      );
      totalSyncedFromUi += claimed.length;
    }

    final List<GpsPointRow> observedPoints =
        await twentyPointsCompleter.future.timeout(const Duration(seconds: 5));
    expect(observedPoints.length, 20);
    expect(totalSyncedFromUi, 20);
    expect(await uiDb.gpsPointDao.countUnsyncedForPatrol(patrolId), 0);
    expect(
      observedPoints.map((GpsPointRow r) => r.sequenceNo).toList(),
      List<int>.generate(20, (int i) => i + 1),
    );
  });
}
