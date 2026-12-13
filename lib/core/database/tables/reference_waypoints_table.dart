// ignore_for_file: recursive_getters

import 'package:drift/drift.dart';

import 'reference_routes_table.dart';

@DataClassName('ReferenceWaypointRow')
@TableIndex(
  name: 'idx_ref_waypoints_route_seq',
  columns: <Object>{#routeId, #sequenceNo},
)
class ReferenceWaypoints extends Table {
  TextColumn get id => text()();
  TextColumn get routeId => text()
      .references(ReferenceRoutes, #id, onDelete: KeyAction.cascade)();
  IntColumn get sequenceNo =>
      integer().check(sequenceNo.isBiggerOrEqualValue(0))();
  TextColumn get name => text().nullable()();
  TextColumn get waypointType => text()
      .withDefault(const Constant('waypoint'))
      .check(
        waypointType.isIn(const <String>[
          'pole',
          'splice_closure',
          'station',
          'waypoint',
        ]),
      )();
  TextColumn get note => text().nullable()();
  RealColumn get latitude =>
      real().check(latitude.isBetweenValues(-90.0, 90.0))();
  RealColumn get longitude =>
      real().check(longitude.isBetweenValues(-180.0, 180.0))();
  RealColumn get altitude => real().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}
