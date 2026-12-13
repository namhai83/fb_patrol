// ignore_for_file: recursive_getters

import 'package:drift/drift.dart';

@DataClassName('ReferenceRouteRow')
@TableIndex(
  name: 'idx_ref_routes_imported',
  columns: <Object>{IndexedColumn(#importedAt, orderBy: OrderingMode.desc)},
)
class ReferenceRoutes extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get sourceFormat => text()
      .check(sourceFormat.isIn(const <String>['kml', 'geojson', 'csv']))();
  TextColumn get originalFileName => text()();
  TextColumn get polylinesJson => text()();
  IntColumn get waypointCount => integer()
      .withDefault(const Constant(0))
      .check(waypointCount.isBiggerOrEqualValue(0))();
  RealColumn get minLat => real()();
  RealColumn get maxLat => real()();
  RealColumn get minLng => real()();
  RealColumn get maxLng => real()();
  TextColumn get importedAt => text()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}
