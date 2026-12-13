import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:fiber_patrol/app.dart';
import 'package:fiber_patrol/core/config/app_env.dart';
import 'package:fiber_patrol/core/config/sync_config_provider.dart';
import 'package:fiber_patrol/core/constants/app_strings_vi.dart';
import 'package:fiber_patrol/core/database/app_database.dart';
import 'package:fiber_patrol/core/database/connection/database_connection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
  });

  testWidgets('FiberPatrolApp khởi động vào LoginScreen tiếng Việt khi chưa đăng nhập', (
    WidgetTester tester,
  ) async {
    final AppDatabase db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(() async => db.close());

    await tester.pumpWidget(
      ProviderScope(
        retry: (int retryCount, Object error) => null,
        overrides: [
          appEnvProvider.overrideWithValue(AppEnv.defaults()),
          appDatabaseProvider.overrideWithValue(db),
        ],
        child: const FiberPatrolApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.widgetWithText(AppBar, AppStringsVi.screenLoginTitle),
      findsOneWidget,
    );
    expect(find.text(AppStringsVi.emailLabel), findsOneWidget);
    expect(find.text(AppStringsVi.passwordLabel), findsOneWidget);
    expect(
      find.widgetWithText(FilledButton, AppStringsVi.loginButton),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
  });

  testWidgets('FiberPatrolApp tự khôi phục vào /home khi đã có technician_sessions active', (
    WidgetTester tester,
  ) async {
    final AppDatabase db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(() async => db.close());

    final String futureIso = DateTime.now()
        .toUtc()
        .add(const Duration(hours: 4))
        .toIso8601String();
    await db.technicianSessionDao.upsertActiveSession(
      TechnicianSessionsCompanion.insert(
        technicianId: 'tech-boot-1',
        technicianEmail: 'boot@company.vn',
        technicianName: 'Nguyễn Văn An',
        tokenExpiresAt: Value<String?>(futureIso),
        lastOnlineAuthAt: futureIso,
        createdAt: futureIso,
        updatedAt: futureIso,
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        retry: (int retryCount, Object error) => null,
        overrides: [
          appEnvProvider.overrideWithValue(AppEnv.defaults()),
          appDatabaseProvider.overrideWithValue(db),
        ],
        child: const FiberPatrolApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(AppStringsVi.screenHomeTitle), findsOneWidget);
    expect(find.textContaining('Nguyễn Văn An'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
  });

  test('AppEnv.load đọc cấu hình mặc định từ default_env.json', () async {
    final AppEnv env = await AppEnv.load();

    expect(env.appEnv, 'staging');
    expect(env.defaultSyncAdapter, 'supabase_staging');
    expect(env.isSupabaseConfigured, isFalse);
    expect(env.directServerBaseUrl, 'https://patrol-api.internal.vn/api/v1');
    expect(
      env.mapTileUrlTemplate,
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    );
  });
}
