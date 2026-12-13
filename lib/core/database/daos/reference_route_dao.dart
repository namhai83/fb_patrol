import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables/reference_routes_table.dart';
import '../tables/reference_waypoints_table.dart';

part 'reference_route_dao.g.dart';

@DriftAccessor(tables: <Type>[ReferenceRoutes, ReferenceWaypoints])
class ReferenceRouteDao extends DatabaseAccessor<AppDatabase>
    with _$ReferenceRouteDaoMixin {
  ReferenceRouteDao(super.attachedDatabase);

  Stream<List<ReferenceRouteRow>> watchAllRoutes() {
    return (select(referenceRoutes)
          ..orderBy(<OrderingTerm Function(ReferenceRoutes)>[
            (ReferenceRoutes t) => OrderingTerm.desc(t.importedAt),
          ]))
        .watch();
  }

  Future<List<ReferenceRouteRow>> getAllRoutes() {
    return (select(referenceRoutes)
          ..orderBy(<OrderingTerm Function(ReferenceRoutes)>[
            (ReferenceRoutes t) => OrderingTerm.desc(t.importedAt),
          ]))
        .get();
  }

  Future<ReferenceRouteRow?> getRouteById(String id) {
    return (select(referenceRoutes)
          ..where((ReferenceRoutes t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  Stream<ReferenceRouteRow?> watchRouteById(String id) {
    return (select(referenceRoutes)
          ..where((ReferenceRoutes t) => t.id.equals(id)))
        .watchSingleOrNull();
  }

  Stream<List<ReferenceWaypointRow>> watchWaypointsForRoute(String routeId) {
    return (select(referenceWaypoints)
          ..where((ReferenceWaypoints t) => t.routeId.equals(routeId))
          ..orderBy(<OrderingTerm Function(ReferenceWaypoints)>[
            (ReferenceWaypoints t) => OrderingTerm.asc(t.sequenceNo),
          ]))
        .watch();
  }

  Future<List<ReferenceWaypointRow>> getWaypointsForRoute(String routeId) {
    return (select(referenceWaypoints)
          ..where((ReferenceWaypoints t) => t.routeId.equals(routeId))
          ..orderBy(<OrderingTerm Function(ReferenceWaypoints)>[
            (ReferenceWaypoints t) => OrderingTerm.asc(t.sequenceNo),
          ]))
        .get();
  }

  Future<void> saveRouteWithWaypoints({
    required ReferenceRoutesCompanion route,
    required List<ReferenceWaypointsCompanion> waypoints,
  }) {
    return transaction(() async {
      await into(referenceRoutes).insertOnConflictUpdate(route);
      if (route.id.present) {
        await (delete(referenceWaypoints)
              ..where((ReferenceWaypoints t) => t.routeId.equals(route.id.value)))
            .go();
      }
      if (waypoints.isNotEmpty) {
        await batch((Batch b) {
          b.insertAll(referenceWaypoints, waypoints);
        });
      }
    });
  }

  Future<int> deleteRouteById(String id) {
    return (delete(referenceRoutes)
          ..where((ReferenceRoutes t) => t.id.equals(id)))
        .go();
  }
}
