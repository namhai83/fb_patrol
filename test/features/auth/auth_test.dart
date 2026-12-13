import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:fiber_patrol/core/config/app_env.dart';
import 'package:fiber_patrol/core/config/sync_config_provider.dart';
import 'package:fiber_patrol/core/constants/app_strings_vi.dart';
import 'package:fiber_patrol/core/database/app_database.dart';
import 'package:fiber_patrol/core/database/connection/database_connection.dart';
import 'package:fiber_patrol/core/security/secure_storage_service.dart';
import 'package:fiber_patrol/features/auth/data/datasources/auth_local_datasource.dart';
import 'package:fiber_patrol/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:fiber_patrol/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:fiber_patrol/features/auth/domain/entities/technician_entity.dart';
import 'package:fiber_patrol/features/auth/domain/repositories/i_auth_repository.dart';
import 'package:fiber_patrol/features/auth/domain/usecases/login_usecase.dart';
import 'package:fiber_patrol/features/auth/domain/usecases/logout_usecase.dart';
import 'package:fiber_patrol/features/auth/domain/usecases/restore_offline_session_usecase.dart';
import 'package:fiber_patrol/routing/app_router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _PassthroughHttpOverrides extends HttpOverrides {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late SecureStorageService secureStorage;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
    db = AppDatabase.forTesting(NativeDatabase.memory());
    secureStorage = SecureStorageService();
  });

  tearDown(() async {
    await db.close();
  });

  test('Direct Server login lưu technician_sessions (không lưu token trong SQLite) và lưu token vào SecureStorage', () async {
    await HttpOverrides.runWithHttpOverrides(() async {
      final HttpServer server = await HttpServer.bind('127.0.0.1', 0);
    addTearDown(() async => server.close(force: true));

    server.listen((HttpRequest req) async {
      final BytesBuilder builder = BytesBuilder(copy: false);
      await for (final List<int> chunk in req) {
        builder.add(chunk);
      }
      final Map<String, dynamic> body =
          jsonDecode(utf8.decode(builder.takeBytes())) as Map<String, dynamic>;

      if (req.uri.path == '/auth/login' &&
          body['email'] == 'ktv01@company.vn' &&
          body['password'] == 'Secret123!') {
        req.response.statusCode = 200;
        req.response.headers.contentType = ContentType.json;
        req.response.write(
          jsonEncode(<String, dynamic>{
            'access_token': 'direct_at_1',
            'refresh_token': 'direct_rt_1',
            'token_type': 'Bearer',
            'expires_at': DateTime.now()
                .toUtc()
                .add(const Duration(hours: 8))
                .toIso8601String(),
            'technician': <String, dynamic>{
              'technician_id': 'tech-001',
              'technician_email': 'ktv01@company.vn',
              'technician_name': 'Nguyễn Văn An',
            },
          }),
        );
        await req.response.close();
        return;
      }

      if (req.uri.path == '/auth/refresh' &&
          body['refresh_token'] == 'direct_rt_1') {
        req.response.statusCode = 200;
        req.response.headers.contentType = ContentType.json;
        req.response.write(
          jsonEncode(<String, dynamic>{
            'access_token': 'direct_at_2',
            'refresh_token': 'direct_rt_2',
            'expires_at': DateTime.now()
                .toUtc()
                .add(const Duration(hours: 8))
                .toIso8601String(),
          }),
        );
        await req.response.close();
        return;
      }

      req.response.statusCode = 401;
      await req.response.close();
    });

    await db.appSettingsDao.updateSettings(
      syncAdapterMode: 'direct_server',
      directServerBaseUrl: 'http://127.0.0.1:${server.port}',
      updatedAt: '2026-11-30T00:00:00.000Z',
    );

    final AuthRepositoryImpl repo = AuthRepositoryImpl(
      database: db,
      localDatasource: AuthLocalDatasource(
        database: db,
        secureStorage: secureStorage,
      ),
      remoteDatasource: AuthRemoteDatasource(supabaseClient: null),
      env: AppEnv.defaults(),
    );

    final LoginUseCase loginUseCase = LoginUseCase(repo);
    final TechnicianEntity tech = await loginUseCase(
      email: ' ktv01@company.vn ',
      password: 'Secret123!',
    );

    expect(tech.technicianId, 'tech-001');
    expect(tech.technicianName, 'Nguyễn Văn An');
    expect(tech.authProvider, 'direct');

    // Token nằm ở SecureStorage, không có trong SQLite
    expect(await secureStorage.readAccessToken(), 'direct_at_1');
    expect(await secureStorage.readRefreshToken(), 'direct_rt_1');
    expect(await secureStorage.readDirectServerBearerToken(), 'direct_at_1');

    final TechnicianSessionRow? row =
        await db.technicianSessionDao.getActiveSession();
    expect(row?.technicianId, 'tech-001');
    expect(row?.isActive, 1);

    // Refresh token cập nhật SecureStorage
    expect(await repo.refreshSession(), isTrue);
    expect(await secureStorage.readAccessToken(), 'direct_at_2');
    expect(await secureStorage.readRefreshToken(), 'direct_rt_2');
    }, _PassthroughHttpOverrides());
  });

  test('RestoreOfflineSessionUseCase khôi phục an toàn ngay cả khi ngoại tuyến & JWT hết hạn', () async {
    final String pastIso = DateTime.now()
        .toUtc()
        .subtract(const Duration(days: 2))
        .toIso8601String();
    await db.technicianSessionDao.upsertActiveSession(
      TechnicianSessionsCompanion.insert(
        technicianId: 'tech-offline-1',
        technicianEmail: 'offline@company.vn',
        technicianName: 'Lê Hoàng',
        authProvider: const Value<String>('supabase'),
        tokenExpiresAt: Value<String?>(pastIso),
        lastOnlineAuthAt: pastIso,
        createdAt: pastIso,
        updatedAt: pastIso,
      ),
    );

    final AuthRepositoryImpl repo = AuthRepositoryImpl(
      database: db,
      localDatasource: AuthLocalDatasource(
        database: db,
        secureStorage: secureStorage,
      ),
      remoteDatasource: AuthRemoteDatasource(supabaseClient: null),
      env: AppEnv.defaults(),
    );

    final RestoreOfflineSessionUseCase restoreUseCase =
        RestoreOfflineSessionUseCase(repo);
    final TechnicianEntity? restored = await restoreUseCase();

    expect(restored, isNotNull);
    expect(restored!.technicianId, 'tech-offline-1');
    expect(restored.technicianName, 'Lê Hoàng');
    expect(restored.isTokenExpired, isTrue);
  });

  test('LogoutUseCase chặn đăng xuất khi còn gps_points, patrol_photos hoặc sync_outbox chưa đồng bộ', () async {
    const String now = '2026-11-30T00:00:00.000Z';
    await db.technicianSessionDao.upsertActiveSession(
      TechnicianSessionsCompanion.insert(
        technicianId: 'tech-guard',
        technicianEmail: 'guard@vn.vn',
        technicianName: 'Phạm Minh',
        lastOnlineAuthAt: now,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await secureStorage.saveAuthTokens(
      accessToken: 'at_guard',
      refreshToken: 'rt_guard',
    );
    await db.patrolSessionDao.insertSession(
      PatrolSessionsCompanion.insert(
        id: 'p_guard',
        technicianId: 'tech-guard',
        technicianEmail: 'guard@vn.vn',
        technicianName: 'Phạm Minh',
        routeCode: 'R-GUARD',
        patrolName: 'Tuyến Guard',
        startedAt: now,
        createdAt: now,
        updatedAt: now,
      ),
    );

    final IAuthRepository repo = AuthRepositoryImpl(
      database: db,
      localDatasource: AuthLocalDatasource(
        database: db,
        secureStorage: secureStorage,
      ),
      remoteDatasource: AuthRemoteDatasource(supabaseClient: null),
      env: AppEnv.defaults(),
    );
    final LogoutUseCase logoutUseCase = LogoutUseCase(repo);

    // 1) Pending GPS
    await db.gpsPointDao.insertPoint(
      GpsPointsCompanion.insert(
        id: 'g_guard',
        patrolId: 'p_guard',
        sequenceNo: 1,
        latitude: 21.0,
        longitude: 105.8,
        timestamp: now,
        createdAt: now,
      ),
    );
    await expectLater(
      () => logoutUseCase(),
      throwsA(
        isA<AuthExceptionDomain>().having(
          (AuthExceptionDomain e) => e.isLogoutBlockedPendingData,
          'isLogoutBlockedPendingData',
          isTrue,
        ),
      ),
    );
    await db.gpsPointDao.markBatchSynced(
      ids: <String>['g_guard'],
      syncedAt: now,
    );

    // 2) Pending Photo
    await db.patrolPhotoDao.insertPhoto(
      PatrolPhotosCompanion.insert(
        id: 'ph_guard',
        patrolId: 'p_guard',
        localFilePath: '/docs/ph_guard.jpg',
        fileName: 'ph_guard.jpg',
        fileSizeBytes: 512,
        fileSha256: List<String>.filled(64, 'c').join(),
        latitude: 21.0,
        longitude: 105.8,
        capturedAt: now,
        watermarkText: '21.0 | 105.8',
        createdAt: now,
      ),
    );
    await expectLater(
      () => logoutUseCase(),
      throwsA(isA<AuthExceptionDomain>()),
    );
    await db.patrolPhotoDao.markSynced(
      id: 'ph_guard',
      remoteStoragePath: 'tech-guard/p_guard/ph_guard.jpg',
      syncedAt: now,
    );

    // 3) Pending Outbox
    await db.syncOutboxDao.enqueueTask(
      SyncOutboxCompanion.insert(
        id: 'ob_guard',
        entityType: 'patrol_start',
        entityId: 'p_guard',
        patrolId: 'p_guard',
        createdAt: now,
        updatedAt: now,
      ),
    );
    await expectLater(
      () => logoutUseCase(),
      throwsA(isA<AuthExceptionDomain>()),
    );
    await db.syncOutboxDao.markDone('ob_guard', updatedAt: now);

    // 4) Pending PatrolSession hoặc PatrolReport (kể cả khi GPS/Photo/Outbox trống) -> vẫn chặn đăng xuất
    await db.patrolSessionDao.updateSyncStatus(
      id: 'p_guard',
      syncStatus: 'pending',
      updatedAt: now,
    );
    await expectLater(
      () => logoutUseCase(),
      throwsA(isA<AuthExceptionDomain>()),
    );
    await db.patrolSessionDao.updateSyncStatus(
      id: 'p_guard',
      syncStatus: 'synced',
      updatedAt: now,
    );

    await db.patrolReportDao.upsertReportFromPatrolSnapshot(
      reportId: 'rep_guard',
      patrolId: 'p_guard',
      summaryNote: 'Chờ đồng bộ',
      utcNow: now,
    );
    await expectLater(
      () => logoutUseCase(),
      throwsA(isA<AuthExceptionDomain>()),
    );
    await db.patrolReportDao.markSynced(
      id: 'rep_guard',
      serverReportCode: 'BC-GUARD',
      syncedAt: now,
    );

    // 5) Không còn hàng chờ -> cho phép đăng xuất sạch
    await logoutUseCase();
    expect(await db.technicianSessionDao.getActiveSession(), isNull);
    expect(await secureStorage.readAccessToken(), isNull);
  });

  testWidgets('AppRouter điều hướng chính xác theo AuthStatus và đủ 8 routes tiếng Việt', (
    WidgetTester tester,
  ) async {
    Future<void> pumpAppWithRouter(ProviderContainer container) async {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: Consumer(
            builder: (BuildContext context, WidgetRef ref, _) {
              final GoRouter router = ref.watch(appRouterProvider);
              return MaterialApp.router(routerConfig: router);
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    // 1) Chưa đăng nhập: /home -> /login, /unknown-xyz -> /login
    final ProviderContainer unauthContainer = ProviderContainer(
      overrides: [
        appEnvProvider.overrideWithValue(AppEnv.defaults()),
        appDatabaseProvider.overrideWithValue(db),
      ],
    );
    addTearDown(unauthContainer.dispose);

    await pumpAppWithRouter(unauthContainer);
    final GoRouter unauthRouter = unauthContainer.read(appRouterProvider);
    expect(unauthRouter.routeInformationProvider.value.uri.path, AppRoutes.login);

    unauthRouter.go(AppRoutes.home);
    await tester.pumpAndSettle();
    expect(unauthRouter.routeInformationProvider.value.uri.path, AppRoutes.login);

    unauthRouter.go('/unknown-xyz');
    await tester.pumpAndSettle();
    expect(unauthRouter.routeInformationProvider.value.uri.path, AppRoutes.login);

    // 2) Đã đăng nhập (có JWT quá hạn ngoại tuyến): /login -> /home, kiểm tra 8 routes
    final String pastIso = DateTime.now()
        .toUtc()
        .subtract(const Duration(hours: 1))
        .toIso8601String();
    await db.technicianSessionDao.upsertActiveSession(
      TechnicianSessionsCompanion.insert(
        technicianId: 'tech-router',
        technicianEmail: 'router@vn.vn',
        technicianName: 'Trần Văn B',
        tokenExpiresAt: Value<String?>(pastIso),
        lastOnlineAuthAt: pastIso,
        createdAt: pastIso,
        updatedAt: pastIso,
      ),
    );

    final ProviderContainer authContainer = ProviderContainer(
      overrides: [
        appEnvProvider.overrideWithValue(AppEnv.defaults()),
        appDatabaseProvider.overrideWithValue(db),
      ],
    );
    addTearDown(authContainer.dispose);

    await pumpAppWithRouter(authContainer);
    final GoRouter authRouter = authContainer.read(appRouterProvider);
    expect(authRouter.routeInformationProvider.value.uri.path, AppRoutes.home);
    expect(find.text(AppStringsVi.sessionExpiredOfflineWarning), findsOneWidget);

    authRouter.go(AppRoutes.login);
    await tester.pumpAndSettle();
    expect(authRouter.routeInformationProvider.value.uri.path, AppRoutes.home);

    authRouter.go('/unknown-xyz');
    await tester.pumpAndSettle();
    expect(authRouter.routeInformationProvider.value.uri.path, AppRoutes.home);

    final Map<String, String> routeTitles = <String, String>{
      AppRoutes.patrolActive: AppStringsVi.screenActivePatrolTitle,
      AppRoutes.patrolCamera: AppStringsVi.screenCameraTitle,
      AppRoutes.patrolPhotos: AppStringsVi.screenPhotoManagerTitle,
      AppRoutes.patrolSummary: AppStringsVi.screenSummaryTitle,
      AppRoutes.settings: AppStringsVi.screenSettingsTitle,
      AppRoutes.history: AppStringsVi.screenHistoryTitle,
    };

    for (final MapEntry<String, String> entry in routeTitles.entries) {
      authRouter.go(entry.key);
      await tester.pumpAndSettle();
      expect(authRouter.routeInformationProvider.value.uri.path, entry.key);
      expect(find.text(entry.value), findsWidgets);
    }

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
  });
}
