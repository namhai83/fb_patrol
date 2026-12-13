import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' show IsolateNameServer;

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/isolate.dart';
import 'package:drift/native.dart';
import 'package:fiber_patrol/core/config/app_env.dart';
import 'package:fiber_patrol/core/config/sync_config_provider.dart';
import 'package:fiber_patrol/core/constants/app_strings_vi.dart';
import 'package:fiber_patrol/core/constants/tracking_defaults.dart';
import 'package:fiber_patrol/core/database/app_database.dart';
import 'package:fiber_patrol/core/database/connection/background_db_bridge.dart';
import 'package:fiber_patrol/core/database/connection/database_connection.dart';
import 'package:fiber_patrol/core/database/tables/patrol_sessions_table.dart';
import 'package:fiber_patrol/core/network/dio_client_factory.dart';
import 'package:fiber_patrol/core/network/supabase_client_provider.dart';
import 'package:fiber_patrol/core/security/secure_storage_service.dart';
import 'package:fiber_patrol/core/sync/application/sync_coordinator.dart';
import 'package:fiber_patrol/core/sync/data/adapters/direct_server_sync_adapter.dart';
import 'package:fiber_patrol/core/sync/data/adapters/supabase_staging_sync_adapter.dart';
import 'package:fiber_patrol/core/sync/data/mappers/sync_payload_mapper.dart';
import 'package:fiber_patrol/core/sync/domain/entities/sync_models.dart';
import 'package:fiber_patrol/core/sync/presentation/providers/sync_providers.dart';
import 'package:fiber_patrol/core/theme/app_theme.dart';
import 'package:fiber_patrol/features/auth/domain/entities/technician_entity.dart';
import 'package:fiber_patrol/features/auth/presentation/providers/auth_provider.dart';
import 'package:fiber_patrol/features/settings/data/repositories/settings_repository_impl.dart';
import 'package:fiber_patrol/routing/app_router.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:xml/xml.dart';

import 'support/e2e_harness.dart';
import 'support/loopback_servers.dart';
import 'support/media_fixtures.dart';

class _InMemoryAssetBundle extends CachingAssetBundle {
  _InMemoryAssetBundle(this._assets);

  final Map<String, String> _assets;

  @override
  Future<ByteData> load(String key) async {
    final String? val = _assets[key];
    if (val == null) {
      throw FlutterError('Asset not found: $key');
    }
    final Uint8List bytes = Uint8List.fromList(utf8.encode(val));
    return ByteData.sublistView(bytes);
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

List<int> _buildDirectPhotoMultipart({
  required String boundary,
  required Uint8List jpegBytes,
  required Map<String, Object?> metadata,
}) {
  final BytesBuilder builder = BytesBuilder(copy: false);
  builder.add(
    utf8.encode(
      '--$boundary\r\n'
      'Content-Disposition: form-data; name="file"; filename="photo.jpg"\r\n'
      'Content-Type: image/jpeg\r\n\r\n',
    ),
  );
  builder.add(jpegBytes);
  builder.add(
    utf8.encode(
      '\r\n--$boundary\r\n'
      'Content-Disposition: form-data; name="metadata"\r\n'
      'Content-Type: application/json\r\n\r\n'
      '${jsonEncode(metadata)}\r\n'
      '--$boundary--\r\n',
    ),
  );
  return builder.takeBytes();
}

List<int> _buildSupabaseStorageMultipart({
  required String boundary,
  required Uint8List jpegBytes,
  String contentType = 'image/jpeg',
}) {
  final BytesBuilder builder = BytesBuilder(copy: false);
  builder.add(
    utf8.encode(
      '--$boundary\r\n'
      'Content-Disposition: form-data; name="cacheControl"\r\n\r\n'
      '3600\r\n'
      '--$boundary\r\n'
      'Content-Disposition: form-data; name=""\r\n'
      'Content-Type: $contentType\r\n\r\n',
    ),
  );
  builder.add(jpegBytes);
  builder.add(utf8.encode('\r\n--$boundary--\r\n'));
  return builder.takeBytes();
}

Map<String, XmlElement> _parsePlistDict(XmlElement dict) {
  final Map<String, XmlElement> out = <String, XmlElement>{};
  final List<XmlElement> children = dict.childElements.toList();
  for (int i = 0; i + 1 < children.length; i++) {
    if (children[i].name.local == 'key') {
      out[children[i].innerText.trim()] = children[i + 1];
      i += 1;
    }
  }
  return out;
}

Future<void> _cleanupDriftIsolatePort([
  String portName = TrackingDefaults.dbIsolatePortName,
]) async {
  final SendPort? port = IsolateNameServer.lookupPortByName(portName);
  if (port != null) {
    try {
      await DriftIsolate.fromConnectPort(port).shutdownAll();
    } catch (_) {
      // Bỏ qua nếu cổng đã chết trước đó.
    }
    IsolateNameServer.removePortNameMapping(portName);
  }
}

Future<void> _runWriteSingleGpsPointInIsolate(String dbPath, String patrolId) {
  return Isolate.run(
    () => _writeSingleGpsPointInIsolate(dbPath: dbPath, patrolId: patrolId),
  );
}

Future<void> _writeSingleGpsPointInIsolate({
  required String dbPath,
  required String patrolId,
}) async {
  final DatabaseConnection bgConn = await connectOrSpawnDriftIsolate(
    dbPath: dbPath,
  );
  final AppDatabase bgDb = AppDatabase(bgConn);
  try {
    await bgDb.gpsPointDao.insertPointAndUpdatePatrol(
      point: GpsPointsCompanion.insert(
        id: 'iso-pt-1',
        patrolId: patrolId,
        sequenceNo: 1,
        latitude: 10.776889,
        longitude: 106.700806,
        timestamp: '2026-11-30T08:00:10Z',
        createdAt: '2026-11-30T08:00:10Z',
      ),
      deltaDistanceM: 25.5,
      activeDurationSec: 10,
      updatedAt: '2026-11-30T08:00:10Z',
    );
  } finally {
    await bgDb.close();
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

Future<void> _seedPatrolBundleForSync(
  AppDatabase db, {
  required Directory appDocDir,
  required String patrolId,
  String technicianId = 'a1b2c3d4-1111-4222-8333-444455556666',
  String technicianEmail = 'kythuat01@company.vn',
  String technicianName = 'Nguyễn Văn An',
  String status = 'ended_local',
  String photoId = 'photo-t1-01',
  String reportId = 'report-t1-01',
}) async {
  const String startedAt = '2026-11-30T08:00:00Z';
  const String endedAt = '2026-11-30T08:15:00Z';
  const String nowIso = '2026-11-30T08:15:05Z';

  await db.patrolSessionDao.insertSession(
    PatrolSessionsCompanion.insert(
      id: patrolId,
      technicianId: technicianId,
      technicianEmail: technicianEmail,
      technicianName: technicianName,
      routeCode: 'TUYEN-Q1-09',
      patrolName: 'Tuần tra $patrolId',
      status: Value<String>(status),
      startedAt: startedAt,
      endedAt: const Value<String?>(endedAt),
      activeDurationSec: const Value<int>(900),
      totalDistanceM: const Value<double>(420.5),
      createdAt: startedAt,
      updatedAt: nowIso,
    ),
  );

  await db.gpsPointDao.insertBatch(<GpsPointsCompanion>[
    GpsPointsCompanion.insert(
      id: '$patrolId-gps-1',
      patrolId: patrolId,
      sequenceNo: 1,
      latitude: 10.776889,
      longitude: 106.700806,
      altitude: const Value<double>(10.0),
      accuracy: const Value<double>(4.2),
      speed: const Value<double>(1.5),
      timestamp: '2026-11-30T08:01:00Z',
      createdAt: '2026-11-30T08:01:00Z',
    ),
    GpsPointsCompanion.insert(
      id: '$patrolId-gps-2',
      patrolId: patrolId,
      sequenceNo: 2,
      latitude: 10.777500,
      longitude: 106.701200,
      altitude: const Value<double>(11.0),
      accuracy: const Value<double>(4.5),
      speed: const Value<double>(1.8),
      timestamp: '2026-11-30T08:02:00Z',
      createdAt: '2026-11-30T08:02:00Z',
    ),
  ]);

  final Uint8List jpegBytes = MediaFixtures.createValidJpeg();
  final String photoPath = await _writeTempJpegFile(
    appDocDir,
    patrolId: patrolId,
    photoId: photoId,
    bytes: jpegBytes,
  );
  await db.patrolPhotoDao.insertPhoto(
    PatrolPhotosCompanion.insert(
      id: photoId,
      patrolId: patrolId,
      localFilePath: photoPath,
      fileName: '$photoId.jpg',
      fileSizeBytes: jpegBytes.length,
      fileSha256: MediaFixtures.sha256Hex(jpegBytes),
      latitude: 10.777500,
      longitude: 106.701200,
      altitude: const Value<double?>(11.0),
      capturedAt: '2026-11-30T08:03:00Z',
      watermarkText:
          'Vĩ độ: 10.777500 | Kinh độ: 106.701200\n30/11/2026 15:03:00',
      note: const Value<String?>('Kiểm tra cột số 5'),
      createdAt: '2026-11-30T08:03:00Z',
    ),
  );

  await db.patrolReportDao.upsertReportFromPatrolSnapshot(
    reportId: reportId,
    patrolId: patrolId,
    summaryNote: 'Hoàn thành tuyến bình thường',
    utcNow: nowIso,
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
  await db.syncOutboxDao.enqueueTask(
    SyncOutboxCompanion.insert(
      id: 'out-gps-$patrolId',
      entityType: 'gps_batch',
      entityId: patrolId,
      patrolId: patrolId,
      createdAt: '2026-11-30T08:02:01Z',
      updatedAt: '2026-11-30T08:02:01Z',
    ),
  );
  await db.syncOutboxDao.enqueueTask(
    SyncOutboxCompanion.insert(
      id: 'out-photo-$patrolId',
      entityType: 'photo',
      entityId: photoId,
      patrolId: patrolId,
      createdAt: '2026-11-30T08:03:01Z',
      updatedAt: '2026-11-30T08:03:01Z',
    ),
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

void main() {
  setUpAll(FiberPatrolE2EHarness.ensureLoopbackHttpOverrides);

  group('F01 — Foundation & Platform Setup', () {
    testWidgets(
      '[Tier 1][F01][T1-F01-01] App boots with vi_VN locale, Material theme, and ProviderScope(retry: null)',
      (WidgetTester tester) async {
        final FiberPatrolE2EHarness harness =
            await FiberPatrolE2EHarness.create();
        addTearDown(harness.dispose);

        await harness.pumpApp(tester);

        final MaterialApp app =
            tester.widget<MaterialApp>(find.byType(MaterialApp));
        expect(app.locale, const Locale('vi', 'VN'));
        expect(app.supportedLocales, contains(const Locale('vi', 'VN')));
        expect(app.title, AppStringsVi.appTitle);
        expect(app.debugShowCheckedModeBanner, isFalse);
        expect(app.theme?.colorScheme.primary, AppTheme.primaryBlue);

        final BuildContext scaffoldCtx =
            tester.element(find.byType(Scaffold).first);
        expect(Localizations.localeOf(scaffoldCtx), const Locale('vi', 'VN'));

        final ProviderScope scope =
            tester.widget<ProviderScope>(find.byType(ProviderScope));
        expect(scope.retry, isNotNull);
        expect(scope.retry!(0, Exception('probe')), isNull);
        expect(tester.takeException(), isNull);
        await harness.unmountApp(tester);
      },
    );

    test(
      '[Tier 1][F01][T1-F01-02] All required bundled font, marker icons, and default_env.json assets resolve cleanly',
      () async {
        TestWidgetsFlutterBinding.ensureInitialized();

        final ByteData fontData =
            await rootBundle.load('assets/fonts/Roboto-Medium.ttf');
        expect(fontData.lengthInBytes, greaterThan(1000));

        const List<String> iconPaths = <String>[
          'assets/icons/marker_pole.png',
          'assets/icons/marker_splice.png',
          'assets/icons/marker_station.png',
          'assets/icons/marker_photo.png',
        ];
        for (final String path in iconPaths) {
          final ByteData iconData = await rootBundle.load(path);
          final Uint8List bytes = iconData.buffer.asUint8List();
          expect(bytes.length, greaterThan(8), reason: path);
          expect(
            bytes.sublist(0, 4),
            equals(<int>[0x89, 0x50, 0x4E, 0x47]),
            reason: '$path phải là tệp PNG hợp lệ',
          );
        }

        final String envRaw =
            await rootBundle.loadString('assets/config/default_env.json');
        final Object? decoded = jsonDecode(envRaw);
        expect(decoded, isA<Map<String, dynamic>>());
        final Map<String, dynamic> envMap = decoded! as Map<String, dynamic>;
        expect(envMap['APP_ENV'], 'staging');
        expect(envMap['DEFAULT_SYNC_ADAPTER'], 'supabase_staging');
      },
    );

    test(
      '[Tier 1][F01][T1-F01-03] AndroidManifest.xml and Info.plist declare required background location, camera, and Vietnamese usage descriptions',
      () async {
        final File manifestFile =
            File('android/app/src/main/AndroidManifest.xml');
        final File plistFile = File('ios/Runner/Info.plist');
        expect(manifestFile.existsSync(), isTrue);
        expect(plistFile.existsSync(), isTrue);

        final XmlDocument manifestDoc =
            XmlDocument.parse(await manifestFile.readAsString());
        final Set<String> permissions = manifestDoc
            .findAllElements('uses-permission')
            .map((XmlElement el) => el.getAttribute('android:name') ?? '')
            .toSet();

        const List<String> requiredPermissions = <String>[
          'android.permission.INTERNET',
          'android.permission.ACCESS_NETWORK_STATE',
          'android.permission.ACCESS_FINE_LOCATION',
          'android.permission.ACCESS_COARSE_LOCATION',
          'android.permission.ACCESS_BACKGROUND_LOCATION',
          'android.permission.FOREGROUND_SERVICE',
          'android.permission.FOREGROUND_SERVICE_LOCATION',
          'android.permission.WAKE_LOCK',
          'android.permission.POST_NOTIFICATIONS',
          'android.permission.CAMERA',
          'android.permission.REQUEST_IGNORE_BATTERY_OPTIMIZATIONS',
        ];
        for (final String perm in requiredPermissions) {
          expect(permissions, contains(perm));
        }

        final List<XmlElement> services = manifestDoc
            .findAllElements('service')
            .where(
              (XmlElement el) =>
                  el.getAttribute('android:name') ==
                  'com.pravera.flutter_foreground_task.service.ForegroundService',
            )
            .toList();
        expect(services, hasLength(1));
        expect(
          services.first.getAttribute('android:foregroundServiceType'),
          'location',
        );

        final XmlDocument plistDoc =
            XmlDocument.parse(await plistFile.readAsString());
        final XmlElement rootDict = plistDoc.rootElement.childElements.first;
        final Map<String, XmlElement> plistMap = _parsePlistDict(rootDict);

        final List<String> bgModes = plistMap['UIBackgroundModes']!
            .findElements('string')
            .map((XmlElement e) => e.innerText.trim())
            .toList();
        expect(bgModes, containsAll(<String>['location', 'fetch']));

        for (final String key in const <String>[
          'NSLocationWhenInUseUsageDescription',
          'NSLocationAlwaysAndWhenInUseUsageDescription',
          'NSCameraUsageDescription',
        ]) {
          final String description = plistMap[key]!.innerText.trim();
          expect(description, isNotEmpty, reason: key);
          expect(description, contains('FiberPatrol'));
        }
      },
    );

    test(
      '[Tier 1][F01][T1-F01-04] AppEnv resolves default_env.json defaults including MAP_TILE_URL_TEMPLATE and DEFAULT_TILE_URL',
      () async {
        TestWidgetsFlutterBinding.ensureInitialized();

        final AppEnv env = await AppEnv.load();
        expect(env.appEnv, 'staging');
        expect(env.defaultSyncAdapter, 'supabase_staging');
        expect(env.isSupabaseConfigured, isFalse);
        expect(
          env.directServerBaseUrl,
          'https://patrol-api.internal.vn/api/v1',
        );
        expect(
          env.mapTileUrlTemplate,
          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
        );

        final _InMemoryAssetBundle customBundle = _InMemoryAssetBundle(
          <String, String>{
            'assets/config/default_env.json': jsonEncode(<String, String>{
              'DEFAULT_TILE_URL': 'https://tiles.internal.vn/{z}/{x}/{y}.png',
              'DEFAULT_SYNC_ADAPTER': 'direct_server',
            }),
          },
        );
        final AppEnv customEnv = await AppEnv.load(bundle: customBundle);
        expect(customEnv.defaultSyncAdapter, 'direct_server');
        expect(
          customEnv.mapTileUrlTemplate,
          'https://tiles.internal.vn/{z}/{x}/{y}.png',
        );
      },
    );

    testWidgets(
      '[Tier 1][F01][T1-F01-05] AppStringsVi and rendered initial app shell expose 100% Vietnamese titles and labels without English fallback',
      (WidgetTester tester) async {
        const List<String> requiredVietnameseLabels = <String>[
          AppStringsVi.appTitle,
          AppStringsVi.screenLoginTitle,
          AppStringsVi.screenHomeTitle,
          AppStringsVi.screenActivePatrolTitle,
          AppStringsVi.screenCameraTitle,
          AppStringsVi.screenPhotoManagerTitle,
          AppStringsVi.screenSummaryTitle,
          AppStringsVi.screenSettingsTitle,
          AppStringsVi.screenHistoryTitle,
          AppStringsVi.fgChannelName,
          AppStringsVi.submitReportButton,
          AppStringsVi.syncPhotosNowButton,
        ];
        for (final String label in requiredVietnameseLabels) {
          expect(label.trim(), isNotEmpty);
        }

        final FiberPatrolE2EHarness harness =
            await FiberPatrolE2EHarness.create();
        addTearDown(harness.dispose);
        await harness.pumpApp(tester);

        final List<String> renderedTexts = tester
            .widgetList<Text>(find.byType(Text))
            .map((Text t) => t.data ?? '')
            .where((String s) => s.isNotEmpty)
            .toList();
        expect(renderedTexts, isNotEmpty);
        expect(
          renderedTexts.any((String s) => s.contains(AppStringsVi.appName)),
          isTrue,
        );

        const List<String> bannedEnglishFallbacks = <String>[
          'Error',
          'Loading',
          'Login',
          'Settings',
          'Exception',
        ];
        for (final String text in renderedTexts) {
          for (final String banned in bannedEnglishFallbacks) {
            expect(text.contains(banned), isFalse, reason: 'Found "$banned" in "$text"');
          }
        }
        await harness.unmountApp(tester);
      },
    );
  });

  group('F02 — Backend Staging & Mock Server', () {
    test(
      '[Tier 1][F02][T1-F02-01] DirectRestLoopbackServer GET /health returns 200 ok matching mock_server contract',
      () async {
        final DirectRestLoopbackServer server = DirectRestLoopbackServer();
        await server.start();
        addTearDown(server.stop);

        final HttpClient client = HttpClient();
        addTearDown(() => client.close(force: true));

        final File mockServerFile =
            File('mock_server/lib/src/mock_direct_server.dart');
        expect(mockServerFile.existsSync(), isTrue);
        final String mockSource = await mockServerFile.readAsString();
        expect(mockSource, contains("'service': 'fiberpatrol-internal-api'"));

        for (final String endpoint in <String>[
          '${server.baseUrl}/health',
          '${server.apiV1BaseUrl}/health',
        ]) {
          final ({
            int statusCode,
            Map<String, String> headers,
            Uint8List body,
          }) res = await _sendHttp(client, 'GET', endpoint);
          expect(res.statusCode, HttpStatus.ok);
          final Map<String, dynamic> json =
              jsonDecode(utf8.decode(res.body)) as Map<String, dynamic>;
          expect(json['status'], 'ok');
          expect(json['service'], 'fiberpatrol-internal-api');
          expect(json['version'], '1.0.0');
          expect(DateTime.tryParse(json['server_time'] as String), isNotNull);
        }
      },
    );

    test(
      '[Tier 1][F02][T1-F02-02] Supabase DDL and Staging loopback enforce 4 tables, patrol-photos 10MB JPEG bucket, and RLS immutability',
      () async {
        final File sqlFile =
            File('supabase/migrations/0001_initial_staging.sql');
        expect(sqlFile.existsSync(), isTrue);
        final String sql = await sqlFile.readAsString();

        for (final String table in const <String>[
          'public.patrol_sessions',
          'public.gps_points',
          'public.patrol_photos',
          'public.patrol_reports',
        ]) {
          expect(sql, contains('CREATE TABLE IF NOT EXISTS $table'));
        }
        expect(sql, contains("'patrol-photos'"));
        expect(sql, contains('10485760'));
        expect(sql, contains("ARRAY['image/jpeg']"));
        expect(RegExp(r'CREATE POLICY ').allMatches(sql).length, 14);
        expect(RegExp(r'FOR DELETE TO authenticated').hasMatch(sql), isFalse);

        final SupabaseStagingLoopbackServer staging =
            SupabaseStagingLoopbackServer();
        await staging.start();
        addTearDown(staging.stop);

        final HttpClient client = HttpClient();
        addTearDown(() => client.close(force: true));

        final String techToken =
            staging.mintAuthenticatedToken(LoopbackUserAccount.defaultTech);
        final Map<String, String> authHeaders = <String, String>{
          'Authorization': 'Bearer $techToken',
          'apikey': staging.anonKey,
        };

        // Upload valid JPEG into own folder with x-upsert: true -> 200 {"Key": ...}
        final Uint8List jpeg = MediaFixtures.createValidJpeg();
        final String objectPath =
            '${LoopbackUserAccount.defaultTech.technicianId}/patrol-01/photo-01.jpg';
        final List<int> multipartBody = _buildSupabaseStorageMultipart(
          boundary: 'sbBoundary123',
          jpegBytes: jpeg,
        );
        final ({
          int statusCode,
          Map<String, String> headers,
          Uint8List body,
        }) uploadOk = await _sendHttp(
          client,
          'POST',
          '${staging.baseUrl}/storage/v1/object/patrol-photos/$objectPath',
          headers: <String, String>{
            ...authHeaders,
            'x-upsert': 'true',
            'Content-Type': 'multipart/form-data; boundary=sbBoundary123',
          },
          body: multipartBody,
        );
        expect(uploadOk.statusCode, HttpStatus.ok);
        final Map<String, dynamic> uploadJson =
            jsonDecode(utf8.decode(uploadOk.body)) as Map<String, dynamic>;
        expect(uploadJson['Key'], 'patrol-photos/$objectPath');

        // Reject non-JPEG mime type -> 415
        final ({
          int statusCode,
          Map<String, String> headers,
          Uint8List body,
        }) nonJpeg = await _sendHttp(
          client,
          'POST',
          '${staging.baseUrl}/storage/v1/object/patrol-photos/$objectPath',
          headers: <String, String>{
            ...authHeaders,
            'x-upsert': 'true',
            'Content-Type': 'image/png',
          },
          body: <int>[1, 2, 3, 4],
        );
        expect(nonJpeg.statusCode, HttpStatus.unsupportedMediaType);

        // Reject >10MB JPEG -> 413
        staging.maxStorageObjectBytes = 64;
        final ({
          int statusCode,
          Map<String, String> headers,
          Uint8List body,
        }) tooBig = await _sendHttp(
          client,
          'POST',
          '${staging.baseUrl}/storage/v1/object/patrol-photos/$objectPath',
          headers: <String, String>{
            ...authHeaders,
            'x-upsert': 'true',
            'Content-Type': 'image/jpeg',
          },
          body: jpeg,
        );
        expect(tooBig.statusCode, HttpStatus.requestEntityTooLarge);
        staging.maxStorageObjectBytes = 10 * 1024 * 1024;

        // authenticated DELETE on Storage & DB is forbidden (403)
        final ({
          int statusCode,
          Map<String, String> headers,
          Uint8List body,
        }) delStorage = await _sendHttp(
          client,
          'DELETE',
          '${staging.baseUrl}/storage/v1/object/patrol-photos/$objectPath',
          headers: authHeaders,
        );
        expect(delStorage.statusCode, HttpStatus.forbidden);

        // Create completed session, then verify authenticated PATCH is blocked (403)
        const String patrolId = '11111111-1111-4111-8111-111111111111';
        await _sendHttp(
          client,
          'POST',
          '${staging.baseUrl}/rest/v1/patrol_sessions?on_conflict=id',
          headers: <String, String>{
            ...authHeaders,
            'Content-Type': 'application/json',
          },
          body: utf8.encode(
            jsonEncode(<String, Object?>{
              'id': patrolId,
              'technician_id': LoopbackUserAccount.defaultTech.technicianId,
              'technician_email': LoopbackUserAccount.defaultTech.email,
              'technician_name': LoopbackUserAccount.defaultTech.name,
              'route_code': 'TUYEN-Q1-09',
              'patrol_name': 'Tuần tra Q1',
              'status': 'completed',
              'started_at': '2026-11-30T08:00:00Z',
            }),
          ),
        );

        final ({
          int statusCode,
          Map<String, String> headers,
          Uint8List body,
        }) patchCompleted = await _sendHttp(
          client,
          'PATCH',
          '${staging.baseUrl}/rest/v1/patrol_sessions?id=eq.$patrolId',
          headers: <String, String>{
            ...authHeaders,
            'Content-Type': 'application/json',
          },
          body: utf8.encode(jsonEncode(<String, Object?>{'status': 'in_progress'})),
        );
        expect(patchCompleted.statusCode, HttpStatus.forbidden);
      },
    );

    test(
      '[Tier 1][F02][T1-F02-03] DirectRestLoopbackServer 7-endpoint patrol lifecycle accepts valid payloads and returns 200/201',
      () async {
        final DirectRestLoopbackServer server = DirectRestLoopbackServer();
        await server.start();
        addTearDown(server.stop);

        final HttpClient client = HttpClient();
        addTearDown(() => client.close(force: true));

        // 1. POST /auth/login
        final ({
          int statusCode,
          Map<String, String> headers,
          Uint8List body,
        }) loginRes = await _sendHttp(
          client,
          'POST',
          '${server.apiV1BaseUrl}/auth/login',
          headers: <String, String>{'Content-Type': 'application/json'},
          body: utf8.encode(
            jsonEncode(<String, String>{
              'email': LoopbackUserAccount.defaultTech.email,
              'password': LoopbackUserAccount.defaultTech.password,
            }),
          ),
        );
        expect(loginRes.statusCode, HttpStatus.ok);
        final Map<String, dynamic> loginJson =
            jsonDecode(utf8.decode(loginRes.body)) as Map<String, dynamic>;
        final String refreshToken = loginJson['refresh_token'] as String;

        // 2. POST /auth/refresh
        final ({
          int statusCode,
          Map<String, String> headers,
          Uint8List body,
        }) refreshRes = await _sendHttp(
          client,
          'POST',
          '${server.apiV1BaseUrl}/auth/refresh',
          headers: <String, String>{'Content-Type': 'application/json'},
          body: utf8.encode(
            jsonEncode(<String, String>{'refresh_token': refreshToken}),
          ),
        );
        expect(refreshRes.statusCode, HttpStatus.ok);
        final Map<String, dynamic> refreshJson =
            jsonDecode(utf8.decode(refreshRes.body)) as Map<String, dynamic>;
        final String accessToken = refreshJson['access_token'] as String;
        final Map<String, String> authHeaders = <String, String>{
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'application/json',
        };

        // 3. PUT /patrols/{id} -> 201 then 200
        const String patrolId = '22222222-2222-4222-8222-222222222222';
        final Map<String, Object?> patrolPayload = <String, Object?>{
          'id': patrolId,
          'technician_id': LoopbackUserAccount.defaultTech.technicianId,
          'technician_email': LoopbackUserAccount.defaultTech.email,
          'technician_name': LoopbackUserAccount.defaultTech.name,
          'route_code': 'TUYEN-Q1-09',
          'patrol_name': 'Tuần tra định kỳ',
          'status': 'in_progress',
          'gps_interval_sec': 10,
          'gps_distance_filter_m': 15.0,
          'started_at': '2026-11-30T08:00:00Z',
          'active_duration_sec': 120,
          'total_distance_m': 350.5,
          'current_segment_index': 0,
        };
        final ({
          int statusCode,
          Map<String, String> headers,
          Uint8List body,
        }) putCreated = await _sendHttp(
          client,
          'PUT',
          '${server.apiV1BaseUrl}/patrols/$patrolId',
          headers: authHeaders,
          body: utf8.encode(jsonEncode(patrolPayload)),
        );
        expect(putCreated.statusCode, HttpStatus.created);

        final ({
          int statusCode,
          Map<String, String> headers,
          Uint8List body,
        }) putUpdated = await _sendHttp(
          client,
          'PUT',
          '${server.apiV1BaseUrl}/patrols/$patrolId',
          headers: authHeaders,
          body: utf8.encode(jsonEncode(patrolPayload)),
        );
        expect(putUpdated.statusCode, HttpStatus.ok);

        // 4. GET /patrols/{id}
        final ({
          int statusCode,
          Map<String, String> headers,
          Uint8List body,
        }) getRes = await _sendHttp(
          client,
          'GET',
          '${server.apiV1BaseUrl}/patrols/$patrolId',
          headers: authHeaders,
        );
        expect(getRes.statusCode, HttpStatus.ok);

        // 5. POST /patrols/{id}/gps-batch
        final Map<String, Object?> gpsBatchBody = <String, Object?>{
          'patrol_id': patrolId,
          'technician_id': LoopbackUserAccount.defaultTech.technicianId,
          'points': <Map<String, Object?>>[
            <String, Object?>{
              'id': 'gps-pt-1',
              'sequence_no': 1,
              'segment_index': 0,
              'latitude': 10.776889,
              'longitude': 106.700806,
              'altitude': 10.0,
              'accuracy': 4.5,
              'speed': 1.2,
              'timestamp': '2026-11-30T08:00:10Z',
            },
          ],
        };
        final ({
          int statusCode,
          Map<String, String> headers,
          Uint8List body,
        }) gpsRes1 = await _sendHttp(
          client,
          'POST',
          '${server.apiV1BaseUrl}/patrols/$patrolId/gps-batch',
          headers: authHeaders,
          body: utf8.encode(jsonEncode(gpsBatchBody)),
        );
        expect(gpsRes1.statusCode, HttpStatus.ok);
        final Map<String, dynamic> gpsJson1 =
            jsonDecode(utf8.decode(gpsRes1.body)) as Map<String, dynamic>;
        expect(gpsJson1['accepted_ids'], <String>['gps-pt-1']);

        final ({
          int statusCode,
          Map<String, String> headers,
          Uint8List body,
        }) gpsRes2 = await _sendHttp(
          client,
          'POST',
          '${server.apiV1BaseUrl}/patrols/$patrolId/gps-batch',
          headers: authHeaders,
          body: utf8.encode(jsonEncode(gpsBatchBody)),
        );
        expect(gpsRes2.statusCode, HttpStatus.ok);
        final Map<String, dynamic> gpsJson2 =
            jsonDecode(utf8.decode(gpsRes2.body)) as Map<String, dynamic>;
        expect(gpsJson2['duplicate_ids'], <String>['gps-pt-1']);

        // 6. POST /patrols/{id}/photos
        final Uint8List jpeg = MediaFixtures.createValidJpeg();
        final String sha = MediaFixtures.sha256Hex(jpeg);
        final List<int> photoBody = _buildDirectPhotoMultipart(
          boundary: 'fpBoundary77',
          jpegBytes: jpeg,
          metadata: <String, Object?>{
            'id': 'photo-1',
            'patrol_id': patrolId,
            'technician_id': LoopbackUserAccount.defaultTech.technicianId,
            'file_name': 'photo-1.jpg',
            'file_size_bytes': jpeg.length,
            'file_sha256': sha,
            'latitude': 10.776889,
            'longitude': 106.700806,
            'altitude': 12.0,
            'captured_at': '2026-11-30T08:01:00Z',
            'watermark_text': 'Vĩ độ: 10.776889 | Kinh độ: 106.700806\n30/11/2026 15:01:00',
            'exif_written': true,
          },
        );
        final ({
          int statusCode,
          Map<String, String> headers,
          Uint8List body,
        }) photoRes = await _sendHttp(
          client,
          'POST',
          '${server.apiV1BaseUrl}/patrols/$patrolId/photos',
          headers: <String, String>{
            'Authorization': 'Bearer $accessToken',
            'Content-Type': 'multipart/form-data; boundary=fpBoundary77',
          },
          body: photoBody,
        );
        expect(photoRes.statusCode, HttpStatus.created);

        // 7. POST /patrols/{id}/submit
        final ({
          int statusCode,
          Map<String, String> headers,
          Uint8List body,
        }) submitRes = await _sendHttp(
          client,
          'POST',
          '${server.apiV1BaseUrl}/patrols/$patrolId/submit',
          headers: authHeaders,
          body: utf8.encode(
            jsonEncode(<String, Object?>{
              'id': 'report-1',
              'patrol_id': patrolId,
              'technician_id': LoopbackUserAccount.defaultTech.technicianId,
              'gps_point_count': 1,
              'photo_count': 1,
              'started_at': '2026-11-30T08:00:00Z',
              'ended_at': '2026-11-30T08:05:00Z',
              'submitted_at': '2026-11-30T08:05:10Z',
              'active_duration_sec': 300,
              'total_distance_m': 350.5,
              'summary_note': 'Hoàn tất kiểm tra tuyến',
            }),
          ),
        );
        expect(submitRes.statusCode, HttpStatus.ok);
        final Map<String, dynamic> submitJson =
            jsonDecode(utf8.decode(submitRes.body)) as Map<String, dynamic>;
        expect(submitJson['status'], 'completed');
        expect(submitJson['server_report_code'], startsWith('BC-'));
      },
    );

    test(
      '[Tier 1][F02][T1-F02-04] Supabase pg_net webhook trigger and loopback deliver signed patrol.completed payload with 202 Accepted',
      () async {
        final File sqlFile =
            File('supabase/migrations/0001_initial_staging.sql');
        final String sql = await sqlFile.readAsString();
        expect(sql, contains('trg_patrol_completed_webhook'));
        expect(
          sql,
          contains(
            "WHEN (OLD.status IS DISTINCT FROM 'completed' AND NEW.status = 'completed')",
          ),
        );

        final SupabaseStagingLoopbackServer staging =
            SupabaseStagingLoopbackServer();
        final InternalIngestLoopbackServer ingest =
            InternalIngestLoopbackServer(stagingServer: staging);
        await staging.start();
        await ingest.start();
        staging.webhookTargetUrl = ingest.webhookUrl;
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

        const String patrolId = '33333333-3333-4333-8333-333333333333';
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
              'patrol_name': 'Tuần tra Webhook',
              'status': 'in_progress',
              'started_at': '2026-11-30T08:00:00Z',
              'gps_point_count': 2,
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
            jsonEncode(<Map<String, Object?>>[
              <String, Object?>{
                'id': 'gps-w1',
                'patrol_id': patrolId,
                'technician_id': LoopbackUserAccount.defaultTech.technicianId,
                'sequence_no': 1,
                'segment_index': 0,
                'latitude': 10.776889,
                'longitude': 106.700806,
                'timestamp': '2026-11-30T08:00:10Z',
              },
              <String, Object?>{
                'id': 'gps-w2',
                'patrol_id': patrolId,
                'technician_id': LoopbackUserAccount.defaultTech.technicianId,
                'sequence_no': 2,
                'segment_index': 0,
                'latitude': 10.777500,
                'longitude': 106.701200,
                'timestamp': '2026-11-30T08:00:20Z',
              },
            ]),
          ),
        );

        final Uint8List jpeg = MediaFixtures.createValidJpeg();
        final String sha = MediaFixtures.sha256Hex(jpeg);
        final String storagePath =
            '${LoopbackUserAccount.defaultTech.technicianId}/$patrolId/photo-w1.jpg';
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
              'id': 'photo-w1',
              'patrol_id': patrolId,
              'technician_id': LoopbackUserAccount.defaultTech.technicianId,
              'file_name': 'photo-w1.jpg',
              'file_size_bytes': jpeg.length,
              'file_sha256': sha,
              'remote_storage_path': storagePath,
              'latitude': 10.777500,
              'longitude': 106.701200,
              'captured_at': '2026-11-30T08:00:30Z',
              'watermark_text': 'Vĩ độ: 10.777500 | Kinh độ: 106.701200\n30/11/2026 15:00:30',
            }),
          ),
        );

        // PATCH status='completed' triggers signed webhook
        final ({
          int statusCode,
          Map<String, String> headers,
          Uint8List body,
        }) patchRes = await _sendHttp(
          client,
          'PATCH',
          '${staging.baseUrl}/rest/v1/patrol_sessions?id=eq.$patrolId',
          headers: techHeaders,
          body: utf8.encode(
            jsonEncode(<String, Object?>{
              'status': 'completed',
              'submitted_at': '2026-11-30T08:01:00Z',
            }),
          ),
        );
        expect(patchRes.statusCode, HttpStatus.noContent);

        await ingest.waitForIdle();
        expect(ingest.ingestErrors, isEmpty);
        expect(staging.emittedWebhooks, hasLength(1));

        final LoopbackWebhookRecord emitted = staging.emittedWebhooks.first;
        expect(emitted.payload['event_type'], 'patrol.completed');
        expect(emitted.responseStatusCode, HttpStatus.accepted);
        expect(emitted.idempotencyKeyHeader, patrolId);
        expect(emitted.timestampHeader, isNotEmpty);

        final Digest expectedSig =
            Hmac(sha256, utf8.encode(staging.webhookSecret))
                .convert(emitted.rawBody);
        expect(emitted.signatureHeader, 'sha256=$expectedSig');
        expect(ingest.ingestedPatrolIds, contains(patrolId));
      },
    );

    test(
      '[Tier 1][F02][T1-F02-05] cleanup-patrol validates secrets & counts, deletes Storage objects first then DB rows, and returns 200 OK',
      () async {
        final File cleanupFnFile =
            File('supabase/functions/cleanup-patrol/index.ts');
        expect(cleanupFnFile.existsSync(), isTrue);
        final String fnSource = await cleanupFnFile.readAsString();
        expect(fnSource, contains('X-Cleanup-Secret'));
        expect(fnSource, contains('COUNT_MISMATCH'));
        expect(fnSource, contains('STORAGE_DELETE_FAILED'));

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

        const String patrolId = '44444444-4444-4444-8444-444444444444';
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
              'patrol_name': 'Tuần tra Cleanup',
              'status': 'completed',
              'started_at': '2026-11-30T08:00:00Z',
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
              'id': 'gps-c1',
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
        final Uint8List jpeg = MediaFixtures.createValidJpeg();
        final String storagePath =
            '${LoopbackUserAccount.defaultTech.technicianId}/$patrolId/photo-c1.jpg';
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
              'id': 'photo-c1',
              'patrol_id': patrolId,
              'technician_id': LoopbackUserAccount.defaultTech.technicianId,
              'file_name': 'photo-c1.jpg',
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
        await _sendHttp(
          client,
          'POST',
          '${staging.baseUrl}/rest/v1/patrol_reports',
          headers: techHeaders,
          body: utf8.encode(
            jsonEncode(<String, Object?>{
              'id': 'report-c1',
              'patrol_id': patrolId,
              'technician_id': LoopbackUserAccount.defaultTech.technicianId,
              'gps_point_count': 1,
              'photo_count': 1,
            }),
          ),
        );

        final ({
          int statusCode,
          Map<String, String> headers,
          Uint8List body,
        }) cleanupRes = await _sendHttp(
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
              'technician_id': LoopbackUserAccount.defaultTech.technicianId,
              'verified_gps_count': 1,
              'verified_photo_count': 1,
              'server_report_code': 'BC-20261130-0001',
            }),
          ),
        );
        expect(cleanupRes.statusCode, HttpStatus.ok);
        final Map<String, dynamic> cleanupJson =
            jsonDecode(utf8.decode(cleanupRes.body)) as Map<String, dynamic>;
        expect(cleanupJson['success'], isTrue);
        expect(cleanupJson['deleted_storage_objects'], 1);
        expect(cleanupJson['deleted_gps_count'], 1);
        expect(cleanupJson['deleted_photo_count'], 1);
        expect(cleanupJson['deleted_report_count'], 1);

        expect(staging.storageObjects, isEmpty);
        expect(staging.patrolSessions, isEmpty);
        expect(staging.gpsPoints, isEmpty);
        expect(staging.patrolPhotos, isEmpty);
        expect(staging.patrolReports, isEmpty);
      },
    );
  });

  group('F03 — SQLite Drift SSOT & Isolate Bridge', () {
    test(
      '[Tier 1][F03][T1-F03-01] Fresh file-backed AppDatabase executes beforeOpen PRAGMAs (WAL, FK, busy_timeout, synchronous, temp_store)',
      () async {
        final FiberPatrolE2EHarness harness =
            await FiberPatrolE2EHarness.create(useInMemoryDatabase: false);
        addTearDown(harness.dispose);

        final AppDatabase db = harness.database;
        final List<QueryRow> fkRows =
            await db.customSelect('PRAGMA foreign_keys;').get();
        final List<QueryRow> walRows =
            await db.customSelect('PRAGMA journal_mode;').get();
        final List<QueryRow> busyRows =
            await db.customSelect('PRAGMA busy_timeout;').get();
        final List<QueryRow> syncRows =
            await db.customSelect('PRAGMA synchronous;').get();
        final List<QueryRow> tempRows =
            await db.customSelect('PRAGMA temp_store;').get();

        expect(fkRows.single.data.values.first, 1);
        expect(
          walRows.single.data.values.first.toString().toLowerCase(),
          'wal',
        );
        expect(busyRows.single.data.values.first, 5000);
        expect(syncRows.single.data.values.first, 1);
        expect(tempRows.single.data.values.first, 2);
      },
    );

    test(
      '[Tier 1][F03][T1-F03-02] All 9 tables and 16 named indexes exist at schemaVersion == 1',
      () async {
        final AppDatabase db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);

        expect(db.schemaVersion, 1);

        final List<QueryRow> tableRows = await db
            .customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'",
            )
            .get();
        final Set<String> tableNames = tableRows
            .map((QueryRow r) => r.read<String>('name'))
            .toSet();
        expect(
          tableNames,
          equals(<String>{
            'technician_sessions',
            'app_settings',
            'reference_routes',
            'reference_waypoints',
            'patrol_sessions',
            'gps_points',
            'patrol_photos',
            'patrol_reports',
            'sync_outbox',
          }),
        );

        final List<QueryRow> indexRows = await db
            .customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'index' AND name NOT LIKE 'sqlite_autoindex_%'",
            )
            .get();
        final Set<String> indexNames = indexRows
            .map((QueryRow r) => r.read<String>('name'))
            .toSet();
        expect(
          indexNames,
          equals(<String>{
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
          }),
        );
      },
    );

    test(
      '[Tier 1][F03][T1-F03-03] onCreate seeds app_settings singleton with defaults',
      () async {
        final AppDatabase db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);

        final AppSettingsRow settings = await db.appSettingsDao.getSettings();
        final List<QueryRow> rawRows =
            await db.customSelect('SELECT * FROM app_settings').get();
        expect(rawRows, hasLength(1));

        expect(settings.id, 1);
        expect(settings.syncAdapterMode, 'supabase_staging');
        expect(settings.directServerBaseUrl, isNull);
        expect(settings.gpsIntervalSec, 10);
        expect(settings.gpsDistanceFilterM, 15.0);
        expect(settings.photoSyncMode, 'auto');
        expect(DateTime.tryParse(settings.updatedAt), isNotNull);
      },
    );

    test(
      '[Tier 1][F03][T1-F03-04] DriftIsolate registers fiber_patrol_db_port and background isolate writes stream to UI .watch() without SQLITE_BUSY',
      () async {
        final FiberPatrolE2EHarness harness =
            await FiberPatrolE2EHarness.create();
        await _cleanupDriftIsolatePort();
        addTearDown(() async {
          await _cleanupDriftIsolatePort();
          await harness.dispose();
        });

        final AppDatabase uiDb = await openMainAppDatabase();
        addTearDown(uiDb.close);

        expect(
          IsolateNameServer.lookupPortByName(
            TrackingDefaults.dbIsolatePortName,
          ),
          isNotNull,
        );

        const String patrolId = 'patrol-iso-01';
        await uiDb.patrolSessionDao.insertSession(
          PatrolSessionsCompanion.insert(
            id: patrolId,
            technicianId: LoopbackUserAccount.defaultTech.technicianId,
            technicianEmail: LoopbackUserAccount.defaultTech.email,
            technicianName: LoopbackUserAccount.defaultTech.name,
            routeCode: 'TUYEN-ISO-01',
            patrolName: 'Tuần tra Isolate',
            startedAt: '2026-11-30T08:00:00Z',
            createdAt: '2026-11-30T08:00:00Z',
            updatedAt: '2026-11-30T08:00:00Z',
          ),
        );

        final Completer<List<GpsPointRow>> watchCompleter =
            Completer<List<GpsPointRow>>();
        final StreamSubscription<List<GpsPointRow>> sub = uiDb.gpsPointDao
            .watchPointsForPatrol(patrolId)
            .listen((List<GpsPointRow> rows) {
          if (rows.length == 2 && !watchCompleter.isCompleted) {
            watchCompleter.complete(rows);
          }
        });
        addTearDown(sub.cancel);

        final String dbPath = p.join(
          harness.appDocDir.path,
          TrackingDefaults.dbFileName,
        );
        await _runWriteSingleGpsPointInIsolate(dbPath, patrolId);

        final AppDatabase bgBridgeDb = await openBackgroundAppDatabase();
        addTearDown(bgBridgeDb.close);
        await bgBridgeDb.gpsPointDao.insertPointAndUpdatePatrol(
          point: GpsPointsCompanion.insert(
            id: 'iso-pt-2',
            patrolId: patrolId,
            sequenceNo: 2,
            latitude: 10.777200,
            longitude: 106.701100,
            timestamp: '2026-11-30T08:00:20Z',
            createdAt: '2026-11-30T08:00:20Z',
          ),
          deltaDistanceM: 34.5,
          activeDurationSec: 20,
          updatedAt: '2026-11-30T08:00:20Z',
        );

        final List<GpsPointRow> emitted =
            await watchCompleter.future.timeout(const Duration(seconds: 5));
        expect(emitted.map((GpsPointRow r) => r.id), <String>[
          'iso-pt-1',
          'iso-pt-2',
        ]);

        final PatrolSessionRow? updatedPatrol =
            await uiDb.patrolSessionDao.getById(patrolId);
        expect(updatedPatrol, isNotNull);
        expect(updatedPatrol!.totalDistanceM, closeTo(60.0, 1e-6));
        expect(updatedPatrol.activeDurationSec, 20);
      },
    );

    test(
      '[Tier 1][F03][T1-F03-05] Foreign keys cascade on patrol_sessions and reference_routes while preserving patrol reference_route_name',
      () async {
        final FiberPatrolE2EHarness harness =
            await FiberPatrolE2EHarness.create();
        addTearDown(harness.dispose);
        final AppDatabase db = harness.database;

        const String routeId = 'route-fk-01';
        const String patrolId = 'patrol-fk-01';

        await db.referenceRouteDao.saveRouteWithWaypoints(
          route: ReferenceRoutesCompanion.insert(
            id: routeId,
            name: 'Tuyến A',
            sourceFormat: 'kml',
            originalFileName: 'tuyen_a.kml',
            polylinesJson: '[[[10.77,106.70],[10.78,106.71]]]',
            waypointCount: const Value<int>(1),
            minLat: 10.77,
            maxLat: 10.78,
            minLng: 106.70,
            maxLng: 106.71,
            importedAt: '2026-11-30T07:00:00Z',
          ),
          waypoints: <ReferenceWaypointsCompanion>[
            ReferenceWaypointsCompanion.insert(
              id: 'wp-fk-01',
              routeId: routeId,
              sequenceNo: 1,
              name: const Value<String?>('Cột 1'),
              waypointType: const Value<String>('pole'),
              latitude: 10.77,
              longitude: 106.70,
            ),
          ],
        );

        await db.patrolSessionDao.insertSession(
          PatrolSessionsCompanion.insert(
            id: patrolId,
            technicianId: LoopbackUserAccount.defaultTech.technicianId,
            technicianEmail: LoopbackUserAccount.defaultTech.email,
            technicianName: LoopbackUserAccount.defaultTech.name,
            routeCode: 'TUYEN-A',
            patrolName: 'Tuần tra FK',
            referenceRouteId: const Value<String?>(routeId),
            referenceRouteName: const Value<String?>('Tuyến A'),
            startedAt: '2026-11-30T08:00:00Z',
            createdAt: '2026-11-30T08:00:00Z',
            updatedAt: '2026-11-30T08:00:00Z',
          ),
        );

        await db.gpsPointDao.insertPoint(
          GpsPointsCompanion.insert(
            id: 'gps-fk-01',
            patrolId: patrolId,
            sequenceNo: 1,
            latitude: 10.77,
            longitude: 106.70,
            timestamp: '2026-11-30T08:00:05Z',
            createdAt: '2026-11-30T08:00:05Z',
          ),
        );

        final Uint8List jpeg = MediaFixtures.createValidJpeg();
        final String path = await _writeTempJpegFile(
          harness.appDocDir,
          patrolId: patrolId,
          photoId: 'photo-fk-01',
          bytes: jpeg,
        );
        await db.patrolPhotoDao.insertPhoto(
          PatrolPhotosCompanion.insert(
            id: 'photo-fk-01',
            patrolId: patrolId,
            localFilePath: path,
            fileName: 'photo-fk-01.jpg',
            fileSizeBytes: jpeg.length,
            fileSha256: MediaFixtures.sha256Hex(jpeg),
            latitude: 10.77,
            longitude: 106.70,
            capturedAt: '2026-11-30T08:00:10Z',
            watermarkText:
                'Vĩ độ: 10.770000 | Kinh độ: 106.700000\n30/11/2026 15:00:10',
            createdAt: '2026-11-30T08:00:10Z',
          ),
        );
        await db.patrolReportDao.upsertReportFromPatrolSnapshot(
          reportId: 'report-fk-01',
          patrolId: patrolId,
          summaryNote: 'Kiểm tra FK',
          utcNow: '2026-11-30T08:05:00Z',
        );
        await db.syncOutboxDao.enqueueTask(
          SyncOutboxCompanion.insert(
            id: 'out-fk-01',
            entityType: 'patrol_start',
            entityId: patrolId,
            patrolId: patrolId,
            createdAt: '2026-11-30T08:00:00Z',
            updatedAt: '2026-11-30T08:00:00Z',
          ),
        );

        await db.referenceRouteDao.deleteRouteById(routeId);
        expect(await db.referenceRouteDao.getWaypointsForRoute(routeId), isEmpty);
        final PatrolSessionRow? afterRouteDelete =
            await db.patrolSessionDao.getById(patrolId);
        expect(afterRouteDelete, isNotNull);
        expect(afterRouteDelete!.referenceRouteId, isNull);
        expect(afterRouteDelete.referenceRouteName, 'Tuyến A');

        await (db.delete(db.patrolSessions)
              ..where((PatrolSessions t) => t.id.equals(patrolId)))
            .go();
        expect(await db.gpsPointDao.getPointsForPatrol(patrolId), isEmpty);
        expect(await db.patrolPhotoDao.getPhotosForPatrol(patrolId), isEmpty);
        expect(await db.patrolReportDao.getByPatrolId(patrolId), isNull);
        expect(await db.syncOutboxDao.getTasksForPatrol(patrolId), isEmpty);
      },
    );
  });

  group('F04 — Secure Token Storage', () {
    test(
      '[Tier 1][F04][T1-F04-01] Supabase login stores auth_access_token and auth_refresh_token in flutter_secure_storage, never in SQLite',
      () async {
        final SupabaseStagingLoopbackServer staging =
            SupabaseStagingLoopbackServer();
        await staging.start();
        addTearDown(staging.stop);

        final SupabaseClient sbClient = _createLoopbackSupabaseClient(staging);
        addTearDown(sbClient.dispose);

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

        final ProviderContainer container = ProviderContainer(
          retry: (int _, Object _) => null,
          overrides: <Override>[
            appEnvProvider.overrideWithValue(harness.env),
            appDatabaseProvider.overrideWithValue(harness.database),
            supabaseClientProvider.overrideWithValue(sbClient),
          ],
        );
        addTearDown(container.dispose);

        final bool loggedIn =
            await container.read(authControllerProvider.notifier).login(
                  email: LoopbackUserAccount.defaultTech.email,
                  password: LoopbackUserAccount.defaultTech.password,
                );
        expect(loggedIn, isTrue);

        final SecureStorageService storage =
            container.read(secureStorageServiceProvider);
        final String? access = await storage.readAccessToken();
        final String? refresh = await storage.readRefreshToken();
        expect(access, isNotNull);
        expect(access, isNotEmpty);
        expect(refresh, isNotNull);
        expect(refresh, isNotEmpty);
        expect(await storage.readDirectServerBearerToken(), isNull);

        final Map<String, String> allSecure =
            await const FlutterSecureStorage().readAll();
        expect(
          allSecure.keys,
          containsAll(<String>[
            SecureStorageService.keyAuthAccessToken,
            SecureStorageService.keyAuthRefreshToken,
          ]),
        );

        final TechnicianSessionRow? sessionRow =
            await harness.database.technicianSessionDao.getActiveSession();
        expect(sessionRow, isNotNull);
        expect(sessionRow!.isActive, 1);
        expect(sessionRow.authProvider, 'supabase');

        final List<QueryRow> rawTechRows = await harness.database
            .customSelect('SELECT * FROM technician_sessions')
            .get();
        final String dumped = jsonEncode(
          rawTechRows.map((QueryRow r) => r.data).toList(),
        );
        expect(dumped.contains(access!), isFalse);
        expect(dumped.contains(refresh!), isFalse);
      },
    );

    test(
      '[Tier 1][F04][T1-F04-02] Direct Server config and login store direct_server_bearer_token in flutter_secure_storage, never in SQLite',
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

        final settingsRepo = container.read(settingsRepositoryProvider);
        await settingsRepo.switchSyncAdapter(SyncAdapterMode.directServer);
        await settingsRepo.updateDirectServerConfig(
          baseUrl: directServer.apiV1BaseUrl,
          bearerToken: 'static-direct-secret-999',
        );

        final SecureStorageService storage =
            container.read(secureStorageServiceProvider);
        expect(
          await storage.readDirectServerBearerToken(),
          'static-direct-secret-999',
        );
        final AppSettingsRow settingsRow =
            await harness.database.appSettingsDao.getSettings();
        expect(settingsRow.directServerBaseUrl, directServer.apiV1BaseUrl);

        final bool ok =
            await container.read(authControllerProvider.notifier).login(
                  email: LoopbackUserAccount.defaultTech.email,
                  password: LoopbackUserAccount.defaultTech.password,
                );
        expect(ok, isTrue);

        final String? access = await storage.readAccessToken();
        final String? refresh = await storage.readRefreshToken();
        final String? directBearer =
            await storage.readDirectServerBearerToken();
        expect(access, isNotNull);
        expect(refresh, isNotNull);
        expect(directBearer, access);

        final List<QueryRow> techDump = await harness.database
            .customSelect('SELECT * FROM technician_sessions')
            .get();
        final List<QueryRow> settingsDump = await harness.database
            .customSelect('SELECT * FROM app_settings')
            .get();
        final String combinedDump = jsonEncode(<Object?>[
          ...techDump.map((QueryRow r) => r.data),
          ...settingsDump.map((QueryRow r) => r.data),
        ]);
        expect(combinedDump.contains('static-direct-secret-999'), isFalse);
        expect(combinedDump.contains(access!), isFalse);
        expect(combinedDump.contains(refresh!), isFalse);
      },
    );

    test(
      '[Tier 1][F04][T1-F04-03] All 9 SQLite table schemas and rows contain zero token columns or secret values',
      () async {
        final FiberPatrolE2EHarness harness =
            await FiberPatrolE2EHarness.create();
        addTearDown(harness.dispose);
        final AppDatabase db = harness.database;

        final SecureStorageService storage = SecureStorageService();
        await storage.saveAuthTokens(
          accessToken: 'tok_acc_secret',
          refreshToken: 'tok_ref_secret',
        );
        await storage.saveDirectServerBearerToken('tok_dir_secret');

        await db.technicianSessionDao.upsertActiveSession(
          TechnicianSessionsCompanion.insert(
            technicianId: LoopbackUserAccount.defaultTech.technicianId,
            technicianEmail: LoopbackUserAccount.defaultTech.email,
            technicianName: LoopbackUserAccount.defaultTech.name,
            authProvider: const Value<String>('supabase'),
            tokenExpiresAt: const Value<String?>('2026-12-01T00:00:00Z'),
            lastOnlineAuthAt: '2026-11-30T08:00:00Z',
            createdAt: '2026-11-30T08:00:00Z',
            updatedAt: '2026-11-30T08:00:00Z',
          ),
        );
        await db.appSettingsDao.updateSettings(
          directServerBaseUrl: 'https://patrol-api.internal.vn/api/v1',
          updatedAt: '2026-11-30T08:00:00Z',
        );

        const List<String> tables = <String>[
          'technician_sessions',
          'app_settings',
          'reference_routes',
          'reference_waypoints',
          'patrol_sessions',
          'gps_points',
          'patrol_photos',
          'patrol_reports',
          'sync_outbox',
        ];
        const List<String> forbiddenColParts = <String>[
          'access_token',
          'refresh_token',
          'bearer_token',
          'password',
          'secret',
          'api_key',
        ];
        for (final String table in tables) {
          final List<QueryRow> cols =
              await db.customSelect('PRAGMA table_info($table)').get();
          for (final QueryRow col in cols) {
            final String colName = col.read<String>('name').toLowerCase();
            for (final String forbidden in forbiddenColParts) {
              expect(
                colName.contains(forbidden),
                isFalse,
                reason: 'Found forbidden column $colName in $table',
              );
            }
          }
        }

        final List<QueryRow> techRows =
            await db.customSelect('SELECT * FROM technician_sessions').get();
        final List<QueryRow> settingsRows =
            await db.customSelect('SELECT * FROM app_settings').get();
        final String allJson = jsonEncode(<Object?>[
          ...techRows.map((QueryRow r) => r.data),
          ...settingsRows.map((QueryRow r) => r.data),
        ]);
        expect(allJson.contains('tok_acc_secret'), isFalse);
        expect(allJson.contains('tok_ref_secret'), isFalse);
        expect(allJson.contains('tok_dir_secret'), isFalse);
      },
    );

    test(
      '[Tier 1][F04][T1-F04-04] Token refresh rotates secure storage tokens and updates technician_sessions.token_expires_at in SQLite',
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

        final AuthController auth =
            container.read(authControllerProvider.notifier);
        expect(
          await auth.login(
            email: LoopbackUserAccount.defaultTech.email,
            password: LoopbackUserAccount.defaultTech.password,
          ),
          isTrue,
        );

        final SecureStorageService storage =
            container.read(secureStorageServiceProvider);
        final String? oldAccess = await storage.readAccessToken();
        final String? oldRefresh = await storage.readRefreshToken();
        final TechnicianSessionRow? beforeSession =
            await harness.database.technicianSessionDao.getActiveSession();
        expect(oldAccess, isNotNull);
        expect(oldRefresh, isNotNull);
        expect(beforeSession, isNotNull);

        await Future<void>.delayed(const Duration(milliseconds: 20));
        final bool refreshed = await auth.refreshSession();
        expect(refreshed, isTrue);

        final String? newAccess = await storage.readAccessToken();
        final String? newRefresh = await storage.readRefreshToken();
        final String? newDirect = await storage.readDirectServerBearerToken();
        expect(newAccess, isNotNull);
        expect(newRefresh, isNotNull);
        expect(newAccess, isNot(oldAccess));
        expect(newRefresh, isNot(oldRefresh));
        expect(newDirect, newAccess);

        final TechnicianSessionRow? afterSession =
            await harness.database.technicianSessionDao.getActiveSession();
        expect(afterSession, isNotNull);
        expect(afterSession!.tokenExpiresAt, isNotNull);
        expect(
          afterSession.lastOnlineAuthAt,
          isNot(beforeSession!.lastOnlineAuthAt),
        );
      },
    );

    test(
      '[Tier 1][F04][T1-F04-05] Clean logout clears secure storage tokens and sets technician_sessions.is_active = 0',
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

        final AuthController auth =
            container.read(authControllerProvider.notifier);
        await auth.login(
          email: LoopbackUserAccount.defaultTech.email,
          password: LoopbackUserAccount.defaultTech.password,
        );

        final SecureStorageService storage =
            container.read(secureStorageServiceProvider);
        expect(await storage.readAccessToken(), isNotNull);

        await auth.logout();

        expect(await storage.readAccessToken(), isNull);
        expect(await storage.readRefreshToken(), isNull);
        expect(await storage.readDirectServerBearerToken(), isNull);
        expect(
          await harness.database.technicianSessionDao.getActiveSession(),
          isNull,
        );
        final TechnicianSessionRow? inactive = await harness
            .database.technicianSessionDao
            .findById(LoopbackUserAccount.defaultTech.technicianId);
        expect(inactive, isNotNull);
        expect(inactive!.isActive, 0);
      },
    );
  });

  group('F05 — ISyncRepository, Adapters & SyncCoordinator', () {
    test(
      '[Tier 1][F05][T1-F05-01] SyncCoordinator executes strictly in 4-step order: patrol_start -> gps_batch -> photo -> patrol_complete',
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

        const String patrolId = 'patrol-order-01';
        await _seedPatrolBundleForSync(
          harness.database,
          appDocDir: harness.appDocDir,
          patrolId: patrolId,
        );

        final SyncRunSummary summary = await container
            .read(syncCoordinatorProvider)
            .syncPending(checkConnectivity: false);
        expect(summary.hasErrors, isFalse);
        expect(summary.syncedSessions, 1);
        expect(summary.syncedGpsPoints, 2);
        expect(summary.syncedPhotos, 1);
        expect(summary.syncedReports, 1);

        final List<String> syncOps = directServer.requestLog
            .where((LoopbackHttpRequestLog l) => l.path != '/auth/login')
            .map((LoopbackHttpRequestLog l) => '${l.method} ${l.path}')
            .toList();
        expect(syncOps, <String>[
          'PUT /patrols/$patrolId',
          'POST /patrols/$patrolId/gps-batch',
          'POST /patrols/$patrolId/photos',
          'POST /patrols/$patrolId/submit',
        ]);

        final PatrolSessionRow? patrol =
            await harness.database.patrolSessionDao.getById(patrolId);
        expect(patrol!.status, 'completed');
        expect(patrol.syncStatus, 'synced');
      },
    );

    test(
      '[Tier 1][F05][T1-F05-02] SyncPayloadMapper preserves 1-1 field names, UTC Z timestamps, SHA-256 lowercasing, and exif_written mapping',
      () async {
        const SyncPayloadMapper mapper = SyncPayloadMapper();
        const String techId = 'a1b2c3d4-1111-4222-8333-444455556666';
        const String patrolId = 'patrol-map-01';

        const PatrolSessionRow sessionRow = PatrolSessionRow(
          id: patrolId,
          technicianId: techId,
          technicianEmail: 'kythuat01@company.vn',
          technicianName: 'Nguyễn Văn An',
          routeCode: 'TUYEN-Q1-09',
          patrolName: 'Tuần tra Mapper',
          initialNote: 'Khởi hành',
          referenceRouteId: 'local-ref-id',
          referenceRouteName: 'Tuyến Q1',
          status: 'ended_local',
          gpsIntervalSec: 10,
          gpsDistanceFilterM: 15.0,
          startedAt: '2026-11-30T08:00:00+07:00',
          pausedAt: null,
          endedAt: '2026-11-30T09:00:00+07:00',
          activeDurationSec: 3600,
          totalDistanceM: 1250.0,
          currentSegmentIndex: 1,
          summaryNote: 'Hoàn tất',
          submittedAt: '2026-11-30T09:05:00+07:00',
          syncStatus: 'pending',
          lastSyncError: 'transient error',
          createdAt: '2026-11-30T08:00:00Z',
          updatedAt: '2026-11-30T09:05:00Z',
        );

        final Map<String, dynamic> step1Json = mapper.toStep1SessionJson(
          mapper.patrolSessionFromRow(sessionRow),
        );
        expect(step1Json['status'], 'in_progress');
        expect(step1Json.containsKey('reference_route_id'), isFalse);
        expect(step1Json.containsKey('sync_status'), isFalse);
        expect(step1Json.containsKey('last_sync_error'), isFalse);
        expect(step1Json['started_at'], endsWith('Z'));
        expect(step1Json['ended_at'], endsWith('Z'));

        const GpsPointRow gpsRow = GpsPointRow(
          id: 'gps-map-1',
          patrolId: patrolId,
          sequenceNo: 1,
          segmentIndex: 0,
          latitude: 10.776889,
          longitude: 106.700806,
          altitude: 12.0,
          accuracy: 4.5,
          speed: 1.2,
          timestamp: '2026-11-30T08:00:10+07:00',
          syncStatus: 'pending',
          syncedAt: null,
          createdAt: '2026-11-30T08:00:10Z',
        );
        final Map<String, dynamic> gpsJson = mapper.toGpsPointJson(
          mapper.gpsPointFromRow(gpsRow),
          patrolId: patrolId,
          technicianId: techId,
        );
        expect(gpsJson['id'], 'gps-map-1');
        expect(gpsJson['patrol_id'], patrolId);
        expect(gpsJson['technician_id'], techId);
        expect((gpsJson['timestamp'] as String).endsWith('Z'), isTrue);

        final String upperSha = 'A1B2C3D4' * 8;
        final PatrolPhotoRow photoWithExif = PatrolPhotoRow(
          id: 'photo-exif-1',
          patrolId: patrolId,
          localFilePath: '/tmp/p1.jpg',
          localFileDeleted: 0,
          fileName: 'p1.jpg',
          fileSizeBytes: 1234,
          fileSha256: upperSha,
          remoteStoragePath: null,
          latitude: 10.776889,
          longitude: 106.700806,
          altitude: 12.0,
          capturedAt: '2026-11-30T08:05:00+07:00',
          watermarkText: 'Vĩ độ: 10.776889 | Kinh độ: 106.700806\n30/11/2026 08:05:00',
          exifWritten: 1,
          note: null,
          syncStatus: 'pending',
          lastSyncError: null,
          syncedAt: null,
          createdAt: '2026-11-30T08:05:00Z',
        );
        final PatrolPhotoRow photoWithoutExif =
            photoWithExif.copyWith(id: 'photo-exif-0', exifWritten: 0);

        final Map<String, dynamic> photoJson1 = mapper.toPhotoMetadataJson(
          mapper.patrolPhotoFromRow(photoWithExif, technicianId: techId),
          includeRemoteStoragePath: true,
        );
        final Map<String, dynamic> photoJson0 = mapper.toPhotoMetadataJson(
          mapper.patrolPhotoFromRow(photoWithoutExif, technicianId: techId),
        );
        expect(photoJson1['file_sha256'], upperSha.toLowerCase());
        expect(photoJson1['exif_written'], isTrue);
        expect(
          photoJson1['remote_storage_path'],
          '$techId/$patrolId/photo-exif-1.jpg',
        );
        expect((photoJson1['captured_at'] as String).endsWith('Z'), isTrue);
        expect(photoJson0['exif_written'], isFalse);
        expect(photoJson0.containsKey('remote_storage_path'), isFalse);

        const PatrolReportRow reportRow = PatrolReportRow(
          id: 'rep-map-1',
          patrolId: patrolId,
          technicianId: techId,
          technicianEmail: 'kythuat01@company.vn',
          technicianName: 'Nguyễn Văn An',
          routeCode: 'TUYEN-Q1-09',
          patrolName: 'Tuần tra Mapper',
          initialNote: null,
          referenceRouteName: 'Tuyến Q1',
          startedAt: '2026-11-30T01:00:00Z',
          endedAt: '2026-11-30T02:00:00Z',
          activeDurationSec: 3600,
          totalDistanceM: 1250.0,
          gpsPointCount: 1,
          photoCount: 1,
          summaryNote: 'Hoàn tất',
          submittedAt: '2026-11-30T02:05:00Z',
          serverReportCode: null,
          syncStatus: 'pending',
          lastSyncError: null,
          syncedAt: null,
          createdAt: '2026-11-30T02:05:00Z',
        );
        final Map<String, dynamic> completePatch =
            mapper.toSupabaseCompleteSessionPatch(
          mapper.patrolReportPayloadFromRows(
            report: reportRow,
            photos: <PatrolPhotoRow>[
              photoWithExif.copyWith(
                remoteStoragePath: const Value<String?>(
                  '$techId/$patrolId/photo-exif-1.jpg',
                ),
              ),
            ],
          ),
        );
        expect(completePatch['status'], 'completed');
      },
    );

    test(
      '[Tier 1][F05][T1-F05-03] SupabaseStagingSyncAdapter performs PostgREST upserts, Storage x-upsert upload, and PATCH status=completed',
      () async {
        final SupabaseStagingLoopbackServer staging =
            SupabaseStagingLoopbackServer();
        await staging.start();
        addTearDown(staging.stop);

        final SupabaseClient sbClient = _createLoopbackSupabaseClient(staging);
        addTearDown(sbClient.dispose);

        await sbClient.auth.signInWithPassword(
          email: LoopbackUserAccount.defaultTech.email,
          password: LoopbackUserAccount.defaultTech.password,
        );

        final FiberPatrolE2EHarness harness =
            await FiberPatrolE2EHarness.create();
        addTearDown(harness.dispose);

        const String patrolId = 'patrol-sb-01';
        await _seedPatrolBundleForSync(
          harness.database,
          appDocDir: harness.appDocDir,
          patrolId: patrolId,
          photoId: 'photo-sb-01',
          reportId: 'report-sb-01',
        );

        final SupabaseStagingSyncAdapter adapter = SupabaseStagingSyncAdapter(
          client: sbClient,
        );
        final SyncCoordinator coordinator = SyncCoordinator(
          database: harness.database,
          syncRepositoryProvider: () => adapter,
          onRefreshSession: () async => false,
        );

        final SyncRunSummary summary =
            await coordinator.syncPending(checkConnectivity: false);
        expect(summary.hasErrors, isFalse);
        expect(summary.syncedSessions, 1);
        expect(summary.syncedGpsPoints, 2);
        expect(summary.syncedPhotos, 1);
        expect(summary.syncedReports, 1);

        final List<LoopbackHttpRequestLog> restAndStorage = staging.requestLog
            .where(
              (LoopbackHttpRequestLog l) =>
                  l.path.startsWith('/rest/v1/') ||
                  l.path.startsWith('/storage/v1/'),
            )
            .toList();

        expect(
          restAndStorage.any(
            (LoopbackHttpRequestLog l) =>
                l.method == 'POST' &&
                l.path == '/rest/v1/patrol_sessions' &&
                l.queryParameters['on_conflict'] == 'id',
          ),
          isTrue,
        );
        expect(
          restAndStorage.any(
            (LoopbackHttpRequestLog l) =>
                l.method == 'POST' &&
                l.path == '/rest/v1/gps_points' &&
                l.queryParameters['on_conflict'] == 'id',
          ),
          isTrue,
        );
        expect(
          restAndStorage.any(
            (LoopbackHttpRequestLog l) =>
                l.method == 'POST' &&
                l.path ==
                    '/storage/v1/object/patrol-photos/${LoopbackUserAccount.defaultTech.technicianId}/$patrolId/photo-sb-01.jpg' &&
                l.headers['x-upsert'] == 'true',
          ),
          isTrue,
        );
        expect(
          restAndStorage.any(
            (LoopbackHttpRequestLog l) =>
                l.method == 'POST' &&
                l.path == '/rest/v1/patrol_photos' &&
                l.queryParameters['on_conflict'] == 'id',
          ),
          isTrue,
        );
        expect(
          restAndStorage.any(
            (LoopbackHttpRequestLog l) =>
                l.method == 'POST' &&
                l.path == '/rest/v1/patrol_reports' &&
                l.queryParameters['on_conflict'] == 'patrol_id',
          ),
          isTrue,
        );

        final LoopbackHttpRequestLog patchComplete = restAndStorage.lastWhere(
          (LoopbackHttpRequestLog l) =>
              l.method == 'PATCH' && l.path == '/rest/v1/patrol_sessions',
        );
        expect(patchComplete.queryParameters['id'], 'eq.$patrolId');
        expect(
          (patchComplete.jsonBody! as Map<String, dynamic>)['status'],
          'completed',
        );

        expect(staging.patrolSessions[patrolId]?['status'], 'completed');
        expect(staging.gpsPoints, hasLength(2));
        expect(staging.patrolPhotos, hasLength(1));
        expect(staging.patrolReports, hasLength(1));
        expect(staging.storageObjects, hasLength(1));

        final PatrolPhotoRow? localPhoto =
            await harness.database.patrolPhotoDao.getById('photo-sb-01');
        expect(localPhoto!.localFileDeleted, 0);
        expect(File(localPhoto.localFilePath).existsSync(), isTrue);
      },
    );

    test(
      '[Tier 1][F05][T1-F05-04] DirectServerSyncAdapter sends Authorization Bearer, X-Client-App, and unique X-Idempotency-Key across PUT/POST endpoints',
      () async {
        final DirectRestLoopbackServer directServer =
            DirectRestLoopbackServer();
        await directServer.start();
        addTearDown(directServer.stop);

        final FiberPatrolE2EHarness harness =
            await FiberPatrolE2EHarness.create();
        addTearDown(harness.dispose);

        final Dio dio = DioClientFactory.createDirectServerDio(
          baseUrl: directServer.apiV1BaseUrl,
          secureStorage: SecureStorageService(),
        );
        addTearDown(dio.close);

        final Response<Map<String, dynamic>> loginRes =
            await dio.post<Map<String, dynamic>>(
          '/auth/login',
          data: <String, String>{
            'email': LoopbackUserAccount.defaultTech.email,
            'password': LoopbackUserAccount.defaultTech.password,
          },
        );
        final String token = loginRes.data!['access_token'] as String;
        await SecureStorageService().saveDirectServerBearerToken(token);

        final DirectServerSyncAdapter adapter = DirectServerSyncAdapter(
          dio: dio,
        );
        expect(await adapter.pingServer(), isTrue);

        const String patrolId = 'patrol-hdr-01';
        final DateTime now = DateTime.utc(2026, 11, 30, 8, 0, 0);
        await adapter.upsertPatrolSession(
          PatrolSessionEntity(
            id: patrolId,
            technicianId: LoopbackUserAccount.defaultTech.technicianId,
            technicianEmail: LoopbackUserAccount.defaultTech.email,
            technicianName: LoopbackUserAccount.defaultTech.name,
            routeCode: 'TUYEN-HDR',
            patrolName: 'Tuần tra Headers',
            status: 'in_progress',
            gpsIntervalSec: 10,
            gpsDistanceFilterM: 15.0,
            startedAt: now,
            activeDurationSec: 60,
            totalDistanceM: 100.0,
            currentSegmentIndex: 0,
            syncStatus: 'pending',
            createdAt: now,
            updatedAt: now,
          ),
        );

        await adapter.pushGpsPointsBatch(
          patrolId: patrolId,
          points: <GpsPointEntity>[
            GpsPointEntity(
              id: 'hdr-gps-1',
              patrolId: patrolId,
              sequenceNo: 1,
              segmentIndex: 0,
              latitude: 10.776889,
              longitude: 106.700806,
              altitude: 10.0,
              accuracy: 4.0,
              speed: 1.0,
              timestamp: now,
              syncStatus: 'pending',
              createdAt: now,
            ),
          ],
        );

        final Uint8List jpeg = MediaFixtures.createValidJpeg();
        final String photoPath = await _writeTempJpegFile(
          harness.appDocDir,
          patrolId: patrolId,
          photoId: 'hdr-photo-1',
          bytes: jpeg,
        );
        final String remotePhotoPath = await adapter.uploadPhoto(
          photo: PatrolPhotoEntity(
            id: 'hdr-photo-1',
            patrolId: patrolId,
            technicianId: LoopbackUserAccount.defaultTech.technicianId,
            localFilePath: photoPath,
            localFileDeleted: false,
            fileName: 'hdr-photo-1.jpg',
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
            id: 'hdr-rep-1',
            patrolId: patrolId,
            technicianId: LoopbackUserAccount.defaultTech.technicianId,
            technicianEmail: LoopbackUserAccount.defaultTech.email,
            technicianName: LoopbackUserAccount.defaultTech.name,
            routeCode: 'TUYEN-HDR',
            patrolName: 'Tuần tra Headers',
            startedAt: now,
            endedAt: now.add(const Duration(minutes: 5)),
            activeDurationSec: 300,
            totalDistanceM: 100.0,
            gpsPointCount: 1,
            photoCount: 1,
            submittedAt: now.add(const Duration(minutes: 5)),
            photos: <PatrolReportPhotoRef>[
              PatrolReportPhotoRef(
                id: 'hdr-photo-1',
                latitude: 10.776889,
                longitude: 106.700806,
                capturedAt: now,
                remoteStoragePath: remotePhotoPath,
              ),
            ],
            createdAt: now,
          ),
        );

        final List<LoopbackHttpRequestLog> writeLogs = directServer.requestLog
            .where(
              (LoopbackHttpRequestLog l) =>
                  (l.method == 'PUT' || l.method == 'POST') &&
                  l.path != '/auth/login',
            )
            .toList();
        expect(writeLogs, hasLength(4));

        final Set<String> idempotencyKeys = <String>{};
        for (final LoopbackHttpRequestLog log in writeLogs) {
          expect(log.headers['authorization'], 'Bearer $token');
          expect(log.headers['x-client-app'], 'FiberPatrol/1.0');
          final String? key = log.headers['x-idempotency-key'];
          expect(key, isNotNull);
          expect(key!.trim(), isNotEmpty);
          idempotencyKeys.add(key);
        }
        expect(idempotencyKeys, hasLength(4));
      },
    );

    test(
      '[Tier 1][F05][T1-F05-05] syncRepositoryProvider swaps cleanly between SupabaseStagingSyncAdapter and DirectServerSyncAdapter via app_settings',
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
        addTearDown(sbClient.dispose);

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

        expect(
          container.read(syncRepositoryProvider),
          isA<SupabaseStagingSyncAdapter>(),
        );

        await container.read(authControllerProvider.notifier).login(
              email: LoopbackUserAccount.defaultTech.email,
              password: LoopbackUserAccount.defaultTech.password,
            );
        await _seedPatrolBundleForSync(
          harness.database,
          appDocDir: harness.appDocDir,
          patrolId: 'patrol-swap-sb',
          photoId: 'photo-swap-sb',
          reportId: 'report-swap-sb',
        );
        final SyncRunSummary sbSummary = await container
            .read(syncCoordinatorProvider)
            .syncPending(checkConnectivity: false);
        expect(sbSummary.hasErrors, isFalse);

        // Đăng xuất sạch trước khi đổi sang Direct Server theo quy tắc Switch Guard.
        await container.read(authControllerProvider.notifier).logout();
        await container
            .read(settingsRepositoryProvider)
            .switchSyncAdapter(SyncAdapterMode.directServer);
        await container
            .read(settingsRepositoryProvider)
            .updateDirectServerConfig(baseUrl: directServer.apiV1BaseUrl);

        expect(
          container.read(syncRepositoryProvider),
          isA<DirectServerSyncAdapter>(),
        );

        await container.read(authControllerProvider.notifier).login(
              email: LoopbackUserAccount.defaultTech.email,
              password: LoopbackUserAccount.defaultTech.password,
            );
        await _seedPatrolBundleForSync(
          harness.database,
          appDocDir: harness.appDocDir,
          patrolId: 'patrol-swap-dir',
          photoId: 'photo-swap-dir',
          reportId: 'report-swap-dir',
        );
        final SyncRunSummary dirSummary = await container
            .read(syncCoordinatorProvider)
            .syncPending(checkConnectivity: false);
        expect(dirSummary.hasErrors, isFalse);

        final PatrolSessionRow? sbPatrol =
            await harness.database.patrolSessionDao.getById('patrol-swap-sb');
        final PatrolSessionRow? dirPatrol =
            await harness.database.patrolSessionDao.getById('patrol-swap-dir');
        expect(sbPatrol!.status, 'completed');
        expect(sbPatrol.syncStatus, 'synced');
        expect(dirPatrol!.status, 'completed');
        expect(dirPatrol.syncStatus, 'synced');
      },
    );
  });

  group('F06 — Offline Auth & Router Guard', () {
    testWidgets(
      '[Tier 1][F06][T1-F06-01] Online email/password login on /login persists technician_sessions and navigates to /home',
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

        expect(
          find.widgetWithText(AppBar, AppStringsVi.screenLoginTitle),
          findsOneWidget,
        );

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
        final BuildContext loginCtx = tester.element(find.byType(Scaffold).first);
        final ProviderContainer loginContainer =
            ProviderScope.containerOf(loginCtx);
        for (int i = 0; i < 50; i++) {
          if (loginContainer.read(authControllerProvider).status ==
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
        expect(
          find.textContaining(LoopbackUserAccount.defaultTech.name),
          findsOneWidget,
        );
        expect(
          find.text(LoopbackUserAccount.defaultTech.email),
          findsOneWidget,
        );

        final TechnicianSessionRow? active =
            await harness.database.technicianSessionDao.getActiveSession();
        expect(active, isNotNull);
        expect(active!.isActive, 1);
        expect(active.technicianId, LoopbackUserAccount.defaultTech.technicianId);
        expect(
          await SecureStorageService().readAccessToken(),
          isNotNull,
        );

        await harness.unmountApp(tester);
      },
    );

    testWidgets(
      '[Tier 1][F06][T1-F06-02] Cold start offline with active technician_sessions restores directly to /home without network',
      (WidgetTester tester) async {
        final FiberPatrolE2EHarness harness =
            await FiberPatrolE2EHarness.create(initialOnline: false);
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
                  .add(const Duration(hours: 2))
                  .toIso8601String(),
            ),
            lastOnlineAuthAt: '2026-11-30T08:00:00Z',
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

        expect(
          find.widgetWithText(AppBar, AppStringsVi.screenHomeTitle),
          findsOneWidget,
        );
        expect(
          find.textContaining(LoopbackUserAccount.defaultTech.name),
          findsOneWidget,
        );
        expect(find.widgetWithText(FilledButton, AppStringsVi.loginButton), findsNothing);

        await harness.unmountApp(tester);
      },
    );

    testWidgets(
      '[Tier 1][F06][T1-F06-03] Cold start with no active session redirects every protected route to /login',
      (WidgetTester tester) async {
        final FiberPatrolE2EHarness harness =
            await FiberPatrolE2EHarness.create();
        addTearDown(harness.dispose);

        await harness.pumpApp(
          tester,
          extraOverrides: <Override>[
            supabaseClientProvider.overrideWithValue(null),
          ],
        );

        final BuildContext ctx = tester.element(find.byType(Scaffold).first);
        final GoRouter router = GoRouter.of(ctx);

        const List<String> protectedRoutes = <String>[
          AppRoutes.home,
          AppRoutes.patrolActive,
          AppRoutes.patrolCamera,
          AppRoutes.patrolPhotos,
          AppRoutes.patrolSummary,
          AppRoutes.settings,
          AppRoutes.history,
          '/khong-ton-tai',
        ];
        for (final String route in protectedRoutes) {
          router.go(route);
          await tester.pumpAndSettle();
          expect(
            router.routeInformationProvider.value.uri.path,
            AppRoutes.login,
            reason: 'Route $route phải chuyển hướng về /login khi chưa đăng nhập',
          );
          expect(
            find.widgetWithText(AppBar, AppStringsVi.screenLoginTitle),
            findsOneWidget,
          );
        }

        await harness.unmountApp(tester);
      },
    );

    test(
      '[Tier 1][F06][T1-F06-04] Patrol session and report auto-attach logged-in technician_id, technician_email, and technician_name',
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
        final TechnicianEntity? tech =
            container.read(authControllerProvider).technician;
        expect(tech, isNotNull);

        const String patrolId = 'patrol-attach-01';
        await _seedPatrolBundleForSync(
          harness.database,
          appDocDir: harness.appDocDir,
          patrolId: patrolId,
          technicianId: tech!.technicianId,
          technicianEmail: tech.technicianEmail,
          technicianName: tech.technicianName,
          photoId: 'photo-attach-01',
          reportId: 'report-attach-01',
        );

        final SyncRunSummary summary = await container
            .read(syncCoordinatorProvider)
            .syncPending(checkConnectivity: false);
        expect(summary.hasErrors, isFalse);

        final PatrolSessionRow? localPatrol =
            await harness.database.patrolSessionDao.getById(patrolId);
        final PatrolReportRow? localReport =
            await harness.database.patrolReportDao.getByPatrolId(patrolId);
        expect(localPatrol!.technicianId, tech.technicianId);
        expect(localPatrol.technicianEmail, tech.technicianEmail);
        expect(localPatrol.technicianName, tech.technicianName);
        expect(localReport!.technicianId, tech.technicianId);
        expect(localReport.technicianEmail, tech.technicianEmail);
        expect(localReport.technicianName, tech.technicianName);

        final Map<String, Object?>? remoteSession =
            directServer.patrolSessions[patrolId];
        final Map<String, Object?>? remoteReport =
            directServer.reportsByPatrol[patrolId];
        expect(remoteSession?['technician_id'], tech.technicianId);
        expect(remoteSession?['technician_email'], tech.technicianEmail);
        expect(remoteSession?['technician_name'], tech.technicianName);
        expect(remoteReport?['technician_id'], tech.technicianId);
        expect(remoteReport?['technician_email'], tech.technicianEmail);
        expect(remoteReport?['technician_name'], tech.technicianName);
      },
    );

    testWidgets(
      '[Tier 1][F06][T1-F06-05] Clean logout when queues are empty clears session, revokes token, and navigates back to /login',
      (WidgetTester tester) async {
        final SupabaseStagingLoopbackServer staging =
            SupabaseStagingLoopbackServer();
        await tester.runAsync(staging.start);
        addTearDown(staging.stop);

        final SupabaseClient sbClient = _createLoopbackSupabaseClient(staging);
        addTearDown(() => unawaited(sbClient.dispose()));

        final AuthResponse sbAuth = await tester.runAsync(
          () => sbClient.auth.signInWithPassword(
            email: LoopbackUserAccount.defaultTech.email,
            password: LoopbackUserAccount.defaultTech.password,
          ),
        ) as AuthResponse;
        final String accessToken = sbAuth.session!.accessToken;
        final String refreshToken = sbAuth.session!.refreshToken!;

        final FiberPatrolE2EHarness harness =
            await FiberPatrolE2EHarness.create(
          initialSecureStorage: <String, String>{
            SecureStorageService.keyAuthAccessToken: accessToken,
            SecureStorageService.keyAuthRefreshToken: refreshToken,
          },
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

        await harness.database.technicianSessionDao.upsertActiveSession(
          TechnicianSessionsCompanion.insert(
            technicianId: LoopbackUserAccount.defaultTech.technicianId,
            technicianEmail: LoopbackUserAccount.defaultTech.email,
            technicianName: LoopbackUserAccount.defaultTech.name,
            authProvider: const Value<String>('supabase'),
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

        await harness.pumpApp(
          tester,
          extraOverrides: <Override>[
            supabaseClientProvider.overrideWithValue(sbClient),
          ],
        );

        expect(
          find.widgetWithText(AppBar, AppStringsVi.screenHomeTitle),
          findsOneWidget,
        );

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
        final BuildContext homeCtx = tester.element(find.byType(Scaffold).first);
        final ProviderContainer homeContainer =
            ProviderScope.containerOf(homeCtx);
        for (int i = 0; i < 50; i++) {
          if (homeContainer.read(authControllerProvider).status ==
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
        expect(
          await harness.database.technicianSessionDao.getActiveSession(),
          isNull,
        );
        expect(await SecureStorageService().readAccessToken(), isNull);

        final HttpClient probeClient = HttpClient();
        addTearDown(() => probeClient.close(force: true));
        final ({
          int statusCode,
          Map<String, String> headers,
          Uint8List body,
        }) userRes = await tester.runAsync(
          () => _sendHttp(
            probeClient,
            'GET',
            '${staging.baseUrl}/auth/v1/user',
            headers: <String, String>{
              'Authorization': 'Bearer $accessToken',
              'apikey': staging.anonKey,
            },
          ),
        ) as ({int statusCode, Map<String, String> headers, Uint8List body});
        expect(userRes.statusCode, HttpStatus.unauthorized);

        await harness.unmountApp(tester);
        probeClient.close(force: true);
      },
    );
  });
}
