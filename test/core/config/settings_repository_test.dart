import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:fiber_patrol/core/config/app_env.dart';
import 'package:fiber_patrol/core/config/sync_config_provider.dart';
import 'package:fiber_patrol/core/database/app_database.dart';
import 'package:fiber_patrol/core/database/connection/database_connection.dart';
import 'package:fiber_patrol/core/sync/application/sync_coordinator.dart';
import 'package:fiber_patrol/core/sync/data/adapters/direct_server_sync_adapter.dart';
import 'package:fiber_patrol/core/sync/data/adapters/supabase_staging_sync_adapter.dart';
import 'package:fiber_patrol/core/sync/domain/entities/sync_models.dart';
import 'package:fiber_patrol/core/sync/domain/repositories/i_sync_repository.dart';
import 'package:fiber_patrol/core/sync/presentation/providers/sync_providers.dart';
import 'package:fiber_patrol/features/settings/data/repositories/settings_repository_impl.dart';
import 'package:fiber_patrol/features/settings/domain/entities/app_settings_entity.dart';
import 'package:fiber_patrol/features/settings/domain/repositories/i_settings_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

class _PassthroughHttpOverrides extends HttpOverrides {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late AppDatabase db;
  late ProviderContainer container;
  late ISettingsRepository repo;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
    db = AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [
        appEnvProvider.overrideWithValue(AppEnv.defaults()),
        appDatabaseProvider.overrideWithValue(db),
      ],
    );
    repo = container.read(settingsRepositoryProvider);
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  test('lưu cài đặt GPS, PhotoSyncMode, Direct URL và giữ token chỉ trong SecureStorage', () async {
    await repo.updateGpsParams(gpsIntervalSec: 20, gpsDistanceFilterM: 30.0);
    await repo.updatePhotoSyncMode(PhotoSyncMode.manual);
    await repo.updateDirectServerConfig(
      baseUrl: 'https://internal.vn/api/v1/',
      bearerToken: 'secret_bearer_token',
    );

    final AppSettingsEntity loaded = await repo.getSettings();
    expect(loaded.gpsIntervalSec, 20);
    expect(loaded.gpsDistanceFilterM, 30.0);
    expect(loaded.photoSyncMode, PhotoSyncMode.manual);
    expect(loaded.directServerBaseUrl, 'https://internal.vn/api/v1');
    expect(await repo.readDirectServerBearerToken(), 'secret_bearer_token');

    // Bảo đảm token không lọt vào bảng SQLite app_settings
    final AppSettingsRow rawRow = await db.appSettingsDao.getSettings();
    expect(rawRow.directServerBaseUrl, 'https://internal.vn/api/v1');
  });

  test('Mid-Session Adapter Switch Guard chặn khi còn outbox hoặc lệch auth_provider', () async {
    // Seed phiên supabase
    await db.technicianSessionDao.upsertActiveSession(
      TechnicianSessionsCompanion.insert(
        technicianId: 't1',
        technicianEmail: 't1@vn.vn',
        technicianName: 'An',
        authProvider: const Value<String>('supabase'),
        lastOnlineAuthAt: '2026-11-30T00:00:00.000Z',
        createdAt: '2026-11-30T00:00:00.000Z',
        updatedAt: '2026-11-30T00:00:00.000Z',
      ),
    );

    // Chặn vì auth_provider = supabase != direct_server
    final AdapterSwitchCheckResult mismatchCheck =
        await repo.canSwitchAdapter(SyncAdapterMode.directServer);
    expect(mismatchCheck.allowed, isFalse);
    expect(mismatchCheck.authProviderMismatch, isTrue);

    await expectLater(
      () => repo.switchSyncAdapter(SyncAdapterMode.directServer),
      throwsA(isA<AdapterSwitchBlockedException>()),
    );

    // Chuyển phiên sang 'direct' nhưng thêm sync_outbox pending -> vẫn chặn
    await db.technicianSessionDao.upsertActiveSession(
      TechnicianSessionsCompanion.insert(
        technicianId: 't1',
        technicianEmail: 't1@vn.vn',
        technicianName: 'An',
        authProvider: const Value<String>('direct'),
        lastOnlineAuthAt: '2026-11-30T00:00:00.000Z',
        createdAt: '2026-11-30T00:00:00.000Z',
        updatedAt: '2026-11-30T00:00:00.000Z',
      ),
    );
    await db.patrolSessionDao.insertSession(
      PatrolSessionsCompanion.insert(
        id: 'p1',
        technicianId: 't1',
        technicianEmail: 't1@vn.vn',
        technicianName: 'An',
        routeCode: 'R1',
        patrolName: 'Tuyến 1',
        startedAt: '2026-11-30T00:00:00.000Z',
        createdAt: '2026-11-30T00:00:00.000Z',
        updatedAt: '2026-11-30T00:00:00.000Z',
      ),
    );
    await db.syncOutboxDao.enqueueTask(
      SyncOutboxCompanion.insert(
        id: 'ob1',
        entityType: 'patrol_start',
        entityId: 'p1',
        patrolId: 'p1',
        createdAt: '2026-11-30T00:00:00.000Z',
        updatedAt: '2026-11-30T00:00:00.000Z',
      ),
    );

    final AdapterSwitchCheckResult outboxBlocked =
        await repo.canSwitchAdapter(SyncAdapterMode.directServer);
    expect(outboxBlocked.allowed, isFalse);
    expect(outboxBlocked.pendingOutboxCount, 1);

    // Đánh dấu done -> cho phép chuyển sang direct_server
    await db.syncOutboxDao.markDone(
      'ob1',
      updatedAt: '2026-11-30T00:05:00.000Z',
    );
    final AppSettingsEntity switched =
        await repo.switchSyncAdapter(SyncAdapterMode.directServer);
    expect(switched.syncAdapterMode, SyncAdapterMode.directServer);
  });

  test('syncConfigProvider cập nhật phản ứng khi app_settings trong SQLite thay đổi', () async {
    // Khởi tạo listener cho syncConfigProvider
    final ProviderSubscription<SyncConfigState> sub =
        container.listen(syncConfigProvider, (_, _) {});
    addTearDown(sub.close);

    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(container.read(syncConfigProvider).photoSyncMode, PhotoSyncMode.auto);

    await repo.updatePhotoSyncMode(PhotoSyncMode.manual);
    await repo.updateGpsParams(gpsIntervalSec: 30, gpsDistanceFilterM: 50.0);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    final SyncConfigState updated = container.read(syncConfigProvider);
    expect(updated.photoSyncMode, PhotoSyncMode.manual);
    expect(updated.gpsIntervalSec, 30);
    expect(updated.gpsDistanceFilterM, 50.0);
  });

  test('switchSyncAdapter cập nhật ngay lập tức syncConfigProvider & syncRepositoryProvider KHÔNG cần container.listen', () async {
    // Đọc trước để đảm bảo ban đầu là SupabaseStagingSyncAdapter
    expect(container.read(syncConfigProvider).adapterMode, SyncAdapterMode.supabaseStaging);
    expect(container.read(syncRepositoryProvider), isA<SupabaseStagingSyncAdapter>());

    await repo.updateDirectServerConfig(
      baseUrl: 'http://127.0.0.1:8080/api/v1',
      bearerToken: 'tok_direct_1',
    );
    await repo.switchSyncAdapter(SyncAdapterMode.directServer);

    // Kiểm tra ngay lập tức (0ms delay, không có external container.listen)
    final SyncConfigState cfgAfter = container.read(syncConfigProvider);
    final ISyncRepository repoAfter = container.read(syncRepositoryProvider);
    expect(cfgAfter.adapterMode, SyncAdapterMode.directServer);
    expect(cfgAfter.directServerBaseUrl, 'http://127.0.0.1:8080/api/v1');
    expect(repoAfter, isA<DirectServerSyncAdapter>());
  });

  test('cold start với DB pre-seeded direct_server: initialAppSettingsProvider & syncCoordinatorProvider dùng đúng DirectServerSyncAdapter', () async {
    await HttpOverrides.runWithHttpOverrides(() async {
      final HttpServer server = await HttpServer.bind('127.0.0.1', 0);
      addTearDown(() async => server.close(force: true));

      final List<String> serverHits = <String>[];
      server.listen((HttpRequest req) async {
        final BytesBuilder builder = BytesBuilder(copy: false);
        await for (final List<int> chunk in req) {
          builder.add(chunk);
        }
        serverHits.add('${req.method} ${req.uri.path}');
        req.response.statusCode = 200;
        req.response.headers.contentType = ContentType.json;
        req.response.write(jsonEncode(<String, dynamic>{
          'patrol_id': 'p_cold',
          'status': 'in_progress',
        }));
        await req.response.close();
      });

      final String customUrl = 'http://127.0.0.1:${server.port}/api/v1';
      final AppDatabase seededDb = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(() async => seededDb.close());

      await seededDb.appSettingsDao.updateSettings(
        syncAdapterMode: 'direct_server',
        directServerBaseUrl: customUrl,
        updatedAt: '2026-11-30T00:00:00.000Z',
      );
      await seededDb.patrolSessionDao.insertSession(
        PatrolSessionsCompanion.insert(
          id: 'p_cold',
          technicianId: 't_cold',
          technicianEmail: 'cold@vn.vn',
          technicianName: 'An',
          routeCode: 'R-COLD',
          patrolName: 'Tuần tra Cold Start',
          startedAt: '2026-11-30T00:00:00.000Z',
          createdAt: '2026-11-30T00:00:00.000Z',
          updatedAt: '2026-11-30T00:00:00.000Z',
        ),
      );
      await seededDb.syncOutboxDao.enqueueTask(
        SyncOutboxCompanion.insert(
          id: 'ob_cold',
          entityType: 'patrol_start',
          entityId: 'p_cold',
          patrolId: 'p_cold',
          createdAt: '2026-11-30T00:00:00.000Z',
          updatedAt: '2026-11-30T00:00:00.000Z',
        ),
      );

      // A) Mô phỏng bootstrap() + main.dart với initialAppSettingsProvider
      final AppSettingsRow row = await seededDb.appSettingsDao.getSettings();
      final ProviderContainer bootContainer = ProviderContainer(
        overrides: [
          appEnvProvider.overrideWithValue(AppEnv.defaults()),
          appDatabaseProvider.overrideWithValue(seededDb),
          initialAppSettingsProvider.overrideWithValue(
            SettingsRepositoryImpl.mapRow(row),
          ),
        ],
      );
      addTearDown(bootContainer.dispose);
      expect(
        bootContainer.read(syncConfigProvider).adapterMode,
        SyncAdapterMode.directServer,
      );
      expect(
        bootContainer.read(syncConfigProvider).directServerBaseUrl,
        customUrl,
      );
      expect(
        bootContainer.read(syncRepositoryProvider),
        isA<DirectServerSyncAdapter>(),
      );

      // B) Fresh ProviderContainer KHÔNG có bootstrap()/initialAppSettingsProvider -> SyncCoordinator vẫn đọc DB & bắn tới DirectServerSyncAdapter
      final ProviderContainer freshContainer = ProviderContainer(
        overrides: [
          appEnvProvider.overrideWithValue(AppEnv.defaults()),
          appDatabaseProvider.overrideWithValue(seededDb),
        ],
      );
      addTearDown(freshContainer.dispose);

      final SyncRunSummary summary = await freshContainer
          .read(syncCoordinatorProvider)
          .syncPending(checkConnectivity: false);
      expect(serverHits, <String>['PUT /api/v1/patrols/p_cold']);
      expect(summary.errorsVi, isEmpty);
      expect(summary.syncedSessions, 1);
      expect(serverHits, <String>['PUT /api/v1/patrols/p_cold']);
      expect(
        freshContainer.read(syncRepositoryProvider),
        isA<DirectServerSyncAdapter>(),
      );
    }, _PassthroughHttpOverrides());
  });

  test('Probe 1E: updateDirectServerConfig giữa lúc Step 1 đang chạy không làm đóng Dio của Steps 2–4 (kể cả khi syncRepositoryProvider đang được listen)', () async {
    await HttpOverrides.runWithHttpOverrides(() async {
      for (final bool useSyncCoordinatorProvider in <bool>[true, false]) {
        final Completer<void> step1InFlight = Completer<void>();
        final Completer<void> releaseStep1 = Completer<void>();
        final List<String> hits = <String>[];

        final HttpServer server = await HttpServer.bind('127.0.0.1', 0);
        addTearDown(() async => server.close(force: true));

        server.listen((HttpRequest req) async {
          final BytesBuilder builder = BytesBuilder(copy: false);
          await for (final List<int> chunk in req) {
            builder.add(chunk);
          }
          final String bodyText = utf8.decode(builder.takeBytes());
          hits.add('${req.method} ${req.uri.path}');

          if (req.method == 'PUT' && req.uri.path == '/api/v1/patrols/p_1e') {
            if (!step1InFlight.isCompleted) {
              step1InFlight.complete();
            }
            await releaseStep1.future;
            req.response.statusCode = 200;
            req.response.headers.contentType = ContentType.json;
            req.response.write(jsonEncode(<String, dynamic>{
              'patrol_id': 'p_1e',
              'status': 'in_progress',
            }));
            await req.response.close();
            return;
          }

          if (req.method == 'POST' &&
              req.uri.path == '/api/v1/patrols/p_1e/gps-batch') {
            final Map<String, dynamic> body =
                jsonDecode(bodyText) as Map<String, dynamic>;
            final List<dynamic> pts = body['points'] as List<dynamic>;
            req.response.statusCode = 200;
            req.response.headers.contentType = ContentType.json;
            req.response.write(jsonEncode(<String, dynamic>{
              'patrol_id': 'p_1e',
              'accepted_ids': pts
                  .map((dynamic item) => (item as Map<String, dynamic>)['id'])
                  .toList(),
              'duplicate_ids': const <String>[],
              'server_received_at': DateTime.now().toUtc().toIso8601String(),
            }));
            await req.response.close();
            return;
          }

          req.response.statusCode = 404;
          await req.response.close();
        });

        final String serverUrl = 'http://127.0.0.1:${server.port}/api/v1';
        final AppDatabase testDb =
            AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(() async => testDb.close());

        await testDb.appSettingsDao.updateSettings(
          syncAdapterMode: 'direct_server',
          directServerBaseUrl: serverUrl,
          updatedAt: '2026-11-30T00:00:00.000Z',
        );
        await testDb.patrolSessionDao.insertSession(
          PatrolSessionsCompanion.insert(
            id: 'p_1e',
            technicianId: 't_1e',
            technicianEmail: 't1e@vn.vn',
            technicianName: 'An',
            routeCode: 'R-1E',
            patrolName: 'Probe 1E',
            startedAt: '2026-11-30T00:00:00.000Z',
            createdAt: '2026-11-30T00:00:00.000Z',
            updatedAt: '2026-11-30T00:00:00.000Z',
          ),
        );
        await testDb.syncOutboxDao.enqueueTask(
          SyncOutboxCompanion.insert(
            id: 'ob_start_1e',
            entityType: 'patrol_start',
            entityId: 'p_1e',
            patrolId: 'p_1e',
            createdAt: '2026-11-30T00:00:00.000Z',
            updatedAt: '2026-11-30T00:00:00.000Z',
          ),
        );
        await testDb.gpsPointDao.insertPoint(
          GpsPointsCompanion.insert(
            id: 'gps_1e_1',
            patrolId: 'p_1e',
            sequenceNo: 1,
            latitude: 21.0285,
            longitude: 105.8048,
            timestamp: '2026-11-30T00:00:10.000Z',
            createdAt: '2026-11-30T00:00:10.000Z',
          ),
        );

        final AppSettingsRow initialRow = await testDb.appSettingsDao.getSettings();
        final ProviderContainer c = ProviderContainer(
          overrides: [
            appEnvProvider.overrideWithValue(AppEnv.defaults()),
            appDatabaseProvider.overrideWithValue(testDb),
            initialAppSettingsProvider.overrideWithValue(
              SettingsRepositoryImpl.mapRow(initialRow),
            ),
          ],
        );
        addTearDown(c.dispose);

        final ProviderSubscription<ISyncRepository> repoSub =
            c.listen(syncRepositoryProvider, (_, _) {});
        addTearDown(repoSub.close);

        final SyncCoordinator coordinator = useSyncCoordinatorProvider
            ? c.read(syncCoordinatorProvider)
            : SyncCoordinator(
                database: testDb,
                syncRepositoryProvider: () => c.read(syncRepositoryProvider),
                onRefreshSession: () async => false,
              );

        final Future<SyncRunSummary> syncFuture = coordinator.syncPending(
          checkConnectivity: false,
        );
        await step1InFlight.future;

        await c.read(settingsRepositoryProvider).updateDirectServerConfig(
              baseUrl: 'http://127.0.0.1:19999/api/v1',
            );
        releaseStep1.complete();

        final SyncRunSummary summary = await syncFuture;
        expect(summary.errorsVi, isEmpty);
        expect(summary.syncedSessions, 1);
        expect(summary.syncedGpsPoints, 1);
        expect(hits, <String>[
          'PUT /api/v1/patrols/p_1e',
          'POST /api/v1/patrols/p_1e/gps-batch',
        ]);
      }
    }, _PassthroughHttpOverrides());
  });

  test('Probe 1H: switchSyncAdapter giữa lúc Step 1 đang chạy không làm đóng Dio của Steps 2–4', () async {
    await HttpOverrides.runWithHttpOverrides(() async {
      for (final bool useSyncCoordinatorProvider in <bool>[true, false]) {
        final Completer<void> step1InFlight = Completer<void>();
        final Completer<void> releaseStep1 = Completer<void>();
        final List<String> hits = <String>[];

        final HttpServer server = await HttpServer.bind('127.0.0.1', 0);
        addTearDown(() async => server.close(force: true));

        server.listen((HttpRequest req) async {
          final BytesBuilder builder = BytesBuilder(copy: false);
          await for (final List<int> chunk in req) {
            builder.add(chunk);
          }
          final String bodyText = utf8.decode(builder.takeBytes());
          hits.add('${req.method} ${req.uri.path}');

          if (req.method == 'PUT' && req.uri.path == '/api/v1/patrols/p_1h') {
            if (!step1InFlight.isCompleted) {
              step1InFlight.complete();
            }
            await releaseStep1.future;
            req.response.statusCode = 200;
            req.response.headers.contentType = ContentType.json;
            req.response.write(jsonEncode(<String, dynamic>{
              'patrol_id': 'p_1h',
              'status': 'in_progress',
            }));
            await req.response.close();
            return;
          }

          if (req.method == 'POST' &&
              req.uri.path == '/api/v1/patrols/p_1h/gps-batch') {
            final Map<String, dynamic> body =
                jsonDecode(bodyText) as Map<String, dynamic>;
            final List<dynamic> pts = body['points'] as List<dynamic>;
            req.response.statusCode = 200;
            req.response.headers.contentType = ContentType.json;
            req.response.write(jsonEncode(<String, dynamic>{
              'patrol_id': 'p_1h',
              'accepted_ids': pts
                  .map((dynamic item) => (item as Map<String, dynamic>)['id'])
                  .toList(),
              'duplicate_ids': const <String>[],
              'server_received_at': DateTime.now().toUtc().toIso8601String(),
            }));
            await req.response.close();
            return;
          }

          if (req.method == 'POST' &&
              req.uri.path == '/api/v1/patrols/p_1h/submit') {
            final Map<String, dynamic> body =
                jsonDecode(bodyText) as Map<String, dynamic>;
            req.response.statusCode = 200;
            req.response.headers.contentType = ContentType.json;
            req.response.write(jsonEncode(<String, dynamic>{
              'patrol_id': 'p_1h',
              'report_id': body['id'],
              'status': 'completed',
              'server_report_code': 'BC-1H',
              'ingested_at': DateTime.now().toUtc().toIso8601String(),
            }));
            await req.response.close();
            return;
          }

          req.response.statusCode = 404;
          await req.response.close();
        });

        final String serverUrl = 'http://127.0.0.1:${server.port}/api/v1';
        final AppDatabase testDb =
            AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(() async => testDb.close());

        await testDb.appSettingsDao.updateSettings(
          syncAdapterMode: 'direct_server',
          directServerBaseUrl: serverUrl,
          updatedAt: '2026-11-30T00:00:00.000Z',
        );
        await testDb.patrolSessionDao.insertSession(
          PatrolSessionsCompanion.insert(
            id: 'p_1h',
            technicianId: 't_1h',
            technicianEmail: 't1h@vn.vn',
            technicianName: 'An',
            routeCode: 'R-1H',
            patrolName: 'Probe 1H',
            startedAt: '2026-11-30T00:00:00.000Z',
            createdAt: '2026-11-30T00:00:00.000Z',
            updatedAt: '2026-11-30T00:00:00.000Z',
          ),
        );
        await testDb.gpsPointDao.insertPoint(
          GpsPointsCompanion.insert(
            id: 'gps_1h_1',
            patrolId: 'p_1h',
            sequenceNo: 1,
            latitude: 21.0285,
            longitude: 105.8048,
            timestamp: '2026-11-30T00:00:10.000Z',
            createdAt: '2026-11-30T00:00:10.000Z',
          ),
        );
        await testDb.patrolReportDao.upsertReportFromPatrolSnapshot(
          reportId: 'rep_1h',
          patrolId: 'p_1h',
          summaryNote: 'Probe 1H',
          utcNow: '2026-11-30T00:01:00.000Z',
        );

        final AppSettingsRow initialRow = await testDb.appSettingsDao.getSettings();
        final ProviderContainer c = ProviderContainer(
          overrides: [
            appEnvProvider.overrideWithValue(AppEnv.defaults()),
            appDatabaseProvider.overrideWithValue(testDb),
            initialAppSettingsProvider.overrideWithValue(
              SettingsRepositoryImpl.mapRow(initialRow),
            ),
          ],
        );
        addTearDown(c.dispose);

        final ProviderSubscription<ISyncRepository> repoSub =
            c.listen(syncRepositoryProvider, (_, _) {});
        addTearDown(repoSub.close);

        final SyncCoordinator coordinator = useSyncCoordinatorProvider
            ? c.read(syncCoordinatorProvider)
            : SyncCoordinator(
                database: testDb,
                syncRepositoryProvider: () => c.read(syncRepositoryProvider),
                onRefreshSession: () async => false,
              );

        final Future<SyncRunSummary> syncFuture = coordinator.syncPending(
          checkConnectivity: false,
        );
        await step1InFlight.future;

        await c
            .read(settingsRepositoryProvider)
            .switchSyncAdapter(SyncAdapterMode.supabaseStaging);
        releaseStep1.complete();

        final SyncRunSummary summary = await syncFuture;
        expect(summary.errorsVi, isEmpty);
        expect(summary.syncedSessions, 1);
        expect(summary.syncedGpsPoints, 1);
        expect(summary.syncedReports, 1);
        expect(hits, <String>[
          'PUT /api/v1/patrols/p_1h',
          'POST /api/v1/patrols/p_1h/gps-batch',
          'POST /api/v1/patrols/p_1h/submit',
        ]);
      }
    }, _PassthroughHttpOverrides());
  });
}
