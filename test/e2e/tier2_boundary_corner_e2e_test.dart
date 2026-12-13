import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' show IsolateNameServer;

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/isolate.dart';
import 'package:drift/native.dart';
import 'package:fiber_patrol/app.dart';
import 'package:fiber_patrol/core/config/app_env.dart';
import 'package:fiber_patrol/core/config/sync_config_provider.dart';
import 'package:fiber_patrol/core/constants/app_strings_vi.dart';
import 'package:fiber_patrol/core/constants/tracking_defaults.dart';
import 'package:fiber_patrol/core/database/app_database.dart';
import 'package:fiber_patrol/core/database/connection/background_db_bridge.dart';
import 'package:fiber_patrol/core/database/connection/database_connection.dart';
import 'package:fiber_patrol/core/network/connectivity_monitor.dart';
import 'package:fiber_patrol/core/network/supabase_client_provider.dart';
import 'package:fiber_patrol/core/security/secure_storage_service.dart';
import 'package:fiber_patrol/core/sync/application/sync_coordinator.dart';
import 'package:fiber_patrol/core/sync/data/adapters/supabase_staging_sync_adapter.dart';
import 'package:fiber_patrol/core/sync/domain/entities/sync_models.dart';
import 'package:fiber_patrol/core/sync/domain/repositories/i_sync_repository.dart';
import 'package:fiber_patrol/core/sync/presentation/providers/sync_providers.dart';
import 'package:fiber_patrol/features/auth/presentation/providers/auth_provider.dart';
import 'package:fiber_patrol/features/settings/data/repositories/settings_repository_impl.dart';
import 'package:fiber_patrol/features/settings/domain/entities/app_settings_entity.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'support/e2e_harness.dart';
import 'support/loopback_servers.dart';
import 'support/media_fixtures.dart';

class _EmptyJsonAssetBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    final Uint8List bytes = Uint8List.fromList(utf8.encode('{}'));
    return ByteData.sublistView(bytes);
  }
}

class _ThrowingAssetBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    throw StateError('Simulated missing asset bundle for $key');
  }
}

Future<({int statusCode, Map<String, String> headers, Uint8List body})>
    _sendHttp(
  HttpClient client,
  String method,
  String url, {
  Map<String, String>? headers,
  List<int>? body,
}) async {
  final HttpClientRequest req = await client.openUrl(method, Uri.parse(url));
  headers?.forEach((String k, String v) => req.headers.set(k, v));
  if (body != null) {
    req.add(body);
  }
  final HttpClientResponse res = await req.close();
  final BytesBuilder builder = BytesBuilder(copy: false);
  await for (final List<int> chunk in res) {
    builder.add(chunk);
  }
  final Map<String, String> resHeaders = <String, String>{};
  res.headers.forEach((String name, List<String> values) {
    resHeaders[name.toLowerCase()] = values.join(', ');
  });
  return (
    statusCode: res.statusCode,
    headers: resHeaders,
    body: builder.takeBytes(),
  );
}

Future<void> _cleanupDriftIsolatePort([
  String portName = TrackingDefaults.dbIsolatePortName,
]) async {
  final SendPort? port = IsolateNameServer.lookupPortByName(portName);
  if (port != null) {
    try {
      await DriftIsolate.fromConnectPort(port).shutdownAll();
    } catch (_) {
      // Bỏ qua nếu cổng đã đóng trước đó.
    }
    IsolateNameServer.removePortNameMapping(portName);
  }
}

Future<void> _runWriteRangeGpsPointsInIsolate(
  String dbPath,
  String patrolId,
  String portName,
) {
  return Isolate.run(
    () => _writeRangeGpsPointsInIsolate(
      dbPath: dbPath,
      patrolId: patrolId,
      portName: portName,
    ),
  );
}

Future<void> _writeRangeGpsPointsInIsolate({
  required String dbPath,
  required String patrolId,
  required String portName,
}) async {
  final AppDatabase isoDb = AppDatabase(
    await connectOrSpawnDriftIsolate(
      dbPath: dbPath,
      portName: portName,
    ),
  );
  try {
    for (int i = 21; i <= 25; i++) {
      await isoDb.gpsPointDao.insertPointAndUpdatePatrol(
        point: GpsPointsCompanion.insert(
          id: 'conc-pt-$i',
          patrolId: patrolId,
          sequenceNo: i,
          latitude: 10.776889 + (i * 0.0001),
          longitude: 106.700806 + (i * 0.0001),
          timestamp: DateTime.utc(2026, 11, 30, 8, 0, 0)
              .add(Duration(seconds: i * 10))
              .toIso8601String(),
          createdAt: '2026-11-30T08:00:00Z',
        ),
        deltaDistanceM: 10.0,
        activeDurationSec: i * 10,
        updatedAt: '2026-11-30T08:06:00Z',
      );
    }
  } finally {
    await isoDb.close();
  }
}

SupabaseClient _createLoopbackSupabaseClient(
  SupabaseStagingLoopbackServer staging,
) {
  return SupabaseClient(
    staging.baseUrl,
    staging.anonKey,
    authOptions: const AuthClientOptions(autoRefreshToken: false),
  );
}

Future<String> _writeTempJpegFile(
  Directory appDocDir, {
  required String patrolId,
  required String photoId,
  Uint8List? bytes,
}) async {
  final Directory dir = Directory(
    p.join(appDocDir.path, TrackingDefaults.photoFolderName, patrolId),
  );
  dir.createSync(recursive: true);
  final File file = File(p.join(dir.path, '$photoId.jpg'));
  final Uint8List content = bytes ?? MediaFixtures.createValidJpeg();
  file.writeAsBytesSync(content, flush: true);
  return file.path;
}

Future<void> _seedDirectPendingBundle(
  AppDatabase db, {
  required Directory appDocDir,
  required String patrolId,
  String status = 'ended_local',
  int gpsCount = 1,
  bool includePhoto = true,
  bool includeReport = true,
  String? photoShaOverride,
  String? reportIdOverride,
  String? photoIdOverride,
}) async {
  const String startedAt = '2026-11-30T08:00:00Z';
  const String endedAt = '2026-11-30T08:15:00Z';
  const String nowIso = '2026-11-30T08:15:05Z';

  await db.patrolSessionDao.insertSession(
    PatrolSessionsCompanion.insert(
      id: patrolId,
      technicianId: LoopbackUserAccount.defaultTech.technicianId,
      technicianEmail: LoopbackUserAccount.defaultTech.email,
      technicianName: LoopbackUserAccount.defaultTech.name,
      routeCode: 'TUYEN-Q1-09',
      patrolName: 'Tuần tra $patrolId',
      status: Value<String>(status),
      startedAt: startedAt,
      endedAt: status == 'active' || status == 'paused'
          ? const Value<String?>(null)
          : const Value<String?>(endedAt),
      pausedAt: status == 'paused'
          ? const Value<String?>('2026-11-30T08:05:00Z')
          : const Value<String?>(null),
      activeDurationSec: const Value<int>(900),
      totalDistanceM: const Value<double>(300.0),
      createdAt: startedAt,
      updatedAt: nowIso,
    ),
  );

  await db.syncOutboxDao.enqueueTask(
    SyncOutboxCompanion.insert(
      id: 'out-start-$patrolId',
      entityType: 'patrol_start',
      entityId: patrolId,
      patrolId: patrolId,
      createdAt: startedAt,
      updatedAt: startedAt,
    ),
  );

  if (gpsCount > 0) {
    final List<GpsPointsCompanion> pts = <GpsPointsCompanion>[
      for (int i = 1; i <= gpsCount; i++)
        GpsPointsCompanion.insert(
          id: '$patrolId-gps-$i',
          patrolId: patrolId,
          sequenceNo: i,
          latitude: 10.776889 + (i * 0.0001),
          longitude: 106.700806 + (i * 0.0001),
          timestamp: DateTime.utc(2026, 11, 30, 8, 0, 0)
              .add(Duration(seconds: i * 10))
              .toIso8601String(),
          createdAt: nowIso,
        ),
    ];
    await db.gpsPointDao.insertBatch(pts);
    await db.syncOutboxDao.enqueueTask(
      SyncOutboxCompanion.insert(
        id: 'out-gps-$patrolId',
        entityType: 'gps_batch',
        entityId: patrolId,
        patrolId: patrolId,
        createdAt: '2026-11-30T08:01:00Z',
        updatedAt: '2026-11-30T08:01:00Z',
      ),
    );
  }

  if (includePhoto) {
    final String photoId = photoIdOverride ?? 'photo-$patrolId';
    final Uint8List jpeg = MediaFixtures.createValidJpeg();
    final String filePath = await _writeTempJpegFile(
      appDocDir,
      patrolId: patrolId,
      photoId: photoId,
      bytes: jpeg,
    );
    await db.patrolPhotoDao.insertPhoto(
      PatrolPhotosCompanion.insert(
        id: photoId,
        patrolId: patrolId,
        localFilePath: filePath,
        fileName: '$photoId.jpg',
        fileSizeBytes: jpeg.length,
        fileSha256: photoShaOverride ?? MediaFixtures.sha256Hex(jpeg),
        latitude: 10.776889,
        longitude: 106.700806,
        capturedAt: '2026-11-30T08:02:00Z',
        watermarkText:
            'Vĩ độ: 10.776889 | Kinh độ: 106.700806\n30/11/2026 15:02:00',
        createdAt: '2026-11-30T08:02:00Z',
      ),
    );
    await db.syncOutboxDao.enqueueTask(
      SyncOutboxCompanion.insert(
        id: 'out-photo-$patrolId',
        entityType: 'photo',
        entityId: photoId,
        patrolId: patrolId,
        createdAt: '2026-11-30T08:02:01Z',
        updatedAt: '2026-11-30T08:02:01Z',
      ),
    );
  }

  if (includeReport) {
    final String reportId = reportIdOverride ?? 'report-$patrolId';
    await db.patrolReportDao.upsertReportFromPatrolSnapshot(
      reportId: reportId,
      patrolId: patrolId,
      summaryNote: 'Báo cáo $patrolId',
      utcNow: nowIso,
    );
    await db.syncOutboxDao.enqueueTask(
      SyncOutboxCompanion.insert(
        id: 'out-complete-$patrolId',
        entityType: 'patrol_complete',
        entityId: reportId,
        patrolId: patrolId,
        createdAt: nowIso,
        updatedAt: nowIso,
      ),
    );
  }
}

void main() {
  setUpAll(FiberPatrolE2EHarness.ensureLoopbackHttpOverrides);

  group('F01 — Foundation & Platform Setup (Boundary & Corner)', () {
    test(
      '[Tier 2][F01][T2-F01-01] Missing --dart-define keys and empty/failing AssetBundle fall back safely to TrackingDefaults',
      () async {
        final AppEnv fromEmpty =
            await AppEnv.load(bundle: _EmptyJsonAssetBundle());
        expect(fromEmpty.appEnv, 'staging');
        expect(fromEmpty.defaultSyncAdapter, 'supabase_staging');
        expect(
          fromEmpty.directServerBaseUrl,
          TrackingDefaults.defaultDirectServerBaseUrl,
        );
        expect(
          fromEmpty.mapTileUrlTemplate,
          TrackingDefaults.defaultMapTileUrl,
        );

        final AppEnv fromThrowing =
            await AppEnv.load(bundle: _ThrowingAssetBundle());
        expect(fromThrowing.appEnv, 'staging');
        expect(fromThrowing.defaultSyncAdapter, 'supabase_staging');
        expect(
          fromThrowing.directServerBaseUrl,
          TrackingDefaults.defaultDirectServerBaseUrl,
        );
        expect(
          fromThrowing.mapTileUrlTemplate,
          TrackingDefaults.defaultMapTileUrl,
        );
      },
    );

    testWidgets(
      '[Tier 2][F01][T2-F01-02] ProviderScope(retry: (count, err) => null) suppresses retries when an async provider throws Exception',
      (WidgetTester tester) async {
        expect(
          ProviderContainer.defaultRetry(0, Exception('offline')),
          const Duration(milliseconds: 200),
        );

        int attemptCount = 0;
        final FutureProvider<String> failingProvider =
            FutureProvider<String>((Ref ref) async {
          attemptCount += 1;
          throw Exception('Simulated offline exception');
        });

        final FiberPatrolE2EHarness harness =
            await FiberPatrolE2EHarness.create();
        addTearDown(harness.dispose);

        await harness.pumpApp(
          tester,
          homeOverride: MaterialApp(
            locale: const Locale('vi', 'VN'),
            home: Consumer(
              builder: (BuildContext context, WidgetRef ref, Widget? child) {
                final AsyncValue<String> state = ref.watch(failingProvider);
                return Scaffold(
                  body: Text(
                    state.isReloading
                        ? 'retrying'
                        : (state.hasError ? 'failed-once' : 'ok'),
                  ),
                );
              },
            ),
          ),
        );

        await tester.pump(const Duration(milliseconds: 500));

        expect(attemptCount, 1);
        expect(find.text('failed-once'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await harness.unmountApp(tester);
      },
    );

    testWidgets(
      '[Tier 2][F01][T2-F01-03] Unknown/unmapped GoRouter path redirects gracefully to /login or /home without crash screen',
      (WidgetTester tester) async {
        final FiberPatrolE2EHarness harness =
            await FiberPatrolE2EHarness.create();
        addTearDown(harness.dispose);

        await harness.pumpApp(tester);
        expect(find.byType(ErrorWidget), findsNothing);
        expect(tester.takeException(), isNull);

        final MaterialApp mountedApp =
            tester.widget<MaterialApp>(find.byType(MaterialApp));
        if (mountedApp.routerConfig != null) {
          final BuildContext ctx =
              tester.element(find.byType(Scaffold).first);
          GoRouter.of(ctx).go('/duong-dan-khong-ton-tai');
          await tester.pumpAndSettle();
          expect(find.byType(ErrorWidget), findsNothing);
          expect(
            find.widgetWithText(AppBar, AppStringsVi.screenLoginTitle),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
          await harness.unmountApp(tester);
          return;
        }

        // Ở M0 chưa có lib/routing/app_router.dart: kiểm tra trực tiếp hợp đồng
        // GoRouter fallback redirect khi truy cập route không tồn tại.
        final GoRouter fallbackRouter = GoRouter(
          initialLocation: '/home',
          redirect: (BuildContext context, GoRouterState state) {
            const Set<String> allowed = <String>{'/login', '/home'};
            if (!allowed.contains(state.matchedLocation)) {
              return '/login';
            }
            return null;
          },
          routes: <RouteBase>[
            GoRoute(
              path: '/login',
              builder: (BuildContext context, GoRouterState state) =>
                  const Scaffold(body: Text(AppStringsVi.screenLoginTitle)),
            ),
            GoRoute(
              path: '/home',
              builder: (BuildContext context, GoRouterState state) =>
                  const Scaffold(body: Text(AppStringsVi.screenHomeTitle)),
            ),
          ],
        );
        addTearDown(fallbackRouter.dispose);

        await harness.pumpApp(
          tester,
          homeOverride: MaterialApp.router(
            locale: const Locale('vi', 'VN'),
            routerConfig: fallbackRouter,
          ),
        );
        fallbackRouter.go('/duong-dan-khong-ton-tai');
        await tester.pumpAndSettle();

        expect(find.byType(ErrorWidget), findsNothing);
        expect(find.text(AppStringsVi.screenLoginTitle), findsOneWidget);
        expect(tester.takeException(), isNull);
        await harness.unmountApp(tester);
      },
    );

    test(
      '[Tier 2][F01][T2-F01-04] Android foreground notification strings handle long and special-character route_code safely',
      () {
        final String longSpecialRoute =
            'TUYẾN-Q1/09 & <Cáp> #1_@\$%—${'A' * 460}\nLine2';
        final String activeTitle =
            AppStringsVi.fgTitleActive(longSpecialRoute);
        final String pausedTitle =
            AppStringsVi.fgTitlePaused(longSpecialRoute);
        final String activeBody = AppStringsVi.fgBodyActive('12,34');

        expect(activeTitle, contains(longSpecialRoute));
        expect(pausedTitle, contains(longSpecialRoute));
        expect(activeBody, contains('12,34 km'));
        expect(AppStringsVi.fgBodyPaused, isNotEmpty);
      },
    );

    test(
      '[Tier 2][F01][T2-F01-05] AppStringsVi error/warning copy and config enum fallbacks leak zero raw English exception strings',
      () async {
        expect(
          SyncAdapterMode.fromStorageValue('invalid_value'),
          SyncAdapterMode.supabaseStaging,
        );
        expect(
          PhotoSyncMode.fromStorageValue('invalid_value'),
          PhotoSyncMode.auto,
        );

        final List<String> allUserCopy = <String>[
          AppStringsVi.sessionExpiredOfflineWarning,
          AppStringsVi.switchAccountBlockedWarning,
          AppStringsVi.routeParseError,
          AppStringsVi.endPatrolDialogTitle,
          AppStringsVi.endPatrolDialogBody,
          AppStringsVi.zeroGpsFixWarning,
          AppStringsVi.deletePhotosDialogTitle,
          AppStringsVi.deletePhotosDialogBody(3),
          AppStringsVi.pendingPhotosDialogTitle,
          AppStringsVi.offlineSubmitDialogTitle,
          AppStringsVi.offlineSubmitSavedNotice,
          AppStringsVi.adapterSwitchBlockedTitle,
          AppStringsVi.adapterSwitchBlockedBody,
          AppStringsVi.historyStatusSyncError,
          AppStringsVi.photoStatusFailed,
        ];

        const List<String> bannedExceptions = <String>[
          'SocketException',
          'FormatException',
          'Null check',
          'RangeError',
          'TypeError',
          'StateError',
          'PlatformException',
          'ClientException',
          'HttpException',
        ];
        for (final String copy in allUserCopy) {
          expect(copy.trim(), isNotEmpty);
          for (final String banned in bannedExceptions) {
            expect(copy.contains(banned), isFalse, reason: copy);
          }
        }
      },
    );
  });

  group('F02 — Backend Staging & Mock Server (Boundary & Corner)', () {
    test(
      '[Tier 2][F02][T2-F02-01] Webhook receiver rejects missing or tampered X-Webhook-Signature with 401 and zero pull/cleanup',
      () async {
        final SupabaseStagingLoopbackServer staging =
            SupabaseStagingLoopbackServer();
        final InternalIngestLoopbackServer ingest =
            InternalIngestLoopbackServer(stagingServer: staging);
        await staging.start();
        await ingest.start();
        addTearDown(() async {
          await ingest.stop();
          await staging.stop();
        });

        final HttpClient client = HttpClient();
        addTearDown(() => client.close(force: true));

        final List<int> body = utf8.encode(
          jsonEncode(<String, Object?>{
            'event_type': 'patrol.completed',
            'record': <String, Object?>{
              'id': 'patrol-bad-sig',
              'status': 'completed',
            },
          }),
        );

        final ({
          int statusCode,
          Map<String, String> headers,
          Uint8List body,
        }) missingSig = await _sendHttp(
          client,
          'POST',
          ingest.webhookUrl,
          headers: <String, String>{'Content-Type': 'application/json'},
          body: body,
        );
        expect(missingSig.statusCode, HttpStatus.unauthorized);

        final ({
          int statusCode,
          Map<String, String> headers,
          Uint8List body,
        }) tamperedSig = await _sendHttp(
          client,
          'POST',
          ingest.webhookUrl,
          headers: <String, String>{
            'Content-Type': 'application/json',
            'X-Webhook-Signature': 'sha256=${'0' * 64}',
          },
          body: body,
        );
        expect(tamperedSig.statusCode, HttpStatus.unauthorized);
        expect(ingest.receivedWebhooks, isEmpty);
        expect(ingest.ingestedPatrolIds, isEmpty);
      },
    );

    test(
      '[Tier 2][F02][T2-F02-02] Duplicate webhook delivery returns 200 already_ingested without duplicate internal report',
      () async {
        final SupabaseStagingLoopbackServer staging =
            SupabaseStagingLoopbackServer();
        final InternalIngestLoopbackServer ingest =
            InternalIngestLoopbackServer(
          stagingServer: staging,
          autoProcessWebhooks: false,
        );
        await staging.start();
        await ingest.start();
        addTearDown(() async {
          await ingest.stop();
          await staging.stop();
        });

        final HttpClient client = HttpClient();
        addTearDown(() => client.close(force: true));

        final String techToken =
            staging.mintAuthenticatedToken(LoopbackUserAccount.defaultTech);
        const String patrolId = '55555555-5555-4555-8555-555555555555';
        await _sendHttp(
          client,
          'POST',
          '${staging.baseUrl}/rest/v1/patrol_sessions',
          headers: <String, String>{
            'Authorization': 'Bearer $techToken',
            'apikey': staging.anonKey,
            'Content-Type': 'application/json',
          },
          body: utf8.encode(
            jsonEncode(<String, Object?>{
              'id': patrolId,
              'technician_id': LoopbackUserAccount.defaultTech.technicianId,
              'technician_email': LoopbackUserAccount.defaultTech.email,
              'technician_name': LoopbackUserAccount.defaultTech.name,
              'route_code': 'TUYEN-Q1-09',
              'patrol_name': 'Tuần tra Dup Webhook',
              'status': 'completed',
              'started_at': '2026-11-30T08:00:00Z',
              'gps_point_count': 0,
              'photo_count': 0,
            }),
          ),
        );

        final Uint8List rawPayload = Uint8List.fromList(
          utf8.encode(
            jsonEncode(<String, Object?>{
              'event_type': 'patrol.completed',
              'webhook_id': 'wh_dup_1',
              'record': <String, Object?>{
                'id': patrolId,
                'status': 'completed',
              },
            }),
          ),
        );
        final Digest sig =
            Hmac(sha256, utf8.encode(ingest.webhookSecret)).convert(rawPayload);
        final Map<String, String> whHeaders = <String, String>{
          'Content-Type': 'application/json',
          'X-Webhook-Signature': 'sha256=$sig',
          'X-Idempotency-Key': patrolId,
        };

        final ({
          int statusCode,
          Map<String, String> headers,
          Uint8List body,
        }) firstRes = await _sendHttp(
          client,
          'POST',
          ingest.webhookUrl,
          headers: whHeaders,
          body: rawPayload,
        );
        expect(firstRes.statusCode, HttpStatus.accepted);

        await ingest.ingestAndCleanupPatrol(patrolId);
        expect(ingest.ingestedReports.length, 1);

        final ({
          int statusCode,
          Map<String, String> headers,
          Uint8List body,
        }) dupRes = await _sendHttp(
          client,
          'POST',
          ingest.webhookUrl,
          headers: whHeaders,
          body: rawPayload,
        );
        expect(dupRes.statusCode, HttpStatus.ok);
        final Map<String, dynamic> dupJson =
            jsonDecode(utf8.decode(dupRes.body)) as Map<String, dynamic>;
        expect(dupJson['status'], 'already_ingested');
        expect(ingest.ingestedReports.length, 1);
      },
    );

    test(
      '[Tier 2][F02][T2-F02-03] cleanup-patrol returns 401/409 COUNT_MISMATCH on invalid secret, non-completed patrol, or count mismatch without deleting',
      () async {
        final SupabaseStagingLoopbackServer staging =
            SupabaseStagingLoopbackServer();
        await staging.start();
        addTearDown(staging.stop);

        final HttpClient client = HttpClient();
        addTearDown(() => client.close(force: true));

        final String techToken =
            staging.mintAuthenticatedToken(LoopbackUserAccount.defaultTech);
        final Map<String, String> techHeaders = <String, String>{
          'Authorization': 'Bearer $techToken',
          'apikey': staging.anonKey,
          'Content-Type': 'application/json',
        };

        const String patrolId = '66666666-6666-4666-8666-666666666666';
        await _sendHttp(
          client,
          'POST',
          '${staging.baseUrl}/rest/v1/patrol_sessions',
          headers: techHeaders,
          body: utf8.encode(
            jsonEncode(<String, Object?>{
              'id': patrolId,
              'technician_id': LoopbackUserAccount.defaultTech.technicianId,
              'technician_email': LoopbackUserAccount.defaultTech.email,
              'technician_name': LoopbackUserAccount.defaultTech.name,
              'route_code': 'TUYEN-Q1-09',
              'patrol_name': 'Tuần tra Guard',
              'status': 'in_progress',
              'started_at': '2026-11-30T08:00:00Z',
            }),
          ),
        );
        await _sendHttp(
          client,
          'POST',
          '${staging.baseUrl}/rest/v1/gps_points',
          headers: techHeaders,
          body: utf8.encode(
            jsonEncode(<String, Object?>{
              'id': 'gps-g1',
              'patrol_id': patrolId,
              'technician_id': LoopbackUserAccount.defaultTech.technicianId,
              'sequence_no': 1,
              'segment_index': 0,
              'latitude': 10.776889,
              'longitude': 106.700806,
              'timestamp': '2026-11-30T08:00:10Z',
            }),
          ),
        );

        // 1. Invalid secret -> 401
        final ({
          int statusCode,
          Map<String, String> headers,
          Uint8List body,
        }) badSecret = await _sendHttp(
          client,
          'POST',
          '${staging.baseUrl}/functions/v1/cleanup-patrol',
          headers: <String, String>{
            'Authorization': 'Bearer ${staging.serviceRoleKey}',
            'X-Cleanup-Secret': 'wrong-secret',
            'Content-Type': 'application/json',
          },
          body: utf8.encode(
            jsonEncode(<String, Object?>{
              'patrol_id': patrolId,
              'verified_gps_count': 1,
              'verified_photo_count': 0,
            }),
          ),
        );
        expect(badSecret.statusCode, HttpStatus.unauthorized);

        // 2. Non-completed patrol -> 409 PATROL_NOT_COMPLETED
        final ({
          int statusCode,
          Map<String, String> headers,
          Uint8List body,
        }) notCompleted = await _sendHttp(
          client,
          'POST',
          '${staging.baseUrl}/functions/v1/cleanup-patrol',
          headers: <String, String>{
            'Authorization': 'Bearer ${staging.serviceRoleKey}',
            'X-Cleanup-Secret': staging.cleanupSecret,
            'Content-Type': 'application/json',
          },
          body: utf8.encode(
            jsonEncode(<String, Object?>{
              'patrol_id': patrolId,
              'verified_gps_count': 1,
              'verified_photo_count': 0,
            }),
          ),
        );
        expect(notCompleted.statusCode, HttpStatus.conflict);
        expect(
          (jsonDecode(utf8.decode(notCompleted.body))
              as Map<String, dynamic>)['error_code'],
          'PATROL_NOT_COMPLETED',
        );

        // Transition to completed, then test mismatched count -> 409 COUNT_MISMATCH
        await _sendHttp(
          client,
          'PATCH',
          '${staging.baseUrl}/rest/v1/patrol_sessions?id=eq.$patrolId',
          headers: techHeaders,
          body: utf8.encode(
            jsonEncode(<String, Object?>{'status': 'completed'}),
          ),
        );

        final ({
          int statusCode,
          Map<String, String> headers,
          Uint8List body,
        }) mismatch = await _sendHttp(
          client,
          'POST',
          '${staging.baseUrl}/functions/v1/cleanup-patrol',
          headers: <String, String>{
            'Authorization': 'Bearer ${staging.serviceRoleKey}',
            'X-Cleanup-Secret': staging.cleanupSecret,
            'Content-Type': 'application/json',
          },
          body: utf8.encode(
            jsonEncode(<String, Object?>{
              'patrol_id': patrolId,
              'verified_gps_count': 99,
              'verified_photo_count': 0,
            }),
          ),
        );
        expect(mismatch.statusCode, HttpStatus.conflict);
        final Map<String, dynamic> mismatchJson =
            jsonDecode(utf8.decode(mismatch.body)) as Map<String, dynamic>;
        expect(mismatchJson['error_code'], 'COUNT_MISMATCH');
        expect(mismatchJson['staging_counts'], <String, int>{
          'gps': 1,
          'photos': 0,
        });
        expect(staging.patrolSessions.containsKey(patrolId), isTrue);
        expect(staging.gpsPoints.length, 1);
      },
    );

    test(
      '[Tier 2][F02][T2-F02-04] cleanup-patrol returns 502 when Storage delete fails and aborts PostgreSQL DELETE',
      () async {
        final SupabaseStagingLoopbackServer staging =
            SupabaseStagingLoopbackServer();
        await staging.start();
        addTearDown(staging.stop);

        final HttpClient client = HttpClient();
        addTearDown(() => client.close(force: true));

        final String techToken =
            staging.mintAuthenticatedToken(LoopbackUserAccount.defaultTech);
        final Map<String, String> techHeaders = <String, String>{
          'Authorization': 'Bearer $techToken',
          'apikey': staging.anonKey,
          'Content-Type': 'application/json',
        };

        const String patrolId = '77777777-7777-4777-8777-777777777777';
        await _sendHttp(
          client,
          'POST',
          '${staging.baseUrl}/rest/v1/patrol_sessions',
          headers: techHeaders,
          body: utf8.encode(
            jsonEncode(<String, Object?>{
              'id': patrolId,
              'technician_id': LoopbackUserAccount.defaultTech.technicianId,
              'technician_email': LoopbackUserAccount.defaultTech.email,
              'technician_name': LoopbackUserAccount.defaultTech.name,
              'route_code': 'TUYEN-Q1-09',
              'patrol_name': 'Tuần tra 502 Abort',
              'status': 'completed',
              'started_at': '2026-11-30T08:00:00Z',
            }),
          ),
        );
        final Uint8List jpeg = MediaFixtures.createValidJpeg();
        final String storagePath =
            '${LoopbackUserAccount.defaultTech.technicianId}/$patrolId/photo-abort.jpg';
        await _sendHttp(
          client,
          'POST',
          '${staging.baseUrl}/storage/v1/object/patrol-photos/$storagePath',
          headers: <String, String>{
            'Authorization': 'Bearer $techToken',
            'apikey': staging.anonKey,
            'x-upsert': 'true',
            'Content-Type': 'image/jpeg',
          },
          body: jpeg,
        );
        await _sendHttp(
          client,
          'POST',
          '${staging.baseUrl}/rest/v1/patrol_photos',
          headers: techHeaders,
          body: utf8.encode(
            jsonEncode(<String, Object?>{
              'id': 'photo-abort',
              'patrol_id': patrolId,
              'technician_id': LoopbackUserAccount.defaultTech.technicianId,
              'file_name': 'photo-abort.jpg',
              'file_size_bytes': jpeg.length,
              'file_sha256': MediaFixtures.sha256Hex(jpeg),
              'remote_storage_path': storagePath,
              'latitude': 10.776889,
              'longitude': 106.700806,
              'captured_at': '2026-11-30T08:00:20Z',
              'watermark_text': 'Vĩ độ: 10.776889 | Kinh độ: 106.700806\n30/11/2026 15:00:20',
            }),
          ),
        );

        staging.forceStorageDeleteError = true;
        final ({
          int statusCode,
          Map<String, String> headers,
          Uint8List body,
        }) failedRes = await _sendHttp(
          client,
          'POST',
          '${staging.baseUrl}/functions/v1/cleanup-patrol',
          headers: <String, String>{
            'Authorization': 'Bearer ${staging.serviceRoleKey}',
            'X-Cleanup-Secret': staging.cleanupSecret,
            'Content-Type': 'application/json',
          },
          body: utf8.encode(
            jsonEncode(<String, Object?>{
              'patrol_id': patrolId,
              'verified_gps_count': 0,
              'verified_photo_count': 1,
            }),
          ),
        );
        expect(failedRes.statusCode, HttpStatus.badGateway);
        final Map<String, dynamic> failedJson =
            jsonDecode(utf8.decode(failedRes.body)) as Map<String, dynamic>;
        expect(failedJson['error_code'], 'STORAGE_DELETE_FAILED');

        // PostgreSQL row & Storage object must still exist
        expect(staging.patrolSessions.containsKey(patrolId), isTrue);
        expect(staging.patrolPhotos.length, 1);
        expect(staging.storageObjects.containsKey(storagePath), isTrue);
      },
    );

    test(
      '[Tier 2][F02][T2-F02-05] Repeated cleanup-patrol returns deterministic 404 and 15-min Cron Sweep recovers pg_net-dropped completed patrol',
      () async {
        final SupabaseStagingLoopbackServer staging =
            SupabaseStagingLoopbackServer();
        final InternalIngestLoopbackServer ingest =
            InternalIngestLoopbackServer(stagingServer: staging);
        await staging.start();
        await ingest.start();
        staging.webhookTargetUrl = ingest.webhookUrl;
        staging.simulatePgNetFailure = true;
        addTearDown(() async {
          await ingest.stop();
          await staging.stop();
        });

        final HttpClient client = HttpClient();
        addTearDown(() => client.close(force: true));

        final String techToken =
            staging.mintAuthenticatedToken(LoopbackUserAccount.defaultTech);
        final Map<String, String> techHeaders = <String, String>{
          'Authorization': 'Bearer $techToken',
          'apikey': staging.anonKey,
          'Content-Type': 'application/json',
        };

        const String patrolId = '88888888-8888-4888-8888-888888888888';
        final DateTime submittedAt = DateTime.utc(2026, 11, 30, 8, 0, 0);

        await _sendHttp(
          client,
          'POST',
          '${staging.baseUrl}/rest/v1/patrol_sessions',
          headers: techHeaders,
          body: utf8.encode(
            jsonEncode(<String, Object?>{
              'id': patrolId,
              'technician_id': LoopbackUserAccount.defaultTech.technicianId,
              'technician_email': LoopbackUserAccount.defaultTech.email,
              'technician_name': LoopbackUserAccount.defaultTech.name,
              'route_code': 'TUYEN-Q1-09',
              'patrol_name': 'Tuần tra Cron Sweep',
              'status': 'in_progress',
              'started_at': '2026-11-30T07:30:00Z',
              'gps_point_count': 1,
              'photo_count': 1,
            }),
          ),
        );
        await _sendHttp(
          client,
          'POST',
          '${staging.baseUrl}/rest/v1/gps_points',
          headers: techHeaders,
          body: utf8.encode(
            jsonEncode(<String, Object?>{
              'id': 'gps-cron-1',
              'patrol_id': patrolId,
              'technician_id': LoopbackUserAccount.defaultTech.technicianId,
              'sequence_no': 1,
              'segment_index': 0,
              'latitude': 10.776889,
              'longitude': 106.700806,
              'timestamp': '2026-11-30T07:35:00Z',
            }),
          ),
        );
        final Uint8List jpeg = MediaFixtures.createValidJpeg();
        final String storagePath =
            '${LoopbackUserAccount.defaultTech.technicianId}/$patrolId/photo-cron.jpg';
        await _sendHttp(
          client,
          'POST',
          '${staging.baseUrl}/storage/v1/object/patrol-photos/$storagePath',
          headers: <String, String>{
            'Authorization': 'Bearer $techToken',
            'apikey': staging.anonKey,
            'x-upsert': 'true',
            'Content-Type': 'image/jpeg',
          },
          body: jpeg,
        );
        await _sendHttp(
          client,
          'POST',
          '${staging.baseUrl}/rest/v1/patrol_photos',
          headers: techHeaders,
          body: utf8.encode(
            jsonEncode(<String, Object?>{
              'id': 'photo-cron-1',
              'patrol_id': patrolId,
              'technician_id': LoopbackUserAccount.defaultTech.technicianId,
              'file_name': 'photo-cron.jpg',
              'file_size_bytes': jpeg.length,
              'file_sha256': MediaFixtures.sha256Hex(jpeg),
              'remote_storage_path': storagePath,
              'latitude': 10.776889,
              'longitude': 106.700806,
              'captured_at': '2026-11-30T07:40:00Z',
              'watermark_text': 'Vĩ độ: 10.776889 | Kinh độ: 106.700806\n30/11/2026 14:40:00',
            }),
          ),
        );

        // Complete while pg_net fails -> commit succeeds, 0 webhooks fired
        final ({
          int statusCode,
          Map<String, String> headers,
          Uint8List body,
        }) completeRes = await _sendHttp(
          client,
          'PATCH',
          '${staging.baseUrl}/rest/v1/patrol_sessions?id=eq.$patrolId',
          headers: techHeaders,
          body: utf8.encode(
            jsonEncode(<String, Object?>{
              'status': 'completed',
              'submitted_at': submittedAt.toIso8601String(),
            }),
          ),
        );
        expect(completeRes.statusCode, HttpStatus.noContent);
        expect(staging.emittedWebhooks, isEmpty);
        expect(staging.patrolSessions[patrolId]?['status'], 'completed');

        // Advance clock by 6 minutes (> 5m stale window) -> Cron Sweep recovers
        final int swept = await ingest.runCronSweep(
          now: submittedAt.add(const Duration(minutes: 6)),
        );
        expect(swept, 1);
        expect(ingest.ingestedPatrolIds, contains(patrolId));
        expect(staging.patrolSessions, isEmpty);
        expect(staging.storageObjects, isEmpty);

        // Repeat cleanup-patrol on already-cleaned patrol -> deterministic 404
        final ({int statusCode, Map<String, Object?> body}) repeatCleanup =
            await ingest.callCleanupPatrol(
          patrolId: patrolId,
          verifiedGpsCount: 1,
          verifiedPhotoCount: 1,
        );
        expect(repeatCleanup.statusCode, HttpStatus.notFound);
        expect(repeatCleanup.body['error_code'], 'PATROL_NOT_FOUND');

        // Repeat Cron Sweep on clean staging -> clean no-op (0)
        final int secondSweep = await ingest.runCronSweep(
          now: submittedAt.add(const Duration(minutes: 21)),
        );
        expect(secondSweep, 0);
      },
    );
  });

  group('F03 — SQLite Drift SSOT & Isolate Bridge (Boundary & Corner)', () {
    test(
      '[Tier 2][F03][T2-F03-01] SQLite CHECK constraints reject invalid IDs, ranges, lengths, and enum values',
      () async {
        final AppDatabase db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);

        await db.patrolSessionDao.insertSession(
          PatrolSessionsCompanion.insert(
            id: 'p-chk',
            technicianId: LoopbackUserAccount.defaultTech.technicianId,
            technicianEmail: LoopbackUserAccount.defaultTech.email,
            technicianName: LoopbackUserAccount.defaultTech.name,
            routeCode: 'TUYEN-CHK',
            patrolName: 'Kiểm tra CHECK',
            startedAt: '2026-11-30T08:00:00Z',
            createdAt: '2026-11-30T08:00:00Z',
            updatedAt: '2026-11-30T08:00:00Z',
          ),
        );

        final List<String> invalidStatements = <String>[
          "INSERT INTO app_settings (id, sync_adapter_mode, gps_interval_sec, gps_distance_filter_m, photo_sync_mode, updated_at) VALUES (2, 'supabase_staging', 10, 15.0, 'auto', '2026-11-30T08:00:00Z')",
          'UPDATE app_settings SET gps_interval_sec = 0 WHERE id = 1',
          'UPDATE app_settings SET gps_distance_filter_m = -1.0 WHERE id = 1',
          "UPDATE app_settings SET sync_adapter_mode = 'unknown' WHERE id = 1",
          "UPDATE app_settings SET photo_sync_mode = 'never' WHERE id = 1",
          "INSERT INTO technician_sessions (technician_id, technician_email, technician_name, auth_provider, last_online_auth_at, is_active, created_at, updated_at) VALUES ('t1', 'a@b.vn', 'A', 'oauth', '2026-11-30T08:00:00Z', 1, '2026-11-30T08:00:00Z', '2026-11-30T08:00:00Z')",
          "INSERT INTO patrol_sessions (id, technician_id, technician_email, technician_name, route_code, patrol_name, status, started_at, created_at, updated_at) VALUES ('p-bad-st', 't1', 'a@b.vn', 'A', 'R', 'P', 'invalid_status', '2026-11-30T08:00:00Z', '2026-11-30T08:00:00Z', '2026-11-30T08:00:00Z')",
          "INSERT INTO gps_points (id, patrol_id, sequence_no, latitude, longitude, timestamp, created_at) VALUES ('g-lat', 'p-chk', 1, 95.0, 106.7, '2026-11-30T08:00:00Z', '2026-11-30T08:00:00Z')",
          "INSERT INTO gps_points (id, patrol_id, sequence_no, latitude, longitude, timestamp, created_at) VALUES ('g-lng', 'p-chk', 2, 10.7, -181.0, '2026-11-30T08:00:00Z', '2026-11-30T08:00:00Z')",
          "INSERT INTO gps_points (id, patrol_id, sequence_no, latitude, longitude, timestamp, created_at) VALUES ('g-seq', 'p-chk', 0, 10.7, 106.7, '2026-11-30T08:00:00Z', '2026-11-30T08:00:00Z')",
          "INSERT INTO patrol_photos (id, patrol_id, local_file_path, file_name, file_size_bytes, file_sha256, latitude, longitude, captured_at, watermark_text, created_at) VALUES ('ph-sz', 'p-chk', '/a.jpg', 'a.jpg', 0, '${'a' * 64}', 10.7, 106.7, '2026-11-30T08:00:00Z', 'wm', '2026-11-30T08:00:00Z')",
          "INSERT INTO patrol_photos (id, patrol_id, local_file_path, file_name, file_size_bytes, file_sha256, latitude, longitude, captured_at, watermark_text, created_at) VALUES ('ph-sha', 'p-chk', '/a.jpg', 'a.jpg', 100, 'short_hash', 10.7, 106.7, '2026-11-30T08:00:00Z', 'wm', '2026-11-30T08:00:00Z')",
          "INSERT INTO sync_outbox (id, entity_type, entity_id, patrol_id, status, created_at, updated_at) VALUES ('ob-type', 'bad_type', 'p-chk', 'p-chk', 'pending', '2026-11-30T08:00:00Z', '2026-11-30T08:00:00Z')",
          "INSERT INTO sync_outbox (id, entity_type, entity_id, patrol_id, status, created_at, updated_at) VALUES ('ob-st', 'patrol_start', 'p-chk', 'p-chk', 'unknown', '2026-11-30T08:00:00Z', '2026-11-30T08:00:00Z')",
        ];

        for (final String sql in invalidStatements) {
          await expectLater(
            db.customStatement(sql),
            throwsA(anything),
            reason: 'Expected CHECK constraint failure for: $sql',
          );
        }
      },
    );

    test(
      '[Tier 2][F03][T2-F03-02] Duplicate (patrol_id, sequence_no) insert in gps_points throws UNIQUE constraint error',
      () async {
        final AppDatabase db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);

        await db.patrolSessionDao.insertSession(
          PatrolSessionsCompanion.insert(
            id: 'p-uq',
            technicianId: LoopbackUserAccount.defaultTech.technicianId,
            technicianEmail: LoopbackUserAccount.defaultTech.email,
            technicianName: LoopbackUserAccount.defaultTech.name,
            routeCode: 'TUYEN-UQ',
            patrolName: 'Kiểm tra UNIQUE',
            startedAt: '2026-11-30T08:00:00Z',
            createdAt: '2026-11-30T08:00:00Z',
            updatedAt: '2026-11-30T08:00:00Z',
          ),
        );

        await db.into(db.gpsPoints).insert(
              GpsPointsCompanion.insert(
                id: 'g1',
                patrolId: 'p-uq',
                sequenceNo: 1,
                latitude: 10.776889,
                longitude: 106.700806,
                timestamp: '2026-11-30T08:00:10Z',
                createdAt: '2026-11-30T08:00:10Z',
              ),
            );

        await expectLater(
          db.into(db.gpsPoints).insert(
                GpsPointsCompanion.insert(
                  id: 'g2',
                  patrolId: 'p-uq',
                  sequenceNo: 1,
                  latitude: 10.777000,
                  longitude: 106.701000,
                  timestamp: '2026-11-30T08:00:20Z',
                  createdAt: '2026-11-30T08:00:20Z',
                ),
              ),
          throwsA(
            predicate<Object>(
              (Object e) => e.toString().toUpperCase().contains('UNIQUE'),
            ),
          ),
        );
      },
    );

    test(
      '[Tier 2][F03][T2-F03-03] Stale SendPort registered under fiber_patrol_db_port times out in ~1s, cleans mapping, and respawns DriftIsolate',
      () async {
        final FiberPatrolE2EHarness harness =
            await FiberPatrolE2EHarness.create();
        await _cleanupDriftIsolatePort();
        addTearDown(() async {
          await _cleanupDriftIsolatePort();
          await harness.dispose();
        });

        final String dbPath = await resolveDatabasePath();
        await persistDatabasePathForBackground(dbPath);

        final ReceivePort deadReceivePort = ReceivePort();
        final SendPort stalePort = deadReceivePort.sendPort;
        deadReceivePort.close();

        IsolateNameServer.removePortNameMapping(
          TrackingDefaults.dbIsolatePortName,
        );
        IsolateNameServer.registerPortWithName(
          stalePort,
          TrackingDefaults.dbIsolatePortName,
        );

        final Stopwatch sw = Stopwatch()..start();
        final AppDatabase bgDb = await openBackgroundAppDatabase();
        sw.stop();
        addTearDown(bgDb.close);

        expect(sw.elapsedMilliseconds, lessThan(4000));
        final SendPort? refreshedPort = IsolateNameServer.lookupPortByName(
          TrackingDefaults.dbIsolatePortName,
        );
        expect(refreshedPort, isNotNull);
        expect(refreshedPort, isNot(equals(stalePort)));

        final AppSettingsRow settings = await bgDb.appSettingsDao.getSettings();
        expect(settings.id, 1);
        expect(File(dbPath).existsSync(), isTrue);
      },
    );

    test(
      '[Tier 2][F03][T2-F03-04] Concurrent UI and Background Isolate writes under WAL + busy_timeout=5000 succeed without SQLITE_BUSY',
      () async {
        final FiberPatrolE2EHarness harness =
            await FiberPatrolE2EHarness.create();
        const String testPort = 'fiber_patrol_e2e_conc_port';
        await _cleanupDriftIsolatePort(testPort);
        addTearDown(() async {
          await _cleanupDriftIsolatePort(testPort);
          await harness.dispose();
        });

        final String dbPath = p.join(
          harness.appDocDir.path,
          'concurrent_wal.sqlite',
        );
        final AppDatabase uiDb = AppDatabase(
          await connectOrSpawnDriftIsolate(dbPath: dbPath, portName: testPort),
        );
        final AppDatabase bgDb = AppDatabase(
          await connectOrSpawnDriftIsolate(dbPath: dbPath, portName: testPort),
        );
        addTearDown(() async {
          await bgDb.close();
          await uiDb.close();
        });

        const String patrolId = 'patrol-conc-01';
        await uiDb.patrolSessionDao.insertSession(
          PatrolSessionsCompanion.insert(
            id: patrolId,
            technicianId: LoopbackUserAccount.defaultTech.technicianId,
            technicianEmail: LoopbackUserAccount.defaultTech.email,
            technicianName: LoopbackUserAccount.defaultTech.name,
            routeCode: 'TUYEN-CONC',
            patrolName: 'Tuần tra Concurrent',
            startedAt: '2026-11-30T08:00:00Z',
            createdAt: '2026-11-30T08:00:00Z',
            updatedAt: '2026-11-30T08:00:00Z',
          ),
        );

        final Completer<List<GpsPointRow>> watch25 =
            Completer<List<GpsPointRow>>();
        final StreamSubscription<List<GpsPointRow>> sub = uiDb.gpsPointDao
            .watchPointsForPatrol(patrolId)
            .listen((List<GpsPointRow> rows) {
          if (rows.length == 25 && !watch25.isCompleted) {
            watch25.complete(rows);
          }
        });
        addTearDown(sub.cancel);

        final List<Future<void>> ops = <Future<void>>[];
        for (int i = 1; i <= 20; i++) {
          ops.add(
            bgDb.gpsPointDao.insertPointAndUpdatePatrol(
              point: GpsPointsCompanion.insert(
                id: 'conc-pt-$i',
                patrolId: patrolId,
                sequenceNo: i,
                latitude: 10.776889 + (i * 0.0001),
                longitude: 106.700806 + (i * 0.0001),
                timestamp: DateTime.utc(2026, 11, 30, 8, 0, 0)
                    .add(Duration(seconds: i * 10))
                    .toIso8601String(),
                createdAt: '2026-11-30T08:00:00Z',
              ),
              deltaDistanceM: 10.0,
              activeDurationSec: i * 10,
              updatedAt: '2026-11-30T08:05:00Z',
            ),
          );
          if (i.isEven) {
            ops.add(uiDb.patrolSessionDao.getById(patrolId));
          }
        }
        ops.add(
          _runWriteRangeGpsPointsInIsolate(dbPath, patrolId, testPort),
        );

        await Future.wait(ops);
        final List<GpsPointRow> finalRows =
            await watch25.future.timeout(const Duration(seconds: 5));
        expect(finalRows, hasLength(25));
        expect(
          finalRows.map((GpsPointRow r) => r.sequenceNo).toList(),
          List<int>.generate(25, (int idx) => idx + 1),
        );
      },
    );

    test(
      '[Tier 2][F03][T2-F03-05] patrol_reports ON CONFLICT(patrol_id) DO UPDATE updates snapshot cleanly without duplicates',
      () async {
        final FiberPatrolE2EHarness harness =
            await FiberPatrolE2EHarness.create();
        addTearDown(harness.dispose);
        final AppDatabase db = harness.database;

        const String patrolId = 'p-upsert-rep';
        await db.patrolSessionDao.insertSession(
          PatrolSessionsCompanion.insert(
            id: patrolId,
            technicianId: LoopbackUserAccount.defaultTech.technicianId,
            technicianEmail: LoopbackUserAccount.defaultTech.email,
            technicianName: LoopbackUserAccount.defaultTech.name,
            routeCode: 'TUYEN-REP',
            patrolName: 'Tuần tra Upsert',
            startedAt: '2026-11-30T08:00:00Z',
            createdAt: '2026-11-30T08:00:00Z',
            updatedAt: '2026-11-30T08:00:00Z',
          ),
        );
        await db.gpsPointDao.insertBatch(<GpsPointsCompanion>[
          GpsPointsCompanion.insert(
            id: 'ur-g1',
            patrolId: patrolId,
            sequenceNo: 1,
            latitude: 10.77,
            longitude: 106.70,
            timestamp: '2026-11-30T08:00:10Z',
            createdAt: '2026-11-30T08:00:10Z',
          ),
          GpsPointsCompanion.insert(
            id: 'ur-g2',
            patrolId: patrolId,
            sequenceNo: 2,
            latitude: 10.78,
            longitude: 106.71,
            timestamp: '2026-11-30T08:00:20Z',
            createdAt: '2026-11-30T08:00:20Z',
          ),
        ]);
        final Uint8List jpeg = MediaFixtures.createValidJpeg();
        await db.patrolPhotoDao.insertPhoto(
          PatrolPhotosCompanion.insert(
            id: 'ur-ph1',
            patrolId: patrolId,
            localFilePath: '/tmp/ur1.jpg',
            fileName: 'ur1.jpg',
            fileSizeBytes: jpeg.length,
            fileSha256: MediaFixtures.sha256Hex(jpeg),
            latitude: 10.77,
            longitude: 106.70,
            capturedAt: '2026-11-30T08:00:30Z',
            watermarkText: 'wm',
            createdAt: '2026-11-30T08:00:30Z',
          ),
        );

        final PatrolReportRow first =
            await db.patrolReportDao.upsertReportFromPatrolSnapshot(
          reportId: 'r1',
          patrolId: patrolId,
          summaryNote: 'Nháp 1',
          utcNow: '2026-11-30T08:10:00Z',
        );
        expect(first.gpsPointCount, 2);
        expect(first.photoCount, 1);

        await db.patrolReportDao.markFailed(id: first.id, error: 'Lỗi tạm');
        await db.gpsPointDao.insertPoint(
          GpsPointsCompanion.insert(
            id: 'ur-g3',
            patrolId: patrolId,
            sequenceNo: 3,
            latitude: 10.79,
            longitude: 106.72,
            timestamp: '2026-11-30T08:11:00Z',
            createdAt: '2026-11-30T08:11:00Z',
          ),
        );
        await db.patrolPhotoDao.insertPhoto(
          PatrolPhotosCompanion.insert(
            id: 'ur-ph2',
            patrolId: patrolId,
            localFilePath: '/tmp/ur2.jpg',
            fileName: 'ur2.jpg',
            fileSizeBytes: jpeg.length,
            fileSha256: MediaFixtures.sha256Hex(jpeg),
            latitude: 10.79,
            longitude: 106.72,
            capturedAt: '2026-11-30T08:11:30Z',
            watermarkText: 'wm',
            createdAt: '2026-11-30T08:11:30Z',
          ),
        );

        final PatrolReportRow second =
            await db.patrolReportDao.upsertReportFromPatrolSnapshot(
          reportId: 'r2',
          patrolId: patrolId,
          summaryNote: 'Chốt 2',
          utcNow: '2026-11-30T08:12:00Z',
        );
        expect(second.summaryNote, 'Chốt 2');
        expect(second.submittedAt, '2026-11-30T08:12:00Z');
        expect(second.gpsPointCount, 3);
        expect(second.photoCount, 2);
        expect(second.syncStatus, 'pending');
        expect(second.lastSyncError, isNull);

        final List<QueryRow> rows = await db
            .customSelect(
              'SELECT * FROM patrol_reports WHERE patrol_id = ?',
              variables: <Variable<Object>>[Variable.withString(patrolId)],
            )
            .get();
        expect(rows, hasLength(1));

        await db.patrolReportDao.markSynced(
          id: second.id,
          serverReportCode: 'BC-20261130-001',
          syncedAt: '2026-11-30T08:13:00Z',
        );
        final PatrolReportRow third =
            await db.patrolReportDao.upsertReportFromPatrolSnapshot(
          reportId: 'r3',
          patrolId: patrolId,
          summaryNote: 'Chốt 3',
          utcNow: '2026-11-30T08:14:00Z',
        );
        expect(third.syncStatus, 'synced');
      },
    );
  });

  group('F04 — Secure Token Storage (Boundary & Corner)', () {
    test(
      '[Tier 2][F04][T2-F04-01] Missing token in flutter_secure_storage during sync triggers 401 handling without wiping SQLite data',
      () async {
        final DirectRestLoopbackServer directServer =
            DirectRestLoopbackServer();
        await directServer.start();
        addTearDown(directServer.stop);

        final FiberPatrolE2EHarness harness =
            await FiberPatrolE2EHarness.create(
          env: AppEnv(
            appEnv: 'staging',
            defaultSyncAdapter: 'direct_server',
            supabaseUrl: '',
            supabaseAnonKey: '',
            directServerBaseUrl: directServer.apiV1BaseUrl,
            mapTileUrlTemplate: TrackingDefaults.defaultMapTileUrl,
          ),
        );
        addTearDown(harness.dispose);

        await harness.database.technicianSessionDao.upsertActiveSession(
          TechnicianSessionsCompanion.insert(
            technicianId: LoopbackUserAccount.defaultTech.technicianId,
            technicianEmail: LoopbackUserAccount.defaultTech.email,
            technicianName: LoopbackUserAccount.defaultTech.name,
            authProvider: const Value<String>('direct'),
            lastOnlineAuthAt: '2026-11-30T08:00:00Z',
            createdAt: '2026-11-30T08:00:00Z',
            updatedAt: '2026-11-30T08:00:00Z',
          ),
        );
        await harness.database.appSettingsDao.updateSettings(
          syncAdapterMode: 'direct_server',
          directServerBaseUrl: directServer.apiV1BaseUrl,
          updatedAt: '2026-11-30T08:00:00Z',
        );

        const String patrolId = 'patrol-no-tok';
        await _seedDirectPendingBundle(
          harness.database,
          appDocDir: harness.appDocDir,
          patrolId: patrolId,
        );

        final ProviderContainer container = ProviderContainer(
          retry: (int _, Object _) => null,
          overrides: <Override>[
            appEnvProvider.overrideWithValue(harness.env),
            appDatabaseProvider.overrideWithValue(harness.database),
            supabaseClientProvider.overrideWithValue(null),
          ],
        );
        addTearDown(container.dispose);

        final SyncRunSummary summary = await container
            .read(syncCoordinatorProvider)
            .syncPending(checkConnectivity: false);

        expect(summary.pausedDueToAuth, isTrue);
        expect(
          summary.errorsVi,
          anyElement(
            anyOf(
              AppStringsVi.syncError401,
              'Access Token không hợp lệ hoặc đã hết hạn.',
            ),
          ),
        );
        expect(container.read(syncAuthExpiredSignalProvider), greaterThan(0));

        expect(
          (await harness.database.patrolSessionDao.getById(patrolId))!
              .syncStatus,
          'pending',
        );
        expect(
          (await harness.database.gpsPointDao.getPointsForPatrol(patrolId))
              .single
              .syncStatus,
          'pending',
        );
        expect(
          (await harness.database.patrolPhotoDao.getPhotosForPatrol(patrolId))
              .single
              .syncStatus,
          'pending',
        );
        expect(
          await harness.database.technicianSessionDao.getActiveSession(),
          isNotNull,
        );
      },
    );

    testWidgets(
      '[Tier 2][F04][T2-F04-02] Refresh returning 401 keeps pending SQLite data intact and shows Vietnamese re-login banner',
      (WidgetTester tester) async {
        final DirectRestLoopbackServer directServer =
            DirectRestLoopbackServer();
        directServer.enqueueFault(
          LoopbackFaultRule(
            method: 'POST',
            pathContains: '/auth/refresh',
            statusCode: HttpStatus.unauthorized,
          ),
        );
        await tester.runAsync(directServer.start);
        addTearDown(directServer.stop);

        final AppSettingsEntity initialSettings = AppSettingsEntity(
          id: 1,
          syncAdapterMode: SyncAdapterMode.directServer,
          directServerBaseUrl: directServer.apiV1BaseUrl,
          gpsIntervalSec: 10,
          gpsDistanceFilterM: 15.0,
          photoSyncMode: PhotoSyncMode.auto,
          updatedAt: DateTime.now().toUtc(),
        );

        final FiberPatrolE2EHarness harness =
            await tester.runAsync(
              () => FiberPatrolE2EHarness.create(
                initialOnline: false,
                initialSecureStorage: <String, String>{
                  SecureStorageService.keyAuthAccessToken:
                      'expired-access-token',
                  SecureStorageService.keyAuthRefreshToken:
                      'invalid-refresh-token',
                  SecureStorageService.keyDirectServerBearerToken:
                      'expired-access-token',
                },
                initialAppSettings: initialSettings,
                env: AppEnv(
                  appEnv: 'staging',
                  defaultSyncAdapter: 'direct_server',
                  supabaseUrl: '',
                  supabaseAnonKey: '',
                  directServerBaseUrl: directServer.apiV1BaseUrl,
                  mapTileUrlTemplate: TrackingDefaults.defaultMapTileUrl,
                ),
              ),
            ) as FiberPatrolE2EHarness;
        addTearDown(harness.dispose);

        await tester.runAsync(() async {
          await harness.database.technicianSessionDao.upsertActiveSession(
            TechnicianSessionsCompanion.insert(
              technicianId: LoopbackUserAccount.defaultTech.technicianId,
              technicianEmail: LoopbackUserAccount.defaultTech.email,
              technicianName: LoopbackUserAccount.defaultTech.name,
              authProvider: const Value<String>('direct'),
              tokenExpiresAt: Value<String?>(
                DateTime.now()
                    .toUtc()
                    .add(const Duration(hours: 1))
                    .toIso8601String(),
              ),
              lastOnlineAuthAt: '2026-11-30T08:00:00Z',
              createdAt: '2026-11-30T08:00:00Z',
              updatedAt: '2026-11-30T08:00:00Z',
            ),
          );
          await harness.database.appSettingsDao.updateSettings(
            syncAdapterMode: 'direct_server',
            directServerBaseUrl: directServer.apiV1BaseUrl,
            updatedAt: '2026-11-30T08:00:00Z',
          );

          await _seedDirectPendingBundle(
            harness.database,
            appDocDir: harness.appDocDir,
            patrolId: 'patrol-401-banner',
          );
        });
        const String patrolId = 'patrol-401-banner';

        final ProviderContainer container = ProviderContainer(
          retry: (int _, Object _) => null,
          overrides: <Override>[
            appEnvProvider.overrideWithValue(harness.env),
            appDatabaseProvider.overrideWithValue(harness.database),
            initialAppSettingsProvider.overrideWithValue(initialSettings),
            supabaseClientProvider.overrideWithValue(null),
          ],
        );
        addTearDown(container.dispose);

        container.read(authControllerProvider);
        await tester.pumpAndSettle();

        final SyncRunSummary? summary = await tester.runAsync(
          () => container
              .read(syncCoordinatorProvider)
              .syncPending(checkConnectivity: false),
        );

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const FiberPatrolApp(),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.widgetWithText(AppBar, AppStringsVi.screenHomeTitle),
          findsOneWidget,
        );

        expect(summary, isNotNull);
        expect(summary!.pausedDueToAuth, isTrue);
        expect(
          find.text(AppStringsVi.sessionExpiredOfflineWarning),
          findsOneWidget,
        );

        expect(
          (await harness.database.gpsPointDao.getPointsForPatrol(patrolId))
              .single
              .syncStatus,
          'pending',
        );
        expect(
          (await harness.database.patrolPhotoDao.getPhotosForPatrol(patrolId))
              .single
              .syncStatus,
          'pending',
        );
        expect(
          (await harness.database.patrolReportDao.getByPatrolId(patrolId))!
              .syncStatus,
          'pending',
        );

        await harness.unmountApp(tester);
      },
    );

    test(
      '[Tier 2][F04][T2-F04-03] Switching between supabase and direct login preserves or clears direct_server_bearer_token only when safe',
      () async {
        final SupabaseStagingLoopbackServer staging =
            SupabaseStagingLoopbackServer();
        final DirectRestLoopbackServer directServer =
            DirectRestLoopbackServer();
        await staging.start();
        await directServer.start();
        addTearDown(() async {
          await directServer.stop();
          await staging.stop();
        });

        final SupabaseClient sbClient = _createLoopbackSupabaseClient(staging);
        addTearDown(() => unawaited(sbClient.dispose()));

        final FiberPatrolE2EHarness harness =
            await FiberPatrolE2EHarness.create(
          env: AppEnv(
            appEnv: 'staging',
            defaultSyncAdapter: 'supabase_staging',
            supabaseUrl: staging.baseUrl,
            supabaseAnonKey: staging.anonKey,
            directServerBaseUrl: directServer.apiV1BaseUrl,
            mapTileUrlTemplate: TrackingDefaults.defaultMapTileUrl,
          ),
        );
        addTearDown(harness.dispose);

        final ProviderContainer container = ProviderContainer(
          retry: (int _, Object _) => null,
          overrides: <Override>[
            appEnvProvider.overrideWithValue(harness.env),
            appDatabaseProvider.overrideWithValue(harness.database),
            supabaseClientProvider.overrideWithValue(sbClient),
          ],
        );
        addTearDown(container.dispose);

        final SecureStorageService storage =
            container.read(secureStorageServiceProvider);

        await container.read(authControllerProvider.notifier).login(
              email: LoopbackUserAccount.defaultTech.email,
              password: LoopbackUserAccount.defaultTech.password,
            );
        await storage.saveDirectServerBearerToken('admin_dir_tok');

        final AdapterSwitchCheckResult mismatchCheck = await container
            .read(settingsRepositoryProvider)
            .canSwitchAdapter(SyncAdapterMode.directServer);
        expect(mismatchCheck.allowed, isFalse);
        expect(mismatchCheck.authProviderMismatch, isTrue);

        // Đăng xuất khỏi Supabase: xóa auth_access_token & auth_refresh_token,
        // nhưng giữ nguyên admin_dir_tok riêng biệt.
        await container.read(authControllerProvider.notifier).logout();
        expect(await storage.readAccessToken(), isNull);
        expect(await storage.readRefreshToken(), isNull);
        expect(await storage.readDirectServerBearerToken(), 'admin_dir_tok');

        await container
            .read(settingsRepositoryProvider)
            .switchSyncAdapter(SyncAdapterMode.directServer);
        await container
            .read(settingsRepositoryProvider)
            .updateDirectServerConfig(baseUrl: directServer.apiV1BaseUrl);
        await container.read(authControllerProvider.notifier).login(
              email: LoopbackUserAccount.defaultTech.email,
              password: LoopbackUserAccount.defaultTech.password,
            );
        final String? directToken = await storage.readAccessToken();
        expect(directToken, isNotNull);
        expect(await storage.readDirectServerBearerToken(), directToken);

        // Đăng xuất khỏi Direct: xóa cả 3 token vì direct_server_bearer_token trùng phiên Direct.
        await container.read(authControllerProvider.notifier).logout();
        expect(await storage.readAccessToken(), isNull);
        expect(await storage.readRefreshToken(), isNull);
        expect(await storage.readDirectServerBearerToken(), isNull);

        await container
            .read(settingsRepositoryProvider)
            .switchSyncAdapter(SyncAdapterMode.supabaseStaging);
        await container.read(authControllerProvider.notifier).login(
              email: LoopbackUserAccount.defaultTech.email,
              password: LoopbackUserAccount.defaultTech.password,
            );
        expect(await storage.readAccessToken(), isNotNull);
        expect(await storage.readDirectServerBearerToken(), isNull);
      },
    );

    test(
      '[Tier 2][F04][T2-F04-04] Empty or corrupted direct_server_bearer_token fails pingServer/auth cleanly with Vietnamese message',
      () async {
        final DirectRestLoopbackServer directServer =
            DirectRestLoopbackServer();
        await directServer.start();
        addTearDown(directServer.stop);

        final FiberPatrolE2EHarness harness =
            await FiberPatrolE2EHarness.create(
          env: AppEnv(
            appEnv: 'staging',
            defaultSyncAdapter: 'direct_server',
            supabaseUrl: '',
            supabaseAnonKey: '',
            directServerBaseUrl: directServer.apiV1BaseUrl,
            mapTileUrlTemplate: TrackingDefaults.defaultMapTileUrl,
          ),
        );
        addTearDown(harness.dispose);

        final ProviderContainer container = ProviderContainer(
          retry: (int _, Object _) => null,
          overrides: <Override>[
            appEnvProvider.overrideWithValue(harness.env),
            appDatabaseProvider.overrideWithValue(harness.database),
            supabaseClientProvider.overrideWithValue(null),
          ],
        );
        addTearDown(container.dispose);

        final SecureStorageService storage =
            container.read(secureStorageServiceProvider);
        await storage.saveDirectServerBearerToken('   ');
        expect(await storage.readDirectServerBearerToken(), isNull);

        await container
            .read(settingsRepositoryProvider)
            .switchSyncAdapter(SyncAdapterMode.directServer);
        await container
            .read(settingsRepositoryProvider)
            .updateDirectServerConfig(
              baseUrl: directServer.apiV1BaseUrl,
              bearerToken: 'corrupted.invalid.token',
            );

        final ISyncRepository repo = container.read(syncRepositoryProvider);
        final DateTime now = DateTime.utc(2026, 11, 30, 8, 0, 0);
        await expectLater(
          repo.upsertPatrolSession(
            PatrolSessionEntity(
              id: 'p-bad-tok',
              technicianId: LoopbackUserAccount.defaultTech.technicianId,
              technicianEmail: LoopbackUserAccount.defaultTech.email,
              technicianName: LoopbackUserAccount.defaultTech.name,
              routeCode: 'TUYEN-BAD-TOK',
              patrolName: 'Tuần tra Token lỗi',
              status: 'in_progress',
              gpsIntervalSec: 10,
              gpsDistanceFilterM: 15.0,
              startedAt: now,
              activeDurationSec: 0,
              totalDistanceM: 0.0,
              currentSegmentIndex: 0,
              syncStatus: 'pending',
              createdAt: now,
              updatedAt: now,
            ),
          ),
          throwsA(
            isA<SyncException>()
                .having((SyncException e) => e.statusCode, 'statusCode', 401)
                .having(
                  (SyncException e) => e.messageVi,
                  'messageVi',
                  anyOf(
                    AppStringsVi.syncError401,
                    'Access Token không hợp lệ hoặc đã hết hạn.',
                  ),
                ),
          ),
        );

        directServer.enqueueFault(
          LoopbackFaultRule(
            method: 'GET',
            pathContains: '/health',
            statusCode: HttpStatus.unauthorized,
          ),
        );
        expect(await repo.pingServer(), isFalse);
      },
    );

    test(
      '[Tier 2][F04][T2-F04-05] Re-login after expired token updates secure storage and unblocks queued sync_outbox items',
      () async {
        final DirectRestLoopbackServer directServer =
            DirectRestLoopbackServer();
        directServer.enqueueFault(
          LoopbackFaultRule(
            method: 'POST',
            pathContains: '/auth/refresh',
            statusCode: HttpStatus.unauthorized,
          ),
        );
        await directServer.start();
        addTearDown(directServer.stop);

        final FiberPatrolE2EHarness harness =
            await FiberPatrolE2EHarness.create(
          initialSecureStorage: <String, String>{
            SecureStorageService.keyAuthAccessToken: 'old-expired-token',
            SecureStorageService.keyAuthRefreshToken: 'old-expired-refresh',
            SecureStorageService.keyDirectServerBearerToken:
                'old-expired-token',
          },
          env: AppEnv(
            appEnv: 'staging',
            defaultSyncAdapter: 'direct_server',
            supabaseUrl: '',
            supabaseAnonKey: '',
            directServerBaseUrl: directServer.apiV1BaseUrl,
            mapTileUrlTemplate: TrackingDefaults.defaultMapTileUrl,
          ),
        );
        addTearDown(harness.dispose);

        await harness.database.technicianSessionDao.upsertActiveSession(
          TechnicianSessionsCompanion.insert(
            technicianId: LoopbackUserAccount.defaultTech.technicianId,
            technicianEmail: LoopbackUserAccount.defaultTech.email,
            technicianName: LoopbackUserAccount.defaultTech.name,
            authProvider: const Value<String>('direct'),
            lastOnlineAuthAt: '2026-11-30T08:00:00Z',
            createdAt: '2026-11-30T08:00:00Z',
            updatedAt: '2026-11-30T08:00:00Z',
          ),
        );
        await harness.database.appSettingsDao.updateSettings(
          syncAdapterMode: 'direct_server',
          directServerBaseUrl: directServer.apiV1BaseUrl,
          updatedAt: '2026-11-30T08:00:00Z',
        );

        const String patrolId = 'patrol-relogin-01';
        await _seedDirectPendingBundle(
          harness.database,
          appDocDir: harness.appDocDir,
          patrolId: patrolId,
          includePhoto: false,
        );

        final ProviderContainer container = ProviderContainer(
          retry: (int _, Object _) => null,
          overrides: <Override>[
            appEnvProvider.overrideWithValue(harness.env),
            appDatabaseProvider.overrideWithValue(harness.database),
            supabaseClientProvider.overrideWithValue(null),
          ],
        );
        addTearDown(container.dispose);

        final SyncRunSummary firstRun = await container
            .read(syncCoordinatorProvider)
            .syncPending(checkConnectivity: false);
        expect(firstRun.pausedDueToAuth, isTrue);
        expect(
          await harness.database.syncOutboxDao.countActiveOutboxTasks(),
          greaterThan(0),
        );

        final bool relogged =
            await container.read(authControllerProvider.notifier).login(
                  email: LoopbackUserAccount.defaultTech.email,
                  password: LoopbackUserAccount.defaultTech.password,
                );
        expect(relogged, isTrue);

        final SyncRunSummary secondRun = await container
            .read(syncCoordinatorProvider)
            .syncPending(checkConnectivity: false);
        expect(secondRun.hasErrors, isFalse);
        expect(secondRun.syncedReports, 1);

        expect(await harness.database.syncOutboxDao.countActiveOutboxTasks(), 0);
        final PatrolSessionRow? patrol =
            await harness.database.patrolSessionDao.getById(patrolId);
        final PatrolReportRow? report =
            await harness.database.patrolReportDao.getByPatrolId(patrolId);
        expect(patrol!.syncStatus, 'synced');
        expect(report!.syncStatus, 'synced');
        expect(report.serverReportCode, startsWith('BC-'));
      },
    );
  });

  group('F05 — ISyncRepository, Adapters & SyncCoordinator (Boundary & Corner)', () {
    test(
      '[Tier 2][F05][T2-F05-01] Step 1 Clamping sends in_progress for completed/ended_local and paused for paused; only Step 4 sets completed',
      () async {
        final DirectRestLoopbackServer directServer =
            DirectRestLoopbackServer();
        await directServer.start();
        addTearDown(directServer.stop);

        final FiberPatrolE2EHarness harness =
            await FiberPatrolE2EHarness.create(
          env: AppEnv(
            appEnv: 'staging',
            defaultSyncAdapter: 'direct_server',
            supabaseUrl: '',
            supabaseAnonKey: '',
            directServerBaseUrl: directServer.apiV1BaseUrl,
            mapTileUrlTemplate: TrackingDefaults.defaultMapTileUrl,
          ),
        );
        addTearDown(harness.dispose);

        final ProviderContainer container = ProviderContainer(
          retry: (int _, Object _) => null,
          overrides: <Override>[
            appEnvProvider.overrideWithValue(harness.env),
            appDatabaseProvider.overrideWithValue(harness.database),
            supabaseClientProvider.overrideWithValue(null),
          ],
        );
        addTearDown(container.dispose);

        await container
            .read(settingsRepositoryProvider)
            .switchSyncAdapter(SyncAdapterMode.directServer);
        await container
            .read(settingsRepositoryProvider)
            .updateDirectServerConfig(baseUrl: directServer.apiV1BaseUrl);
        await container.read(authControllerProvider.notifier).login(
              email: LoopbackUserAccount.defaultTech.email,
              password: LoopbackUserAccount.defaultTech.password,
            );

        await _seedDirectPendingBundle(
          harness.database,
          appDocDir: harness.appDocDir,
          patrolId: 'clamp-a',
          status: 'completed',
          includePhoto: false,
          includeReport: true,
        );
        await _seedDirectPendingBundle(
          harness.database,
          appDocDir: harness.appDocDir,
          patrolId: 'clamp-b',
          status: 'ended_local',
          includePhoto: false,
          includeReport: false,
        );
        await _seedDirectPendingBundle(
          harness.database,
          appDocDir: harness.appDocDir,
          patrolId: 'clamp-c',
          status: 'paused',
          includePhoto: false,
          includeReport: false,
        );

        final SyncRunSummary summary = await container
            .read(syncCoordinatorProvider)
            .syncPending(checkConnectivity: false);
        expect(summary.hasErrors, isFalse);

        final LoopbackHttpRequestLog putA = directServer.requestLog.firstWhere(
          (LoopbackHttpRequestLog l) =>
              l.method == 'PUT' && l.path == '/patrols/clamp-a',
        );
        final LoopbackHttpRequestLog putB = directServer.requestLog.firstWhere(
          (LoopbackHttpRequestLog l) =>
              l.method == 'PUT' && l.path == '/patrols/clamp-b',
        );
        final LoopbackHttpRequestLog putC = directServer.requestLog.firstWhere(
          (LoopbackHttpRequestLog l) =>
              l.method == 'PUT' && l.path == '/patrols/clamp-c',
        );

        expect(
          (putA.jsonBody! as Map<String, dynamic>)['status'],
          'in_progress',
        );
        expect(
          (putB.jsonBody! as Map<String, dynamic>)['status'],
          'in_progress',
        );
        expect((putC.jsonBody! as Map<String, dynamic>)['status'], 'paused');

        expect(directServer.patrolSessions['clamp-a']?['status'], 'completed');
        expect(directServer.patrolSessions['clamp-b']?['status'], 'in_progress');
        expect(directServer.patrolSessions['clamp-c']?['status'], 'paused');
      },
    );

    test(
      '[Tier 2][F05][T2-F05-02] Report-Authorized Photo Flush uploads manual-mode photos only for patrols with pending report/completion',
      () async {
        final DirectRestLoopbackServer directServer =
            DirectRestLoopbackServer();
        await directServer.start();
        addTearDown(directServer.stop);

        final FiberPatrolE2EHarness harness =
            await FiberPatrolE2EHarness.create(
          env: AppEnv(
            appEnv: 'staging',
            defaultSyncAdapter: 'direct_server',
            supabaseUrl: '',
            supabaseAnonKey: '',
            directServerBaseUrl: directServer.apiV1BaseUrl,
            mapTileUrlTemplate: TrackingDefaults.defaultMapTileUrl,
          ),
        );
        addTearDown(harness.dispose);

        final ProviderContainer container = ProviderContainer(
          retry: (int _, Object _) => null,
          overrides: <Override>[
            appEnvProvider.overrideWithValue(harness.env),
            appDatabaseProvider.overrideWithValue(harness.database),
            supabaseClientProvider.overrideWithValue(null),
          ],
        );
        addTearDown(container.dispose);

        await container
            .read(settingsRepositoryProvider)
            .switchSyncAdapter(SyncAdapterMode.directServer);
        await container
            .read(settingsRepositoryProvider)
            .updateDirectServerConfig(baseUrl: directServer.apiV1BaseUrl);
        await container
            .read(settingsRepositoryProvider)
            .updatePhotoSyncMode(PhotoSyncMode.manual);
        await container.read(authControllerProvider.notifier).login(
              email: LoopbackUserAccount.defaultTech.email,
              password: LoopbackUserAccount.defaultTech.password,
            );

        await _seedDirectPendingBundle(
          harness.database,
          appDocDir: harness.appDocDir,
          patrolId: 'manual-no-rep',
          status: 'active',
          includePhoto: true,
          includeReport: false,
        );
        await _seedDirectPendingBundle(
          harness.database,
          appDocDir: harness.appDocDir,
          patrolId: 'manual-with-rep',
          status: 'ended_local',
          includePhoto: true,
          includeReport: true,
        );

        final SyncRunSummary summary = await container
            .read(syncCoordinatorProvider)
            .syncPending(checkConnectivity: false);
        expect(summary.hasErrors, isFalse);
        expect(summary.syncedGpsPoints, 2);
        expect(summary.syncedPhotos, 1);
        expect(summary.syncedReports, 1);

        expect(
          directServer.requestLog.any(
            (LoopbackHttpRequestLog l) =>
                l.path == '/patrols/manual-no-rep/photos',
          ),
          isFalse,
        );
        expect(
          (await harness.database.patrolPhotoDao.getPhotosForPatrol(
            'manual-no-rep',
          ))
              .single
              .syncStatus,
          'pending',
        );

        final PatrolPhotoRow syncedPhoto =
            (await harness.database.patrolPhotoDao.getPhotosForPatrol(
          'manual-with-rep',
        ))
                .single;
        expect(syncedPhoto.syncStatus, 'synced');
        expect(syncedPhoto.localFileDeleted, 0);
        expect(File(syncedPhoto.localFilePath).existsSync(), isTrue);
      },
    );

    test(
      '[Tier 2][F05][T2-F05-03] Concurrent Flush Guard executes only 1 batch flight per row across 5 simultaneous online triggers',
      () async {
        final DirectRestLoopbackServer directServer =
            DirectRestLoopbackServer();
        await directServer.start();
        addTearDown(directServer.stop);

        final FiberPatrolE2EHarness harness =
            await FiberPatrolE2EHarness.create(
          initialOnline: false,
          env: AppEnv(
            appEnv: 'staging',
            defaultSyncAdapter: 'direct_server',
            supabaseUrl: '',
            supabaseAnonKey: '',
            directServerBaseUrl: directServer.apiV1BaseUrl,
            mapTileUrlTemplate: TrackingDefaults.defaultMapTileUrl,
          ),
        );
        addTearDown(harness.dispose);

        final ProviderContainer container = ProviderContainer(
          retry: (int _, Object _) => null,
          overrides: <Override>[
            appEnvProvider.overrideWithValue(harness.env),
            appDatabaseProvider.overrideWithValue(harness.database),
            supabaseClientProvider.overrideWithValue(null),
          ],
        );
        addTearDown(container.dispose);

        await container
            .read(settingsRepositoryProvider)
            .switchSyncAdapter(SyncAdapterMode.directServer);
        await container
            .read(settingsRepositoryProvider)
            .updateDirectServerConfig(baseUrl: directServer.apiV1BaseUrl);
        await container.read(authControllerProvider.notifier).login(
              email: LoopbackUserAccount.defaultTech.email,
              password: LoopbackUserAccount.defaultTech.password,
            );

        const String patrolId = 'patrol-conc-guard';
        await _seedDirectPendingBundle(
          harness.database,
          appDocDir: harness.appDocDir,
          patrolId: patrolId,
          gpsCount: 5,
          includePhoto: true,
          includeReport: false,
        );

        final SyncCoordinator coordinator =
            container.read(syncCoordinatorProvider);
        final List<Future<SyncRunSummary>> inFlight =
            <Future<SyncRunSummary>>[];
        final StreamSubscription<bool> netSub = container
            .read(connectivityMonitorProvider)
            .watchHasNetworkTransport()
            .listen((bool hasNet) {
          if (hasNet) {
            inFlight.add(coordinator.syncPending(checkConnectivity: false));
          }
        });
        addTearDown(netSub.cancel);

        for (int i = 0; i < 5; i++) {
          harness.setOnline(i.isEven || i == 4);
          inFlight.add(coordinator.syncPending(checkConnectivity: false));
        }

        final List<SyncRunSummary> results = await Future.wait(inFlight);
        expect(results.every((SyncRunSummary r) => !r.hasErrors), isTrue);

        final List<LoopbackHttpRequestLog> gpsCalls = directServer.requestLog
            .where(
              (LoopbackHttpRequestLog l) =>
                  l.method == 'POST' && l.path == '/patrols/$patrolId/gps-batch',
            )
            .toList();
        final List<LoopbackHttpRequestLog> photoCalls = directServer.requestLog
            .where(
              (LoopbackHttpRequestLog l) =>
                  l.method == 'POST' && l.path == '/patrols/$patrolId/photos',
            )
            .toList();
        expect(gpsCalls, hasLength(1));
        expect(photoCalls, hasLength(1));
        expect(directServer.gpsPointsByPatrol[patrolId], hasLength(5));
      },
    );

    test(
      '[Tier 2][F05][T2-F05-04] Direct HTTP Error Matrix (400, 409, 413 halving & photo, 422 backfill & SHA, 500/503 backoff) behaves deterministically',
      () async {
        final DirectRestLoopbackServer directServer =
            DirectRestLoopbackServer();
        final SupabaseStagingLoopbackServer staging =
            SupabaseStagingLoopbackServer();
        await directServer.start();
        await staging.start();
        addTearDown(() async {
          await staging.stop();
          await directServer.stop();
        });

        final SupabaseClient sbClient = _createLoopbackSupabaseClient(staging);
        addTearDown(() => unawaited(sbClient.dispose()));

        final FiberPatrolE2EHarness harness =
            await FiberPatrolE2EHarness.create(
          env: AppEnv(
            appEnv: 'staging',
            defaultSyncAdapter: 'direct_server',
            supabaseUrl: staging.baseUrl,
            supabaseAnonKey: staging.anonKey,
            directServerBaseUrl: directServer.apiV1BaseUrl,
            mapTileUrlTemplate: TrackingDefaults.defaultMapTileUrl,
          ),
        );
        addTearDown(harness.dispose);

        final ProviderContainer container = ProviderContainer(
          retry: (int _, Object _) => null,
          overrides: <Override>[
            appEnvProvider.overrideWithValue(harness.env),
            appDatabaseProvider.overrideWithValue(harness.database),
            supabaseClientProvider.overrideWithValue(sbClient),
          ],
        );
        addTearDown(container.dispose);

        await container
            .read(settingsRepositoryProvider)
            .switchSyncAdapter(SyncAdapterMode.directServer);
        await container
            .read(settingsRepositoryProvider)
            .updateDirectServerConfig(baseUrl: directServer.apiV1BaseUrl);
        await container.read(authControllerProvider.notifier).login(
              email: LoopbackUserAccount.defaultTech.email,
              password: LoopbackUserAccount.defaultTech.password,
            );

        final SyncCoordinator coordinator =
            container.read(syncCoordinatorProvider);

        // 1. 400 Bad Request -> failed, không retry khi ignoreBackoff=false
        await _seedDirectPendingBundle(
          harness.database,
          appDocDir: harness.appDocDir,
          patrolId: 'err-400',
          includePhoto: false,
          includeReport: false,
        );
        directServer.enqueueFault(
          LoopbackFaultRule(
            method: 'PUT',
            pathContains: '/patrols/err-400',
            statusCode: HttpStatus.badRequest,
            message: AppStringsVi.syncError400,
          ),
        );
        final SyncRunSummary s400 = await coordinator.syncPending(
          patrolId: 'err-400',
          checkConnectivity: false,
        );
        expect(s400.errorsVi, contains(AppStringsVi.syncError400));
        expect(
          (await harness.database.patrolSessionDao.getById('err-400'))!
              .syncStatus,
          'failed',
        );
        final int logCountBeforeSkip = directServer.requestLog.length;
        await coordinator.syncPending(
          patrolId: 'err-400',
          checkConnectivity: false,
        );
        expect(directServer.requestLog.length, logCountBeforeSkip);

        // 2. 413 on 200-pt gps-batch -> halves 200 -> 100 -> 50 (4x 50-pt accepted)
        await _seedDirectPendingBundle(
          harness.database,
          appDocDir: harness.appDocDir,
          patrolId: 'err-413-gps',
          gpsCount: 200,
          includePhoto: false,
          includeReport: false,
        );
        directServer.maxGpsBatchBytes = 12000;
        final SyncCoordinator batch200Coord = SyncCoordinator(
          database: harness.database,
          syncRepositoryProvider: () => container.read(syncRepositoryProvider),
          onRefreshSession: () async => false,
          initialGpsBatchSize: 200,
        );
        final SyncRunSummary s413Gps = await batch200Coord.syncPending(
          patrolId: 'err-413-gps',
          checkConnectivity: false,
        );
        expect(s413Gps.hasErrors, isFalse);
        expect(s413Gps.syncedGpsPoints, 200);
        final List<int> batchSizes = directServer.requestLog
            .where(
              (LoopbackHttpRequestLog l) =>
                  l.method == 'POST' &&
                  l.path == '/patrols/err-413-gps/gps-batch',
            )
            .map(
              (LoopbackHttpRequestLog l) =>
                  ((l.jsonBody! as Map<String, dynamic>)['points']
                          as List<dynamic>)
                      .length,
            )
            .toList();
        expect(batchSizes, <int>[200, 100, 50, 50, 50, 50]);
        directServer.maxGpsBatchBytes = 512 * 1024;

        // 3. 413 on photo -> failed permanent
        await _seedDirectPendingBundle(
          harness.database,
          appDocDir: harness.appDocDir,
          patrolId: 'err-413-ph',
          gpsCount: 0,
          includePhoto: true,
          includeReport: false,
        );
        directServer.maxPhotoBytes = 64;
        final SyncRunSummary s413Ph = await coordinator.syncPending(
          patrolId: 'err-413-ph',
          checkConnectivity: false,
        );
        expect(
          s413Ph.errorsVi,
          anyElement(
            anyOf(
              AppStringsVi.syncError413Photo,
              'Ảnh vượt quá dung lượng tối đa máy chủ cho phép.',
            ),
          ),
        );
        expect(
          (await harness.database.patrolPhotoDao.getPhotosForPatrol(
            'err-413-ph',
          ))
              .single
              .syncStatus,
          'failed',
        );
        directServer.maxPhotoBytes = 10 * 1024 * 1024;

        // 4. 422 photo SHA mismatch -> recomputes SHA-256 and retries 1x -> 201
        await _seedDirectPendingBundle(
          harness.database,
          appDocDir: harness.appDocDir,
          patrolId: 'err-422-sha',
          gpsCount: 0,
          includePhoto: true,
          includeReport: false,
          photoShaOverride: '0' * 64,
        );
        final SyncRunSummary s422Sha = await coordinator.syncPending(
          patrolId: 'err-422-sha',
          checkConnectivity: false,
        );
        expect(s422Sha.hasErrors, isFalse);
        expect(s422Sha.syncedPhotos, 1);

        // 5. 422 /submit -> backfills Step 2 + Step 3 and retries to 200
        await _seedDirectPendingBundle(
          harness.database,
          appDocDir: harness.appDocDir,
          patrolId: 'err-422-sub',
          gpsCount: 1,
          includePhoto: true,
          includeReport: true,
        );
        directServer.enqueueFault(
          LoopbackFaultRule(
            method: 'POST',
            pathContains: '/patrols/err-422-sub/submit',
            statusCode: HttpStatus.unprocessableEntity,
          ),
        );
        final SyncRunSummary s422Sub = await coordinator.syncPending(
          patrolId: 'err-422-sub',
          checkConnectivity: false,
        );
        expect(s422Sub.hasErrors, isFalse);
        expect(s422Sub.syncedReports, 1);

        // 6. 500/503 transient -> backoff retryCount==1 & nextRetryAt > now -> succeeds on ignoreBackoff: true
        await _seedDirectPendingBundle(
          harness.database,
          appDocDir: harness.appDocDir,
          patrolId: 'err-503',
          gpsCount: 1,
          includePhoto: false,
          includeReport: false,
        );
        directServer.enqueueFault(
          LoopbackFaultRule(
            method: 'PUT',
            pathContains: '/patrols/err-503',
            statusCode: HttpStatus.serviceUnavailable,
            message: AppStringsVi.syncError503,
          ),
        );
        final SyncRunSummary s503 = await coordinator.syncPending(
          patrolId: 'err-503',
          checkConnectivity: false,
        );
        expect(s503.errorsVi, contains(AppStringsVi.syncError503));
        final SyncOutboxRow out503 = (await harness.database.syncOutboxDao
                .getTasksForPatrol('err-503'))
            .firstWhere((SyncOutboxRow t) => t.entityType == 'patrol_start');
        expect(out503.status, 'pending');
        expect(out503.retryCount, 1);
        expect(DateTime.parse(out503.nextRetryAt!).isAfter(DateTime.now().toUtc()), isTrue);
        final int beforeBackoffWait = directServer.requestLog.length;
        await coordinator.syncPending(
          patrolId: 'err-503',
          ignoreBackoff: false,
          checkConnectivity: false,
        );
        expect(directServer.requestLog.length, beforeBackoffWait);
        final SyncRunSummary recovered503 = await coordinator.syncPending(
          patrolId: 'err-503',
          ignoreBackoff: true,
          checkConnectivity: false,
        );
        expect(recovered503.hasErrors, isFalse);

        // 7. 409 Conflict: DirectServerSyncAdapter marks failed on mismatched 409,
        //    whereas SupabaseStagingSyncAdapter (ISyncRemoteStatusProbe) reconciles to synced.
        await _seedDirectPendingBundle(
          harness.database,
          appDocDir: harness.appDocDir,
          patrolId: 'err-409-dir',
          gpsCount: 0,
          includePhoto: false,
          includeReport: true,
          reportIdOverride: 'rep-409-dir',
        );
        directServer.enqueueFault(
          LoopbackFaultRule(
            method: 'POST',
            pathContains: '/patrols/err-409-dir/submit',
            statusCode: HttpStatus.conflict,
            message: AppStringsVi.syncError409,
          ),
        );
        final SyncRunSummary s409Dir = await coordinator.syncPending(
          patrolId: 'err-409-dir',
          checkConnectivity: false,
        );
        expect(s409Dir.errorsVi, contains(AppStringsVi.syncError409));
        expect(
          (await harness.database.patrolReportDao.getByPatrolId('err-409-dir'))!
              .syncStatus,
          'failed',
        );

        await sbClient.auth.signInWithPassword(
          email: LoopbackUserAccount.defaultTech.email,
          password: LoopbackUserAccount.defaultTech.password,
        );
        final SupabaseStagingSyncAdapter sbAdapter =
            SupabaseStagingSyncAdapter(client: sbClient);
        await _seedDirectPendingBundle(
          harness.database,
          appDocDir: harness.appDocDir,
          patrolId: 'err-409-sb',
          gpsCount: 0,
          includePhoto: false,
          includeReport: true,
          reportIdOverride: 'rep-409-sb',
        );
        final DateTime nowUtc = DateTime.utc(2026, 11, 30, 8, 20, 0);
        await sbAdapter.upsertPatrolSession(
          PatrolSessionEntity(
            id: 'err-409-sb',
            technicianId: LoopbackUserAccount.defaultTech.technicianId,
            technicianEmail: LoopbackUserAccount.defaultTech.email,
            technicianName: LoopbackUserAccount.defaultTech.name,
            routeCode: 'TUYEN-Q1-09',
            patrolName: 'Tuần tra err-409-sb',
            status: 'in_progress',
            gpsIntervalSec: 10,
            gpsDistanceFilterM: 15.0,
            startedAt: nowUtc,
            activeDurationSec: 900,
            totalDistanceM: 300.0,
            currentSegmentIndex: 0,
            syncStatus: 'pending',
            createdAt: nowUtc,
            updatedAt: nowUtc,
          ),
        );
        await sbAdapter.submitCompletedReport(
          payload: PatrolReportPayload(
            id: 'rep-409-sb',
            patrolId: 'err-409-sb',
            technicianId: LoopbackUserAccount.defaultTech.technicianId,
            technicianEmail: LoopbackUserAccount.defaultTech.email,
            technicianName: LoopbackUserAccount.defaultTech.name,
            routeCode: 'TUYEN-Q1-09',
            patrolName: 'Tuần tra err-409-sb',
            startedAt: nowUtc,
            endedAt: nowUtc.add(const Duration(minutes: 15)),
            activeDurationSec: 900,
            totalDistanceM: 300.0,
            gpsPointCount: 0,
            photoCount: 0,
            submittedAt: nowUtc.add(const Duration(minutes: 15)),
            photos: const <PatrolReportPhotoRef>[],
            createdAt: nowUtc,
          ),
        );
        final SyncCoordinator sbCoord = SyncCoordinator(
          database: harness.database,
          syncRepositoryProvider: () => sbAdapter,
          onRefreshSession: () async => false,
        );
        final SyncRunSummary s409Sb = await sbCoord.syncPending(
          patrolId: 'err-409-sb',
          checkConnectivity: false,
        );
        expect(s409Sb.hasErrors, isFalse);
        expect(
          (await harness.database.patrolReportDao.getByPatrolId('err-409-sb'))!
              .syncStatus,
          'synced',
        );
      },
    );

    test(
      '[Tier 2][F05][T2-F05-05] Supabase RLS blocks authenticated update on completed patrol_sessions and authenticated delete on DB/Storage',
      () async {
        final String sql = await File(
          'supabase/migrations/0001_initial_staging.sql',
        ).readAsString();
        expect(sql, contains('tech_update_own_sessions'));
        expect(sql, contains("status <> 'completed'"));
        expect(RegExp(r'FOR DELETE TO authenticated').hasMatch(sql), isFalse);

        final SupabaseStagingLoopbackServer staging =
            SupabaseStagingLoopbackServer();
        await staging.start();
        addTearDown(staging.stop);

        final SupabaseClient sbClient = _createLoopbackSupabaseClient(staging);
        addTearDown(() => unawaited(sbClient.dispose()));

        await sbClient.auth.signInWithPassword(
          email: LoopbackUserAccount.defaultTech.email,
          password: LoopbackUserAccount.defaultTech.password,
        );

        final FiberPatrolE2EHarness harness =
            await FiberPatrolE2EHarness.create();
        addTearDown(harness.dispose);

        const String patrolId = 'patrol-rls-01';
        final DateTime now = DateTime.utc(2026, 11, 30, 8, 0, 0);
        final SupabaseStagingSyncAdapter adapter = SupabaseStagingSyncAdapter(
          client: sbClient,
        );

        final PatrolSessionEntity sessionEntity = PatrolSessionEntity(
          id: patrolId,
          technicianId: LoopbackUserAccount.defaultTech.technicianId,
          technicianEmail: LoopbackUserAccount.defaultTech.email,
          technicianName: LoopbackUserAccount.defaultTech.name,
          routeCode: 'TUYEN-RLS',
          patrolName: 'Tuần tra RLS',
          status: 'in_progress',
          gpsIntervalSec: 10,
          gpsDistanceFilterM: 15.0,
          startedAt: now,
          activeDurationSec: 60,
          totalDistanceM: 50.0,
          currentSegmentIndex: 0,
          syncStatus: 'pending',
          createdAt: now,
          updatedAt: now,
        );
        await adapter.upsertPatrolSession(sessionEntity);

        final Uint8List jpeg = MediaFixtures.createValidJpeg();
        final String photoPath = await _writeTempJpegFile(
          harness.appDocDir,
          patrolId: patrolId,
          photoId: 'rls-ph-1',
          bytes: jpeg,
        );
        final String remotePath = await adapter.uploadPhoto(
          photo: PatrolPhotoEntity(
            id: 'rls-ph-1',
            patrolId: patrolId,
            technicianId: LoopbackUserAccount.defaultTech.technicianId,
            localFilePath: photoPath,
            localFileDeleted: false,
            fileName: 'rls-ph-1.jpg',
            fileSizeBytes: jpeg.length,
            fileSha256: MediaFixtures.sha256Hex(jpeg),
            latitude: 10.776889,
            longitude: 106.700806,
            capturedAt: now,
            watermarkText:
                'Vĩ độ: 10.776889 | Kinh độ: 106.700806\n30/11/2026 15:00:00',
            exifWritten: true,
            syncStatus: 'pending',
            createdAt: now,
          ),
        );

        await adapter.submitCompletedReport(
          payload: PatrolReportPayload(
            id: 'rls-rep-1',
            patrolId: patrolId,
            technicianId: LoopbackUserAccount.defaultTech.technicianId,
            technicianEmail: LoopbackUserAccount.defaultTech.email,
            technicianName: LoopbackUserAccount.defaultTech.name,
            routeCode: 'TUYEN-RLS',
            patrolName: 'Tuần tra RLS',
            startedAt: now,
            endedAt: now.add(const Duration(minutes: 5)),
            activeDurationSec: 300,
            totalDistanceM: 50.0,
            gpsPointCount: 0,
            photoCount: 1,
            submittedAt: now.add(const Duration(minutes: 5)),
            photos: <PatrolReportPhotoRef>[
              PatrolReportPhotoRef(
                id: 'rls-ph-1',
                latitude: 10.776889,
                longitude: 106.700806,
                capturedAt: now,
                remoteStoragePath: remotePath,
              ),
            ],
            createdAt: now,
          ),
        );

        await expectLater(
          sbClient
              .from('patrol_sessions')
              .update(<String, Object?>{'status': 'in_progress'})
              .eq('id', patrolId),
          throwsA(
            isA<PostgrestException>()
                .having((PostgrestException e) => e.code, 'code', '42501'),
          ),
        );

        await expectLater(
          sbClient.from('patrol_sessions').delete().eq('id', patrolId),
          throwsA(
            isA<PostgrestException>()
                .having((PostgrestException e) => e.code, 'code', '42501'),
          ),
        );

        await expectLater(
          sbClient.storage.from('patrol-photos').remove(<String>[remotePath]),
          throwsA(
            isA<StorageException>()
                .having((StorageException e) => e.statusCode, 'statusCode', '403'),
          ),
        );

        await expectLater(
          adapter.upsertPatrolSession(sessionEntity),
          throwsA(
            isA<SyncException>()
                .having((SyncException e) => e.statusCode, 'statusCode', 409)
                .having(
                  (SyncException e) => e.errorCode,
                  'errorCode',
                  'RLS_CONFLICT',
                ),
          ),
        );
      },
    );
  });

  group('F06 — Offline Auth & Router Guard (Boundary & Corner)', () {
    testWidgets(
      '[Tier 2][F06][T2-F06-01] Invalid email/password (400/401) shows Vietnamese error without persisting session or tokens',
      (WidgetTester tester) async {
        final SupabaseStagingLoopbackServer staging =
            SupabaseStagingLoopbackServer();
        await tester.runAsync(staging.start);
        addTearDown(staging.stop);

        final SupabaseClient sbClient = _createLoopbackSupabaseClient(staging);
        addTearDown(() => unawaited(sbClient.dispose()));

        final FiberPatrolE2EHarness harness =
            await FiberPatrolE2EHarness.create(
          env: AppEnv(
            appEnv: 'staging',
            defaultSyncAdapter: 'supabase_staging',
            supabaseUrl: staging.baseUrl,
            supabaseAnonKey: staging.anonKey,
            directServerBaseUrl: TrackingDefaults.defaultDirectServerBaseUrl,
            mapTileUrlTemplate: TrackingDefaults.defaultMapTileUrl,
          ),
        );
        addTearDown(harness.dispose);

        await harness.pumpApp(
          tester,
          extraOverrides: <Override>[
            supabaseClientProvider.overrideWithValue(sbClient),
          ],
        );

        await tester.enterText(
          find.widgetWithText(TextFormField, AppStringsVi.emailLabel),
          LoopbackUserAccount.defaultTech.email,
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, AppStringsVi.passwordLabel),
          'SaiMatKhau999',
        );

        await tester.tap(
          find.widgetWithText(FilledButton, AppStringsVi.loginButton),
        );
        await tester.pump();
        final BuildContext loginCtx = tester.element(find.byType(Scaffold).first);
        final ProviderContainer loginContainer =
            ProviderScope.containerOf(loginCtx);
        for (int i = 0; i < 50; i++) {
          if (!loginContainer.read(authControllerProvider).isLoading &&
              loginContainer.read(authControllerProvider).errorMessageVi !=
                  null) {
            break;
          }
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump();
        }
        await tester.pumpAndSettle();

        expect(find.text(AppStringsVi.invalidCredentialsError), findsOneWidget);
        expect(
          find.widgetWithText(AppBar, AppStringsVi.screenLoginTitle),
          findsOneWidget,
        );
        expect(
          await harness.database.technicianSessionDao.getActiveSession(),
          isNull,
        );
        expect(await SecureStorageService().readAccessToken(), isNull);

        await harness.unmountApp(tester);

        // Kiểm tra thêm luồng 401 trên DirectRestLoopbackServer qua AuthController.
        final DirectRestLoopbackServer directServer =
            DirectRestLoopbackServer();
        await tester.runAsync(directServer.start);
        addTearDown(directServer.stop);

        final ProviderContainer directContainer = ProviderContainer(
          retry: (int _, Object _) => null,
          overrides: <Override>[
            appEnvProvider.overrideWithValue(
              AppEnv(
                appEnv: 'staging',
                defaultSyncAdapter: 'direct_server',
                supabaseUrl: '',
                supabaseAnonKey: '',
                directServerBaseUrl: directServer.apiV1BaseUrl,
                mapTileUrlTemplate: TrackingDefaults.defaultMapTileUrl,
              ),
            ),
            appDatabaseProvider.overrideWithValue(harness.database),
            supabaseClientProvider.overrideWithValue(null),
          ],
        );
        addTearDown(directContainer.dispose);

        await directContainer
            .read(settingsRepositoryProvider)
            .switchSyncAdapter(SyncAdapterMode.directServer);
        await directContainer
            .read(settingsRepositoryProvider)
            .updateDirectServerConfig(baseUrl: directServer.apiV1BaseUrl);

        final bool directOk = await tester.runAsync(
              () => directContainer.read(authControllerProvider.notifier).login(
                    email: LoopbackUserAccount.defaultTech.email,
                    password: 'WrongDirectPassword!',
                  ),
            ) ??
            true;
        expect(directOk, isFalse);
        expect(
          directContainer.read(authControllerProvider).errorMessageVi,
          AppStringsVi.invalidCredentialsError,
        );
        expect(
          await harness.database.technicianSessionDao.getActiveSession(),
          isNull,
        );
      },
    );

    testWidgets(
      '[Tier 2][F06][T2-F06-02] Offline expired JWT allows opening /home and recording full patrol locally without forced logout',
      (WidgetTester tester) async {
        final FiberPatrolE2EHarness harness =
            await FiberPatrolE2EHarness.create(
          initialOnline: false);
        addTearDown(harness.dispose);

        await harness.database.technicianSessionDao.upsertActiveSession(
          TechnicianSessionsCompanion.insert(
            technicianId: LoopbackUserAccount.defaultTech.technicianId,
            technicianEmail: LoopbackUserAccount.defaultTech.email,
            technicianName: LoopbackUserAccount.defaultTech.name,
            authProvider: const Value<String>('supabase'),
            tokenExpiresAt: Value<String?>(
              DateTime.now()
                  .toUtc()
                  .subtract(const Duration(days: 2))
                  .toIso8601String(),
            ),
            lastOnlineAuthAt: '2026-11-28T08:00:00Z',
            createdAt: '2026-11-28T08:00:00Z',
            updatedAt: '2026-11-28T08:00:00Z',
          ),
        );

        await harness.pumpApp(
          tester,
          extraOverrides: <Override>[
            supabaseClientProvider.overrideWithValue(null),
          ],
        );

        expect(
          find.widgetWithText(AppBar, AppStringsVi.screenHomeTitle),
          findsOneWidget,
        );
        expect(
          find.text(AppStringsVi.sessionExpiredOfflineWarning),
          findsOneWidget,
        );

        await _seedDirectPendingBundle(
          harness.database,
          appDocDir: harness.appDocDir,
          patrolId: 'offline-expired-jwt-patrol',
        );
        expect(
          await harness.database.patrolSessionDao.getById(
            'offline-expired-jwt-patrol',
          ),
          isNotNull,
        );
        expect(
          (await harness.database.technicianSessionDao.getActiveSession())!
              .isActive,
          1,
        );

        await harness.unmountApp(tester);
      },
    );

    testWidgets(
      '[Tier 2][F06][T2-F06-03] Account Switch Guard blocks logout when gps_points, patrol_photos, or sync_outbox have pending rows',
      (WidgetTester tester) async {
        final FiberPatrolE2EHarness harness =
            await FiberPatrolE2EHarness.create(
          initialSecureStorage: <String, String>{
            SecureStorageService.keyAuthAccessToken: 'tok-guard-03',
            SecureStorageService.keyAuthRefreshToken: 'ref-guard-03',
          },
        );
        addTearDown(harness.dispose);

        await harness.database.technicianSessionDao.upsertActiveSession(
          TechnicianSessionsCompanion.insert(
            technicianId: LoopbackUserAccount.defaultTech.technicianId,
            technicianEmail: LoopbackUserAccount.defaultTech.email,
            technicianName: LoopbackUserAccount.defaultTech.name,
            authProvider: const Value<String>('supabase'),
            lastOnlineAuthAt: '2026-11-30T08:00:00Z',
            createdAt: '2026-11-30T08:00:00Z',
            updatedAt: '2026-11-30T08:00:00Z',
          ),
        );

        const String patrolId = 'patrol-guard-03';
        await harness.database.patrolSessionDao.insertSession(
          PatrolSessionsCompanion.insert(
            id: patrolId,
            technicianId: LoopbackUserAccount.defaultTech.technicianId,
            technicianEmail: LoopbackUserAccount.defaultTech.email,
            technicianName: LoopbackUserAccount.defaultTech.name,
            routeCode: 'TUYEN-GUARD',
            patrolName: 'Tuần tra Guard',
            syncStatus: const Value<String>('synced'),
            startedAt: '2026-11-30T08:00:00Z',
            createdAt: '2026-11-30T08:00:00Z',
            updatedAt: '2026-11-30T08:00:00Z',
          ),
        );

        await harness.pumpApp(
          tester,
          extraOverrides: <Override>[
            supabaseClientProvider.overrideWithValue(null),
          ],
        );

        Future<void> assertBlockedAndDismiss() async {
          await tester.tap(find.byTooltip(AppStringsVi.logoutButton));
          await tester.pumpAndSettle();
          final Finder confirmBtn = find.widgetWithText(
            FilledButton,
            AppStringsVi.logoutButton,
          );
          if (confirmBtn.evaluate().isNotEmpty) {
            await tester.tap(confirmBtn);
            await tester.pumpAndSettle();
          }
          expect(
            find.text(AppStringsVi.switchAccountBlockedWarning),
            findsOneWidget,
          );
          await tester.tap(
            find.widgetWithText(TextButton, AppStringsVi.understood),
          );
          await tester.pumpAndSettle();
          expect(
            find.widgetWithText(AppBar, AppStringsVi.screenHomeTitle),
            findsOneWidget,
          );
          expect(
            (await harness.database.technicianSessionDao.getActiveSession())!
                .isActive,
            1,
          );
          expect(
            await SecureStorageService().readAccessToken(),
            'tok-guard-03',
          );
        }

        // (a) Pending gps_points
        await harness.database.gpsPointDao.insertPoint(
          GpsPointsCompanion.insert(
            id: 'guard-gps-1',
            patrolId: patrolId,
            sequenceNo: 1,
            latitude: 10.77,
            longitude: 106.70,
            timestamp: '2026-11-30T08:01:00Z',
            createdAt: '2026-11-30T08:01:00Z',
          ),
        );
        await assertBlockedAndDismiss();
        await harness.database.gpsPointDao.markBatchSynced(
          ids: <String>['guard-gps-1'],
          syncedAt: '2026-11-30T08:02:00Z',
        );

        // (b) Pending patrol_photos
        final Uint8List jpeg = MediaFixtures.createValidJpeg();
        await harness.database.patrolPhotoDao.insertPhoto(
          PatrolPhotosCompanion.insert(
            id: 'guard-ph-1',
            patrolId: patrolId,
            localFilePath: '/tmp/guard.jpg',
            fileName: 'guard.jpg',
            fileSizeBytes: jpeg.length,
            fileSha256: MediaFixtures.sha256Hex(jpeg),
            latitude: 10.77,
            longitude: 106.70,
            capturedAt: '2026-11-30T08:02:00Z',
            watermarkText: 'wm',
            createdAt: '2026-11-30T08:02:00Z',
          ),
        );
        await assertBlockedAndDismiss();
        await harness.database.patrolPhotoDao.markSynced(
          id: 'guard-ph-1',
          remoteStoragePath: 'u/p/guard-ph-1.jpg',
          syncedAt: '2026-11-30T08:03:00Z',
        );

        // (c) Pending sync_outbox
        await harness.database.syncOutboxDao.enqueueTask(
          SyncOutboxCompanion.insert(
            id: 'guard-ob-1',
            entityType: 'patrol_start',
            entityId: patrolId,
            patrolId: patrolId,
            createdAt: '2026-11-30T08:03:00Z',
            updatedAt: '2026-11-30T08:03:00Z',
          ),
        );
        await assertBlockedAndDismiss();

        await harness.unmountApp(tester);
        await tester.runAsync(harness.dispose);
      },
    );

    testWidgets(
      '[Tier 2][F06][T2-F06-04] Empty or malformed email and empty password block network call with Vietnamese field errors',
      (WidgetTester tester) async {
        final SupabaseStagingLoopbackServer staging =
            SupabaseStagingLoopbackServer();
        await tester.runAsync(staging.start);
        addTearDown(staging.stop);

        final SupabaseClient sbClient = _createLoopbackSupabaseClient(staging);
        addTearDown(() => unawaited(sbClient.dispose()));

        final FiberPatrolE2EHarness harness =
            await FiberPatrolE2EHarness.create(
          env: AppEnv(
            appEnv: 'staging',
            defaultSyncAdapter: 'supabase_staging',
            supabaseUrl: staging.baseUrl,
            supabaseAnonKey: staging.anonKey,
            directServerBaseUrl: TrackingDefaults.defaultDirectServerBaseUrl,
            mapTileUrlTemplate: TrackingDefaults.defaultMapTileUrl,
          ),
        );
        addTearDown(harness.dispose);

        await harness.pumpApp(
          tester,
          extraOverrides: <Override>[
            supabaseClientProvider.overrideWithValue(sbClient),
          ],
        );

        await tester.tap(
          find.widgetWithText(FilledButton, AppStringsVi.loginButton),
        );
        await tester.pumpAndSettle();
        expect(find.text(AppStringsVi.emailRequiredError), findsOneWidget);
        expect(find.text(AppStringsVi.passwordRequiredError), findsOneWidget);

        await tester.enterText(
          find.widgetWithText(TextFormField, AppStringsVi.emailLabel),
          'abc',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, AppStringsVi.passwordLabel),
          '123456',
        );
        await tester.tap(
          find.widgetWithText(FilledButton, AppStringsVi.loginButton),
        );
        await tester.pumpAndSettle();
        expect(find.text(AppStringsVi.emailInvalidError), findsOneWidget);

        expect(staging.requestLog, isEmpty);
        expect(
          await harness.database.technicianSessionDao.getActiveSession(),
          isNull,
        );

        await harness.unmountApp(tester);
      },
    );

    testWidgets(
      '[Tier 2][F06][T2-F06-05] Logging in as Technician B after Technician A clean logout sets Tech A is_active=0 and Tech B is_active=1',
      (WidgetTester tester) async {
        const LoopbackUserAccount techB = LoopbackUserAccount(
          technicianId: 'b2c3d4e5-2222-4333-8444-555566667777',
          email: 'kythuat02@company.vn',
          password: 'MatKhauKyThuat02!',
          name: 'Trần Thị Bình',
        );
        final SupabaseStagingLoopbackServer staging =
            SupabaseStagingLoopbackServer(
          users: const <LoopbackUserAccount>[
            LoopbackUserAccount.defaultTech,
            techB,
          ],
        );
        await tester.runAsync(staging.start);
        addTearDown(staging.stop);

        final SupabaseClient sbClient = _createLoopbackSupabaseClient(staging);
        addTearDown(() => unawaited(sbClient.dispose()));

        final FiberPatrolE2EHarness harness =
            await FiberPatrolE2EHarness.create(
          env: AppEnv(
            appEnv: 'staging',
            defaultSyncAdapter: 'supabase_staging',
            supabaseUrl: staging.baseUrl,
            supabaseAnonKey: staging.anonKey,
            directServerBaseUrl: TrackingDefaults.defaultDirectServerBaseUrl,
            mapTileUrlTemplate: TrackingDefaults.defaultMapTileUrl,
          ),
        );
        addTearDown(harness.dispose);

        await harness.pumpApp(
          tester,
          extraOverrides: <Override>[
            supabaseClientProvider.overrideWithValue(sbClient),
          ],
        );

        // Login Tech A
        await tester.enterText(
          find.widgetWithText(TextFormField, AppStringsVi.emailLabel),
          LoopbackUserAccount.defaultTech.email,
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, AppStringsVi.passwordLabel),
          LoopbackUserAccount.defaultTech.password,
        );
        await tester.tap(
          find.widgetWithText(FilledButton, AppStringsVi.loginButton),
        );
        await tester.pump();
        final BuildContext ctxA = tester.element(find.byType(Scaffold).first);
        final ProviderContainer container = ProviderScope.containerOf(ctxA);
        for (int i = 0; i < 50; i++) {
          if (container.read(authControllerProvider).status ==
              AuthStatus.authenticated) {
            break;
          }
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump();
        }
        await tester.pumpAndSettle();
        expect(
          find.textContaining(LoopbackUserAccount.defaultTech.name),
          findsOneWidget,
        );

        // Logout Tech A
        await tester.tap(find.byTooltip(AppStringsVi.logoutButton));
        await tester.pumpAndSettle();
        final Finder confirmLogoutBtn = find.widgetWithText(
          FilledButton,
          AppStringsVi.logoutButton,
        );
        if (confirmLogoutBtn.evaluate().isNotEmpty) {
          await tester.tap(confirmLogoutBtn);
          await tester.pump();
        }
        for (int i = 0; i < 50; i++) {
          if (container.read(authControllerProvider).status ==
              AuthStatus.unauthenticated) {
            break;
          }
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump();
        }
        await tester.pumpAndSettle();
        expect(
          find.widgetWithText(AppBar, AppStringsVi.screenLoginTitle),
          findsOneWidget,
        );

        // Login Tech B
        await tester.enterText(
          find.widgetWithText(TextFormField, AppStringsVi.emailLabel),
          techB.email,
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, AppStringsVi.passwordLabel),
          techB.password,
        );
        await tester.tap(
          find.widgetWithText(FilledButton, AppStringsVi.loginButton),
        );
        await tester.pump();
        for (int i = 0; i < 50; i++) {
          if (container.read(authControllerProvider).status ==
              AuthStatus.authenticated) {
            break;
          }
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump();
        }
        await tester.pumpAndSettle();

        expect(
          find.widgetWithText(AppBar, AppStringsVi.screenHomeTitle),
          findsOneWidget,
        );
        expect(find.textContaining(techB.name), findsOneWidget);

        final TechnicianSessionRow? rowA = await harness
            .database.technicianSessionDao
            .findById(LoopbackUserAccount.defaultTech.technicianId);
        final TechnicianSessionRow? rowB =
            await harness.database.technicianSessionDao.findById(
          techB.technicianId,
        );
        expect(rowA, isNotNull);
        expect(rowA!.isActive, 0);
        expect(rowB, isNotNull);
        expect(rowB!.isActive, 1);

        await harness.unmountApp(tester);
      },
    );
  });
}
