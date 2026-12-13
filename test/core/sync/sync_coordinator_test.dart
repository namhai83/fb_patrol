import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:fiber_patrol/core/config/app_env.dart';
import 'package:fiber_patrol/core/config/sync_config_provider.dart';
import 'package:fiber_patrol/core/database/app_database.dart';
import 'package:fiber_patrol/core/database/connection/database_connection.dart';
import 'package:fiber_patrol/core/network/dio_client_factory.dart';
import 'package:fiber_patrol/core/network/supabase_client_provider.dart';
import 'package:fiber_patrol/core/security/secure_storage_service.dart';
import 'package:fiber_patrol/core/sync/application/sync_coordinator.dart';
import 'package:fiber_patrol/core/sync/data/adapters/direct_server_sync_adapter.dart';
import 'package:fiber_patrol/core/sync/domain/entities/sync_adapter_type.dart';
import 'package:fiber_patrol/core/sync/domain/entities/sync_models.dart';
import 'package:fiber_patrol/core/sync/domain/repositories/i_sync_repository.dart';
import 'package:fiber_patrol/core/utils/sha256_helper.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _PassthroughHttpOverrides extends HttpOverrides {}

class _FakeSyncRepo implements ISyncRepository {
  final List<String> callLog = <String>[];
  final List<String> step1Statuses = <String>[];
  final List<String> uploadedPhotoIds = <String>[];
  final List<String> pushedGpsIds = <String>[];

  Future<void> Function(PatrolSessionEntity)? onUpsertSession;
  Future<SyncBatchResult> Function(String, List<GpsPointEntity>)? onPushGps;
  Future<String> Function(PatrolPhotoEntity)? onUploadPhoto;
  Future<ReportSubmitResult> Function(PatrolReportPayload)? onSubmitReport;

  @override
  Future<bool> pingServer() async => true;

  @override
  Future<void> upsertPatrolSession(PatrolSessionEntity session) async {
    callLog.add('step1:${session.id}');
    step1Statuses.add(session.status);
    if (onUpsertSession != null) {
      await onUpsertSession!(session);
    }
  }

  @override
  Future<SyncBatchResult> pushGpsPointsBatch({
    required String patrolId,
    required List<GpsPointEntity> points,
  }) async {
    callLog.add('step2:${points.length}');
    pushedGpsIds.addAll(points.map((GpsPointEntity p) => p.id));
    if (onPushGps != null) {
      return onPushGps!(patrolId, points);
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
  }) async {
    callLog.add('step3:${photo.id}');
    uploadedPhotoIds.add(photo.id);
    if (onUploadPhoto != null) {
      return onUploadPhoto!(photo);
    }
    onProgress?.call(photo.fileSizeBytes, photo.fileSizeBytes);
    return '${photo.technicianId}/${photo.patrolId}/${photo.id}.jpg';
  }

  @override
  Future<ReportSubmitResult> submitCompletedReport({
    required PatrolReportPayload payload,
  }) async {
    callLog.add('step4:${payload.id}');
    if (onSubmitReport != null) {
      return onSubmitReport!(payload);
    }
    return ReportSubmitResult(
      patrolId: payload.patrolId,
      reportId: payload.id,
      status: 'completed',
      serverReportCode: 'BC-20261130-0001',
      ingestedAt: DateTime.now().toUtc(),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late Directory tempDir;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
    db = AppDatabase.forTesting(NativeDatabase.memory());
    tempDir = await Directory.systemTemp.createTemp('fiber_patrol_sync_test_');
  });

  tearDown(() async {
    await db.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<File> createDummyJpeg(String name, {int extraBytes = 0}) async {
    final File f = File(p.join(tempDir.path, name));
    final List<int> bytes = <int>[
      0xFF,
      0xD8,
      0xFF,
      0xE0,
      ...List<int>.filled(16 + extraBytes, 0x42),
      0xFF,
      0xD9,
    ];
    await f.writeAsBytes(bytes, flush: true);
    return f;
  }

  Future<void> seedPatrol({
    required String patrolId,
    String status = 'active',
    int gpsCount = 2,
    bool withPhoto = true,
    bool withReport = true,
  }) async {
    const String now = '2026-11-30T10:00:00.000Z';
    await db.patrolSessionDao.insertSession(
      PatrolSessionsCompanion.insert(
        id: patrolId,
        technicianId: 'tech-1',
        technicianEmail: 'ktv@vn.vn',
        technicianName: 'Nguyễn Văn An',
        routeCode: 'R-HN-01',
        patrolName: 'Tuần tra tuyến HN-01',
        status: Value<String>(status),
        startedAt: now,
        endedAt: status == 'ended_local' || status == 'completed'
            ? const Value<String?>(now)
            : const Value<String?>(null),
        createdAt: now,
        updatedAt: now,
      ),
    );
    await db.syncOutboxDao.enqueueTask(
      SyncOutboxCompanion.insert(
        id: 'ob_start_$patrolId',
        entityType: 'patrol_start',
        entityId: patrolId,
        patrolId: patrolId,
        createdAt: now,
        updatedAt: now,
      ),
    );

    for (int i = 1; i <= gpsCount; i++) {
      await db.gpsPointDao.insertPoint(
        GpsPointsCompanion.insert(
          id: 'gps_${patrolId}_$i',
          patrolId: patrolId,
          sequenceNo: i,
          latitude: 21.0285 + (i * 0.0001),
          longitude: 105.8048 + (i * 0.0001),
          timestamp: now,
          createdAt: now,
        ),
      );
    }
    if (gpsCount > 0) {
      await db.syncOutboxDao.enqueueTask(
        SyncOutboxCompanion.insert(
          id: 'ob_gps_$patrolId',
          entityType: 'gps_batch',
          entityId: patrolId,
          patrolId: patrolId,
          createdAt: now,
          updatedAt: now,
        ),
      );
    }

    if (withPhoto) {
      final File jpg = await createDummyJpeg('photo_$patrolId.jpg');
      final List<int> bytes = await jpg.readAsBytes();
      final String sha = Sha256Helper.sha256HexFromBytes(bytes);
      await db.patrolPhotoDao.insertPhoto(
        PatrolPhotosCompanion.insert(
          id: 'ph_$patrolId',
          patrolId: patrolId,
          localFilePath: jpg.path,
          fileName: 'ph_$patrolId.jpg',
          fileSizeBytes: bytes.length,
          fileSha256: sha,
          latitude: 21.0285,
          longitude: 105.8048,
          capturedAt: now,
          watermarkText: 'Vĩ độ: 21.028500 | Kinh độ: 105.804800\n30/11/2026 17:00:00',
          createdAt: now,
        ),
      );
      await db.syncOutboxDao.enqueueTask(
        SyncOutboxCompanion.insert(
          id: 'ob_photo_$patrolId',
          entityType: 'photo',
          entityId: 'ph_$patrolId',
          patrolId: patrolId,
          createdAt: now,
          updatedAt: now,
        ),
      );
    }

    if (withReport) {
      await db.patrolReportDao.upsertReportFromPatrolSnapshot(
        reportId: 'rep_$patrolId',
        patrolId: patrolId,
        summaryNote: 'Tuyến ổn định',
        utcNow: now,
      );
      await db.syncOutboxDao.enqueueTask(
        SyncOutboxCompanion.insert(
          id: 'ob_complete_$patrolId',
          entityType: 'patrol_complete',
          entityId: 'rep_$patrolId',
          patrolId: patrolId,
          createdAt: now,
          updatedAt: now,
        ),
      );
    }
  }

  test('thứ tự 4 bước chuẩn và kẹp trạng thái Bước 1 (active|ended_local|completed -> in_progress)', () async {
    final _FakeSyncRepo fakeRepo = _FakeSyncRepo();
    final SyncCoordinator coordinator = SyncCoordinator(
      database: db,
      syncRepositoryProvider: () => fakeRepo,
      onRefreshSession: () async => false,
    );

    await seedPatrol(patrolId: 'p_ended', status: 'ended_local');
    final SyncRunSummary summary = await coordinator.syncPending(
      checkConnectivity: false,
    );

    expect(summary.hasErrors, isFalse);
    expect(summary.syncedSessions, 1);
    expect(summary.syncedGpsPoints, 2);
    expect(summary.syncedPhotos, 1);
    expect(summary.syncedReports, 1);

    expect(fakeRepo.callLog, <String>[
      'step1:p_ended',
      'step2:2',
      'step3:ph_p_ended',
      'step4:rep_p_ended',
    ]);
    expect(fakeRepo.step1Statuses, <String>['in_progress']);

    // Kiểm tra completed và paused clamp ở Bước 1
    fakeRepo.callLog.clear();
    fakeRepo.step1Statuses.clear();
    await seedPatrol(
      patrolId: 'p_paused',
      status: 'paused',
      gpsCount: 0,
      withPhoto: false,
      withReport: false,
    );
    await seedPatrol(
      patrolId: 'p_completed',
      status: 'completed',
      gpsCount: 0,
      withPhoto: false,
      withReport: false,
    );
    await coordinator.syncPending(checkConnectivity: false);
    expect(fakeRepo.step1Statuses, containsAll(<String>['paused', 'in_progress']));

    final PatrolSessionRow? completedRow =
        await db.patrolSessionDao.getById('p_ended');
    expect(completedRow?.status, 'completed');
    expect(completedRow?.syncStatus, 'synced');
  });

  test('Report-Authorized Photo Flush: manual mode giữ ảnh chờ khi chưa chốt báo cáo, tự xả khi có báo cáo và giữ ảnh gốc', () async {
    final _FakeSyncRepo fakeRepo = _FakeSyncRepo();
    final SyncCoordinator coordinator = SyncCoordinator(
      database: db,
      syncRepositoryProvider: () => fakeRepo,
      onRefreshSession: () async => false,
    );

    await db.appSettingsDao.updateSettings(
      photoSyncMode: 'manual',
      updatedAt: '2026-11-30T10:00:00.000Z',
    );

    // 1) Chưa chốt báo cáo -> ảnh ở manual mode vẫn giữ pending
    await seedPatrol(
      patrolId: 'p_manual',
      status: 'active',
      gpsCount: 1,
      withPhoto: true,
      withReport: false,
    );
    await coordinator.syncPending(checkConnectivity: false);

    final PatrolPhotoRow? photoBeforeReport =
        await db.patrolPhotoDao.getById('ph_p_manual');
    expect(photoBeforeReport?.syncStatus, 'pending');
    expect(fakeRepo.uploadedPhotoIds, isEmpty);

    // 2) Chốt báo cáo ngoại tuyến -> tự động xả ảnh ở Bước 3 trước Bước 4 và KHÔNG xóa file gốc
    await db.patrolReportDao.upsertReportFromPatrolSnapshot(
      reportId: 'rep_p_manual',
      patrolId: 'p_manual',
      summaryNote: 'Chốt offline',
      utcNow: '2026-11-30T10:05:00.000Z',
    );
    await db.syncOutboxDao.enqueueTask(
      SyncOutboxCompanion.insert(
        id: 'ob_complete_p_manual',
        entityType: 'patrol_complete',
        entityId: 'rep_p_manual',
        patrolId: 'p_manual',
        createdAt: '2026-11-30T10:05:00.000Z',
        updatedAt: '2026-11-30T10:05:00.000Z',
      ),
    );

    final SyncRunSummary summary2 =
        await coordinator.syncPending(checkConnectivity: false);
    expect(summary2.syncedPhotos, 1);
    expect(summary2.syncedReports, 1);

    final PatrolPhotoRow? photoAfterReport =
        await db.patrolPhotoDao.getById('ph_p_manual');
    expect(photoAfterReport?.syncStatus, 'synced');
    expect(photoAfterReport?.localFileDeleted, 0);
    expect(await File(photoAfterReport!.localFilePath).exists(), isTrue);
  });

  test('khóa đồng thời (concurrency guard) ngăn gửi trùng lô GPS khi gọi syncPending song song', () async {
    final _FakeSyncRepo fakeRepo = _FakeSyncRepo()
      ..onPushGps = (String patrolId, List<GpsPointEntity> pts) async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        return SyncBatchResult(
          patrolId: patrolId,
          acceptedIds: pts.map((GpsPointEntity e) => e.id).toList(),
          duplicateIds: const <String>[],
        );
      };

    final SyncCoordinator coordinator = SyncCoordinator(
      database: db,
      syncRepositoryProvider: () => fakeRepo,
      onRefreshSession: () async => false,
    );

    await seedPatrol(
      patrolId: 'p_conc',
      gpsCount: 3,
      withPhoto: false,
      withReport: false,
    );

    await Future.wait(<Future<SyncRunSummary>>[
      coordinator.syncPending(checkConnectivity: false),
      coordinator.syncPending(checkConnectivity: false),
    ]);

    expect(fakeRepo.pushedGpsIds.length, 3);
    expect(fakeRepo.pushedGpsIds.toSet().length, 3);
  });

  test('DirectServerSyncAdapter & SyncCoordinator xử lý HTTP 400, 401 refresh, 409, 413, 422, 500/503 qua HttpServer thật', () async {
    await HttpOverrides.runWithHttpOverrides(() async {
      int authFailuresToReturn = 0;
    bool allowRefresh = true;
    bool force413OnMultiGps = false;
    bool force422PhotoOnce = false;
    bool force503NextSubmit = false;
    bool force400NextSession = false;
    bool force409NextSession = false;
    bool healthMaintenance = false;

    String activeToken = 'token_v1';
    final List<String> receivedAuthHeaders = <String>[];
    final Set<String> serverGpsIds = <String>{};
    final Set<String> serverPhotoIds = <String>{};

    final HttpServer server = await HttpServer.bind('127.0.0.1', 0);
    addTearDown(() async => server.close(force: true));

    server.listen((HttpRequest req) async {
      final BytesBuilder builder = BytesBuilder(copy: false);
      await for (final List<int> chunk in req) {
        builder.add(chunk);
      }
      final Uint8List bodyBytes = builder.takeBytes();
      final String path = req.uri.path;

      Future<void> sendJson(int status, Map<String, dynamic> data) async {
        req.response.statusCode = status;
        req.response.headers.contentType = ContentType.json;
        req.response.write(jsonEncode(data));
        await req.response.close();
      }

      if (path == '/health') {
        if (healthMaintenance) {
          await sendJson(503, <String, dynamic>{
            'error': <String, dynamic>{'code': 'SERVICE_UNAVAILABLE'},
          });
        } else {
          await sendJson(200, <String, dynamic>{'status': 'ok'});
        }
        return;
      }

      if (path == '/auth/refresh') {
        if (!allowRefresh) {
          await sendJson(401, <String, dynamic>{
            'error': <String, dynamic>{'code': 'REFRESH_EXPIRED'},
          });
          return;
        }
        activeToken = 'token_v2';
        await sendJson(200, <String, dynamic>{
          'access_token': activeToken,
          'refresh_token': 'rt_v2',
        });
        return;
      }

      final String? authHeader = req.headers.value(HttpHeaders.authorizationHeader);
      if (authHeader != null) receivedAuthHeaders.add(authHeader);

      if (authFailuresToReturn > 0 || authHeader != 'Bearer $activeToken') {
        if (authFailuresToReturn > 0) authFailuresToReturn--;
        await sendJson(401, <String, dynamic>{
          'error': <String, dynamic>{'code': 'UNAUTHORIZED'},
        });
        return;
      }

      if (req.method == 'PUT' && path.startsWith('/patrols/')) {
        if (force400NextSession) {
          force400NextSession = false;
          await sendJson(400, <String, dynamic>{
            'error': <String, dynamic>{'code': 'BAD_REQUEST'},
          });
          return;
        }
        if (force409NextSession) {
          force409NextSession = false;
          await sendJson(409, <String, dynamic>{
            'error': <String, dynamic>{'code': 'PATROL_ALREADY_COMPLETED'},
          });
          return;
        }
        await sendJson(201, <String, dynamic>{
          'patrol_id': path.split('/').last,
          'status': 'in_progress',
        });
        return;
      }

      if (req.method == 'POST' && path.endsWith('/gps-batch')) {
        final Map<String, dynamic> body =
            jsonDecode(utf8.decode(bodyBytes)) as Map<String, dynamic>;
        final List<dynamic> pts = body['points'] as List<dynamic>;
        if (force413OnMultiGps && pts.length > 2) {
          await sendJson(413, <String, dynamic>{
            'error': <String, dynamic>{'code': 'PAYLOAD_TOO_LARGE'},
          });
          return;
        }
        final List<String> accepted = <String>[];
        final List<String> dup = <String>[];
        for (final dynamic item in pts) {
          final String id = (item as Map<String, dynamic>)['id'] as String;
          if (serverGpsIds.contains(id)) {
            dup.add(id);
          } else {
            serverGpsIds.add(id);
            accepted.add(id);
          }
        }
        await sendJson(200, <String, dynamic>{
          'patrol_id': body['patrol_id'],
          'accepted_ids': accepted,
          'duplicate_ids': dup,
          'server_received_at': DateTime.now().toUtc().toIso8601String(),
        });
        return;
      }

      if (req.method == 'POST' && path.endsWith('/photos')) {
        if (force422PhotoOnce) {
          force422PhotoOnce = false;
          await sendJson(422, <String, dynamic>{
            'error': <String, dynamic>{'code': 'SHA256_MISMATCH'},
          });
          return;
        }
        final String patrolId = path.split('/')[2];
        serverPhotoIds.add(patrolId);
        await sendJson(201, <String, dynamic>{
          'remote_storage_path': '2026/11/30/$patrolId/uploaded.jpg',
        });
        return;
      }

      if (req.method == 'POST' && path.endsWith('/submit')) {
        if (force503NextSubmit) {
          force503NextSubmit = false;
          await sendJson(503, <String, dynamic>{
            'error': <String, dynamic>{'code': 'SERVICE_UNAVAILABLE'},
          });
          return;
        }
        final Map<String, dynamic> body =
            jsonDecode(utf8.decode(bodyBytes)) as Map<String, dynamic>;
        await sendJson(200, <String, dynamic>{
          'patrol_id': body['patrol_id'],
          'report_id': body['id'],
          'status': 'completed',
          'server_report_code': 'BC-20261130-0099',
          'ingested_at': DateTime.now().toUtc().toIso8601String(),
        });
        return;
      }

      await sendJson(404, <String, dynamic>{});
    });

    final SecureStorageService secureStorage = SecureStorageService();
    await secureStorage.saveDirectServerBearerToken('token_v1');
    final Dio dio = DioClientFactory.createDirectServerDio(
      baseUrl: 'http://127.0.0.1:${server.port}',
      secureStorage: secureStorage,
    );
    addTearDown(dio.close);

    final DirectServerSyncAdapter adapter = DirectServerSyncAdapter(dio: dio);

    // pingServer 200 & 503
    expect(await adapter.pingServer(), isTrue);
    healthMaintenance = true;
    expect(await adapter.pingServer(), isFalse);
    healthMaintenance = false;

    final SyncCoordinator coordinator = SyncCoordinator(
      database: db,
      syncRepositoryProvider: () => adapter,
      initialGpsBatchSize: 4,
      onRefreshSession: () async {
        if (!allowRefresh) return false;
        final Response<Map<String, dynamic>> refreshResp =
            await dio.post<Map<String, dynamic>>(
          '/auth/refresh',
          data: const <String, dynamic>{'refresh_token': 'rt_v1'},
        );
        final String? newToken = refreshResp.data?['access_token'] as String?;
        if (newToken == null) return false;
        await secureStorage.saveDirectServerBearerToken(newToken);
        return true;
      },
    );

    // 1) 413 chia đôi lô GPS (4 -> 2) + 401 refresh + fresh FormData photo + 422 SHA-256 recompute + 503 backoff
    await seedPatrol(patrolId: 'p_http', status: 'ended_local', gpsCount: 4);
    // Làm sai nhẹ fileSha256 trong SQLite để kích hoạt 422 recompute
    await (db.update(db.patrolPhotos)
          ..where(($PatrolPhotosTable t) => t.id.equals('ph_p_http')))
        .write(
      PatrolPhotosCompanion(
        fileSha256: Value<String>(List<String>.filled(64, '0').join()),
      ),
    );
    force413OnMultiGps = true;
    authFailuresToReturn = 1; // Gây 401 ở Step 1 -> refresh -> replay
    force422PhotoOnce = true; // Gây 422 ở Step 3 -> recompute SHA256 -> retry
    force503NextSubmit = true; // Gây 503 ở Step 4 -> đặt next_retry_at backoff

    final SyncRunSummary run1 = await coordinator.syncPending(
      patrolId: 'p_http',
      checkConnectivity: false,
    );
    expect(run1.syncedSessions, 1);
    expect(run1.syncedGpsPoints, 4);
    expect(run1.syncedPhotos, 1);
    expect(run1.syncedReports, 0);

    final List<SyncOutboxRow> tasksAfter503 =
        await db.syncOutboxDao.getTasksForPatrol('p_http');
    final SyncOutboxRow completeTask = tasksAfter503.firstWhere(
      (SyncOutboxRow t) => t.entityType == 'patrol_complete',
    );
    expect(completeTask.retryCount, 1);
    expect(completeTask.nextRetryAt, isNotNull);

    // Chạy lại với ignoreBackoff -> Step 4 thành công với BC-20261130-0099
    final SyncRunSummary run2 = await coordinator.syncPending(
      patrolId: 'p_http',
      ignoreBackoff: true,
      checkConnectivity: false,
    );
    expect(run2.syncedReports, 1);
    final PatrolReportRow? savedReport =
        await db.patrolReportDao.getByPatrolId('p_http');
    expect(savedReport?.serverReportCode, 'BC-20261130-0099');
    expect(savedReport?.syncStatus, 'synced');

    // 2) 401 khi refresh thất bại -> pausedDueToAuth = true, dữ liệu vẫn còn nguyên
    allowRefresh = false;
    activeToken = 'other_token';
    await seedPatrol(
      patrolId: 'p_401_fail',
      gpsCount: 1,
      withPhoto: false,
      withReport: false,
    );
    final SyncRunSummary run401 = await coordinator.syncPending(
      patrolId: 'p_401_fail',
      checkConnectivity: false,
    );
    expect(run401.pausedDueToAuth, isTrue);
    expect((await db.gpsPointDao.getPointsForPatrol('p_401_fail')).length, 1);

    // 3) 400 & 409 đánh dấu failed, giữ an toàn dữ liệu SQLite
    allowRefresh = true;
    activeToken = 'token_v2';
    force400NextSession = true;
    await seedPatrol(
      patrolId: 'p_400',
      gpsCount: 0,
      withPhoto: false,
      withReport: false,
    );
    await coordinator.syncPending(
      patrolId: 'p_400',
      checkConnectivity: false,
    );
    expect((await db.patrolSessionDao.getById('p_400'))?.syncStatus, 'failed');

    force409NextSession = true;
    await seedPatrol(
      patrolId: 'p_409',
      gpsCount: 0,
      withPhoto: false,
      withReport: false,
    );
    await coordinator.syncPending(
      patrolId: 'p_409',
      checkConnectivity: false,
    );
    expect((await db.patrolSessionDao.getById('p_409'))?.syncStatus, 'failed');
    }, _PassthroughHttpOverrides());
  });

  test('SyncCoordinator.checkCanSwitchAdapter & supabaseClientProvider an toàn khi chưa cấu hình', () async {
    final ProviderContainer container = ProviderContainer(
      overrides: [
        appEnvProvider.overrideWithValue(AppEnv.defaults()),
        appDatabaseProvider.overrideWithValue(db),
      ],
    );
    addTearDown(container.dispose);

    // Không crash AssertionError khi Supabase chưa initialize
    expect(container.read(supabaseClientProvider), isNull);

    final SyncCoordinator coordinator = SyncCoordinator(
      database: db,
      syncRepositoryProvider: () => _FakeSyncRepo(),
      onRefreshSession: () async => false,
    );
    await seedPatrol(
      patrolId: 'p_guard',
      gpsCount: 0,
      withPhoto: false,
      withReport: false,
    );

    final AdapterSwitchCheckResult blocked =
        await coordinator.checkCanSwitchAdapter(SyncAdapterType.directServer);
    expect(blocked.allowed, isFalse);
    expect(blocked.pendingOutboxCount, greaterThan(0));
  });

  test('auto-sync (ignoreBackoff: false) KHÔNG retry vô hạn các mục đã failed (400/409/413 photo/422), nhưng ignoreBackoff: true thì retry', () async {
    final _FakeSyncRepo fakeRepo = _FakeSyncRepo();
    bool failStep1With400 = false;
    bool failStep1With409 = false;
    bool failPhotoWith413 = false;
    bool failReportWith422 = false;

    fakeRepo.onUpsertSession = (PatrolSessionEntity session) async {
      if (failStep1With400) {
        throw const SyncException(
          statusCode: 400,
          errorCode: 'BAD_REQUEST',
          messageVi: 'Lỗi 400',
        );
      }
      if (failStep1With409) {
        throw const SyncException(
          statusCode: 409,
          errorCode: 'CONFLICT',
          messageVi: 'Lỗi 409',
        );
      }
    };
    fakeRepo.onUploadPhoto = (PatrolPhotoEntity photo) async {
      if (failPhotoWith413) {
        throw const SyncException(
          statusCode: 413,
          errorCode: 'PHOTO_TOO_LARGE',
          messageVi: 'Ảnh quá lớn 413',
        );
      }
      return '${photo.technicianId}/${photo.patrolId}/${photo.id}.jpg';
    };
    fakeRepo.onSubmitReport = (PatrolReportPayload payload) async {
      if (failReportWith422) {
        throw const SyncException(
          statusCode: 422,
          errorCode: 'UNPROCESSABLE',
          messageVi: 'Lỗi 422',
        );
      }
      return ReportSubmitResult(
        patrolId: payload.patrolId,
        reportId: payload.id,
        status: 'completed',
        serverReportCode: 'BC-RETRY-OK',
      );
    };

    final SyncCoordinator coordinator = SyncCoordinator(
      database: db,
      syncRepositoryProvider: () => fakeRepo,
      onRefreshSession: () async => false,
    );

    // 1) 400 trên Step 1 -> failed, auto-sync tiếp theo không được gọi lại
    failStep1With400 = true;
    await seedPatrol(
      patrolId: 'p_fail_400',
      gpsCount: 1,
      withPhoto: false,
      withReport: false,
    );
    await coordinator.syncPending(checkConnectivity: false);
    expect(fakeRepo.callLog, <String>['step1:p_fail_400']);
    expect((await db.patrolSessionDao.getById('p_fail_400'))?.syncStatus, 'failed');

    fakeRepo.callLog.clear();
    await coordinator.syncPending(checkConnectivity: false);
    expect(fakeRepo.callLog, isEmpty);

    // Manual retry (ignoreBackoff: true) -> thành công
    failStep1With400 = false;
    await coordinator.syncPending(
      ignoreBackoff: true,
      checkConnectivity: false,
    );
    expect(fakeRepo.callLog, contains('step1:p_fail_400'));
    expect((await db.patrolSessionDao.getById('p_fail_400'))?.syncStatus, 'synced');

    // 2) 409 trên Step 1 -> failed, auto-sync tiếp theo không gọi lại
    fakeRepo.callLog.clear();
    failStep1With409 = true;
    await seedPatrol(
      patrolId: 'p_fail_409',
      gpsCount: 0,
      withPhoto: false,
      withReport: false,
    );
    await coordinator.syncPending(checkConnectivity: false);
    expect(fakeRepo.callLog, <String>['step1:p_fail_409']);
    expect((await db.patrolSessionDao.getById('p_fail_409'))?.syncStatus, 'failed');

    fakeRepo.callLog.clear();
    await coordinator.syncPending(checkConnectivity: false);
    expect(fakeRepo.callLog, isEmpty);
    await db.syncOutboxDao.markDoneForPatrolAndType(
      patrolId: 'p_fail_409',
      entityType: 'patrol_start',
      updatedAt: '2026-11-30T11:00:00.000Z',
    );
    await db.patrolSessionDao.updateSyncStatus(
      id: 'p_fail_409',
      syncStatus: 'synced',
      updatedAt: '2026-11-30T11:00:00.000Z',
    );

    // 3) 413 trên Photo (Step 3) -> failed, auto-sync tiếp theo không gọi lại, ignoreBackoff: true retry được
    failStep1With409 = false;
    failPhotoWith413 = true;
    await seedPatrol(
      patrolId: 'p_fail_413_photo',
      gpsCount: 1,
      withPhoto: true,
      withReport: true,
    );
    await coordinator.syncPending(checkConnectivity: false);
    expect((await db.patrolPhotoDao.getById('ph_p_fail_413_photo'))?.syncStatus, 'failed');

    fakeRepo.callLog.clear();
    await coordinator.syncPending(checkConnectivity: false);
    expect(fakeRepo.callLog, isEmpty);

    failPhotoWith413 = false;
    final SyncRunSummary retry413 = await coordinator.syncPending(
      ignoreBackoff: true,
      checkConnectivity: false,
    );
    expect(retry413.syncedPhotos, 1);
    expect(retry413.syncedReports, 1);

    // 4) 422 vĩnh viễn trên Report (Step 4) -> failed, auto-sync tiếp theo không gọi lại
    failReportWith422 = true;
    await seedPatrol(
      patrolId: 'p_fail_422_rep',
      gpsCount: 1,
      withPhoto: false,
      withReport: true,
    );
    await coordinator.syncPending(checkConnectivity: false);
    expect((await db.patrolReportDao.getByPatrolId('p_fail_422_rep'))?.syncStatus, 'failed');

    fakeRepo.callLog.clear();
    await coordinator.syncPending(checkConnectivity: false);
    expect(fakeRepo.callLog, isEmpty);

    failReportWith422 = false;
    final SyncRunSummary retry422 = await coordinator.syncPending(
      ignoreBackoff: true,
      checkConnectivity: false,
    );
    expect(retry422.syncedReports, 1);
  });

  test('per-step next_retry_at backoff KHÔNG bị bỏ qua khi cùng patrol có outbox task khác với next_retry_at == null', () async {
    final _FakeSyncRepo fakeRepo = _FakeSyncRepo();
    bool failStep1With500 = true;

    fakeRepo.onUpsertSession = (PatrolSessionEntity session) async {
      if (failStep1With500) {
        throw const SyncException(
          statusCode: 500,
          errorCode: 'SERVER_ERROR',
          messageVi: 'Lỗi tạm thời 500',
        );
      }
    };

    final SyncCoordinator coordinator = SyncCoordinator(
      database: db,
      syncRepositoryProvider: () => fakeRepo,
      onRefreshSession: () async => false,
    );

    // Seed patrol có cả patrol_start và photo (photo.nextRetryAt == null)
    await seedPatrol(
      patrolId: 'p_backoff_step1',
      gpsCount: 0,
      withPhoto: true,
      withReport: false,
    );

    // Lượt 1: Step 1 lỗi 500 -> patrol_start.next_retry_at = now + 30s; photo.next_retry_at vẫn null
    final SyncRunSummary first = await coordinator.syncPending(
      checkConnectivity: false,
    );
    expect(first.syncedSessions, 0);
    expect(first.syncedPhotos, 0);

    final List<SyncOutboxRow> tasks =
        await db.syncOutboxDao.getTasksForPatrol('p_backoff_step1');
    final SyncOutboxRow startTask =
        tasks.firstWhere((SyncOutboxRow t) => t.entityType == 'patrol_start');
    final SyncOutboxRow photoTask =
        tasks.firstWhere((SyncOutboxRow t) => t.entityType == 'photo');
    expect(startTask.status, 'pending');
    expect(startTask.nextRetryAt, isNotNull);
    expect(photoTask.nextRetryAt, isNull);

    // Lượt 2 ngay lập tức (ignoreBackoff: false): KHÔNG được bypass backoff của Step 1
    failStep1With500 = false;
    fakeRepo.callLog.clear();
    final SyncRunSummary second = await coordinator.syncPending(
      checkConnectivity: false,
    );
    expect(second.syncedSessions, 0);
    expect(second.syncedPhotos, 0);
    expect(fakeRepo.callLog, isEmpty);

    // Khi gọi manual retry (ignoreBackoff: true): đồng bộ thành công
    final SyncRunSummary manual = await coordinator.syncPending(
      ignoreBackoff: true,
      checkConnectivity: false,
    );
    expect(manual.syncedSessions, 1);
    expect(manual.syncedPhotos, 1);
  });

  test('các lời gọi syncPending(forceManualPhotos: true) song song được tuần tự hóa hoàn toàn, không chạy chồng _runSyncInternal', () async {
    int activeConcurrent = 0;
    int maxObservedConcurrent = 0;

    final _FakeSyncRepo fakeRepo = _FakeSyncRepo()
      ..onUpsertSession = (PatrolSessionEntity session) async {
        activeConcurrent++;
        if (activeConcurrent > maxObservedConcurrent) {
          maxObservedConcurrent = activeConcurrent;
        }
        await Future<void>.delayed(const Duration(milliseconds: 30));
        activeConcurrent--;
      }
      ..onUploadPhoto = (PatrolPhotoEntity photo) async {
        activeConcurrent++;
        if (activeConcurrent > maxObservedConcurrent) {
          maxObservedConcurrent = activeConcurrent;
        }
        await Future<void>.delayed(const Duration(milliseconds: 30));
        activeConcurrent--;
        return '${photo.technicianId}/${photo.patrolId}/${photo.id}.jpg';
      };

    final SyncCoordinator coordinator = SyncCoordinator(
      database: db,
      syncRepositoryProvider: () => fakeRepo,
      onRefreshSession: () async => false,
    );

    await seedPatrol(
      patrolId: 'p_serial_force',
      gpsCount: 1,
      withPhoto: true,
      withReport: false,
    );

    await Future.wait(<Future<SyncRunSummary>>[
      coordinator.syncPending(checkConnectivity: false),
      coordinator.syncPending(forceManualPhotos: true, checkConnectivity: false),
      coordinator.syncPending(forceManualPhotos: true, checkConnectivity: false),
    ]);

    expect(maxObservedConcurrent, 1);
    expect(fakeRepo.uploadedPhotoIds.length, 1);
  });

  test('409 Conflict trên Step 4 với ISyncRemoteStatusProbe đối chiếu trạng thái completed từ Server thành synced', () async {
    final _FakeProbeSyncRepo probeRepo = _FakeProbeSyncRepo()
      ..onSubmitReport = (PatrolReportPayload payload) async {
        throw const SyncException(
          statusCode: 409,
          errorCode: 'RLS_CONFLICT',
          messageVi: 'Xung đột trạng thái',
        );
      }
      ..remoteState = const RemotePatrolState(
        status: 'completed',
        reportId: 'rep_p_409_probe',
        serverReportCode: 'BC-PROBE-409',
      );

    final SyncCoordinator coordinator = SyncCoordinator(
      database: db,
      syncRepositoryProvider: () => probeRepo,
      onRefreshSession: () async => false,
    );

    await seedPatrol(
      patrolId: 'p_409_probe',
      status: 'ended_local',
      gpsCount: 1,
      withPhoto: false,
      withReport: true,
    );

    final SyncRunSummary summary = await coordinator.syncPending(
      checkConnectivity: false,
    );
    expect(summary.hasErrors, isFalse);
    expect(summary.syncedReports, 1);

    final PatrolReportRow? report =
        await db.patrolReportDao.getByPatrolId('p_409_probe');
    final PatrolSessionRow? session =
        await db.patrolSessionDao.getById('p_409_probe');
    expect(report?.syncStatus, 'synced');
    expect(report?.serverReportCode, 'BC-PROBE-409');
    expect(session?.status, 'completed');
    expect(session?.syncStatus, 'synced');
  });
}

class _FakeProbeSyncRepo extends _FakeSyncRepo
    implements ISyncRemoteStatusProbe {
  RemotePatrolState? remoteState;

  @override
  Future<RemotePatrolState?> fetchRemotePatrolState(String patrolId) async {
    return remoteState;
  }
}
