import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:fiber_patrol/core/database/app_database.dart';
import 'package:fiber_patrol/core/database/connection/database_connection.dart';
import 'package:fiber_patrol/features/route_reference/domain/entities/reference_route_entity.dart';
import 'package:fiber_patrol/features/route_reference/domain/entities/reference_waypoint_entity.dart';
import 'package:fiber_patrol/features/route_reference/presentation/providers/route_reference_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late AppDatabase db;
  late ProviderContainer container;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  test('nạp KML lưu SQLite, cập nhật stream Riverpod và xóa tuyến vẫn giữ patrol_sessions.reference_route_name', () async {
    final ProviderSubscription<AsyncValue<List<ReferenceRouteEntity>>> listSub =
        container.listen(
      referenceRoutesListProvider,
      (AsyncValue<List<ReferenceRouteEntity>>? _, AsyncValue<List<ReferenceRouteEntity>> _) {},
    );
    addTearDown(listSub.close);

    const String kmlContent = '''
<kml xmlns="http://www.opengis.net/kml/2.2">
  <Document>
    <name>Tuyến Bắc Giang</name>
    <Placemark>
      <name>Đoạn cáp</name>
      <LineString>
        <coordinates>106.19,21.27 106.20,21.28</coordinates>
      </LineString>
    </Placemark>
    <Placemark>
      <name>Cột 10</name>
      <Point><coordinates>106.19,21.27</coordinates></Point>
    </Placemark>
    <Placemark>
      <name>Măng xông MX1</name>
      <Point><coordinates>106.20,21.28</coordinates></Point>
    </Placemark>
  </Document>
</kml>
''';

    final RouteImportController controller =
        container.read(routeImportControllerProvider.notifier);

    final ReferenceRouteEntity? imported = await controller.importFromContent(
      fileName: 'bac_giang.kml',
      content: kmlContent,
    );

    expect(imported, isNotNull);
    expect(imported!.name, 'Tuyến Bắc Giang');
    expect(imported.waypointCount, 2);
    expect(container.read(activeReferenceRouteIdProvider), imported.id);

    // Đợi Drift stream cập nhật provider
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final List<ReferenceRouteEntity>? watchedRoutes =
        container.read(referenceRoutesListProvider).value;
    expect(watchedRoutes, isNotNull);
    expect(watchedRoutes!.length, 1);
    expect(watchedRoutes.first.id, imported.id);
    expect(container.read(activeReferenceRouteProvider)?.id, imported.id);

    final ProviderSubscription<AsyncValue<List<ReferenceWaypointEntity>>> wpSub =
        container.listen(
      routeWaypointsProvider(imported.id),
      (AsyncValue<List<ReferenceWaypointEntity>>? _, AsyncValue<List<ReferenceWaypointEntity>> _) {},
    );
    addTearDown(wpSub.close);

    await Future<void>.delayed(const Duration(milliseconds: 50));
    final List<ReferenceWaypointEntity> activeWps =
        container.read(activeReferenceWaypointsProvider);
    expect(activeWps.length, 2);
    expect(activeWps[0].waypointType, WaypointType.pole);
    expect(activeWps[1].waypointType, WaypointType.spliceClosure);

    // Tạo phiên tuần tra gắn referenceRouteId + referenceRouteName
    await db.patrolSessionDao.insertSession(
      PatrolSessionsCompanion.insert(
        id: 'patrol_ref_1',
        technicianId: 'tech_1',
        technicianEmail: 'ktv@vn.vn',
        technicianName: 'KTV An',
        routeCode: 'BG-01',
        patrolName: 'Tuần tra BG',
        referenceRouteId: Value<String?>(imported.id),
        referenceRouteName: Value<String?>(imported.name),
        startedAt: '2026-12-01T00:00:00.000Z',
        createdAt: '2026-12-01T00:00:00.000Z',
        updatedAt: '2026-12-01T00:00:00.000Z',
      ),
    );

    // Xóa tuyến -> cascade waypoints, clear active route id, giữ nguyên reference_route_name
    await controller.deleteRoute(imported.id);
    expect(container.read(activeReferenceRouteIdProvider), isNull);
    expect(await db.referenceRouteDao.getWaypointsForRoute(imported.id), isEmpty);

    final PatrolSessionRow? patrol =
        await db.patrolSessionDao.getById('patrol_ref_1');
    expect(patrol, isNotNull);
    expect(patrol!.referenceRouteId, isNull);
    expect(patrol.referenceRouteName, 'Tuyến Bắc Giang');
  });

  test('lỗi phân tích tệp gán errorMessageVi tiếng Việt chuẩn trên RouteImportController', () async {
    final RouteImportController controller =
        container.read(routeImportControllerProvider.notifier);

    final ReferenceRouteEntity? failed = await controller.importFromContent(
      fileName: 'broken.csv',
      content: 'wrong_col\n123\n',
    );

    expect(failed, isNull);
    final RouteImportState state = container.read(routeImportControllerProvider);
    expect(state.isImporting, isFalse);
    expect(state.errorMessageVi, isNotNull);
    expect(state.errorMessageVi, startsWith('Không thể đọc file tuyến cáp'));

    controller.clearError();
    expect(container.read(routeImportControllerProvider).errorMessageVi, isNull);
  });
}
