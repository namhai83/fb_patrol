// ignore_for_file: recursive_getters

import 'package:drift/drift.dart';

import 'patrol_sessions_table.dart';

@DataClassName('PatrolReportRow')
@TableIndex(
  name: 'idx_reports_sync_queue',
  columns: <Object>{#syncStatus, #submittedAt},
)
@TableIndex(
  name: 'idx_reports_tech_submitted',
  columns: <Object>{
    #technicianId,
    IndexedColumn(#submittedAt, orderBy: OrderingMode.desc),
  },
)
class PatrolReports extends Table {
  TextColumn get id => text()();
  TextColumn get patrolId => text()
      .unique()
      .references(PatrolSessions, #id, onDelete: KeyAction.cascade)();
  TextColumn get technicianId => text()();
  TextColumn get technicianEmail => text()();
  TextColumn get technicianName => text()();
  TextColumn get routeCode => text()();
  TextColumn get patrolName => text()();
  TextColumn get initialNote => text().nullable()();
  TextColumn get referenceRouteName => text().nullable()();
  TextColumn get startedAt => text()();
  TextColumn get endedAt => text()();
  IntColumn get activeDurationSec => integer()
      .withDefault(const Constant(0))
      .check(activeDurationSec.isBiggerOrEqualValue(0))();
  RealColumn get totalDistanceM => real()
      .withDefault(const Constant(0.0))
      .check(totalDistanceM.isBiggerOrEqualValue(0.0))();
  IntColumn get gpsPointCount => integer()
      .withDefault(const Constant(0))
      .check(gpsPointCount.isBiggerOrEqualValue(0))();
  IntColumn get photoCount => integer()
      .withDefault(const Constant(0))
      .check(photoCount.isBiggerOrEqualValue(0))();
  TextColumn get summaryNote => text().nullable()();
  TextColumn get submittedAt => text()();
  TextColumn get serverReportCode => text().nullable()();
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
  TextColumn get syncedAt => text().nullable()();
  TextColumn get createdAt => text()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}
