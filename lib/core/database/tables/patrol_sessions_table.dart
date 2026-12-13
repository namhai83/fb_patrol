// ignore_for_file: recursive_getters

import 'package:drift/drift.dart';

import 'reference_routes_table.dart';

@DataClassName('PatrolSessionRow')
@TableIndex(name: 'idx_patrol_status', columns: <Object>{#status})
@TableIndex(name: 'idx_patrol_sync', columns: <Object>{#syncStatus, #updatedAt})
@TableIndex(
  name: 'idx_patrol_tech_started',
  columns: <Object>{
    #technicianId,
    IndexedColumn(#startedAt, orderBy: OrderingMode.desc),
  },
)
class PatrolSessions extends Table {
  TextColumn get id => text()();
  TextColumn get technicianId => text()();
  TextColumn get technicianEmail => text()();
  TextColumn get technicianName => text()();
  TextColumn get routeCode => text()();
  TextColumn get patrolName => text()();
  TextColumn get initialNote => text().nullable()();
  TextColumn get referenceRouteId => text()
      .nullable()
      .references(ReferenceRoutes, #id, onDelete: KeyAction.setNull)();
  TextColumn get referenceRouteName => text().nullable()();
  TextColumn get status => text()
      .withDefault(const Constant('active'))
      .check(
        status.isIn(const <String>[
          'active',
          'paused',
          'ended_local',
          'completed',
        ]),
      )();
  IntColumn get gpsIntervalSec => integer()
      .withDefault(const Constant(10))
      .check(gpsIntervalSec.isBiggerThanValue(0))();
  RealColumn get gpsDistanceFilterM => real()
      .withDefault(const Constant(15.0))
      .check(gpsDistanceFilterM.isBiggerOrEqualValue(0.0))();
  TextColumn get startedAt => text()();
  TextColumn get pausedAt => text().nullable()();
  TextColumn get endedAt => text().nullable()();
  IntColumn get activeDurationSec => integer()
      .withDefault(const Constant(0))
      .check(activeDurationSec.isBiggerOrEqualValue(0))();
  RealColumn get totalDistanceM => real()
      .withDefault(const Constant(0.0))
      .check(totalDistanceM.isBiggerOrEqualValue(0.0))();
  IntColumn get currentSegmentIndex => integer()
      .withDefault(const Constant(0))
      .check(currentSegmentIndex.isBiggerOrEqualValue(0))();
  TextColumn get summaryNote => text().nullable()();
  TextColumn get submittedAt => text().nullable()();
  TextColumn get syncStatus => text()
      .withDefault(const Constant('pending'))
      .check(
        syncStatus.isIn(const <String>[
          'pending',
          'syncing',
          'synced',
          'failed',
        ]),
      )();
  TextColumn get lastSyncError => text().nullable()();
  TextColumn get createdAt => text()();
  TextColumn get updatedAt => text()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}
