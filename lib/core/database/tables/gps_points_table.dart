// ignore_for_file: recursive_getters

import 'package:drift/drift.dart';

import 'patrol_sessions_table.dart';

@DataClassName('GpsPointRow')
@TableIndex(
  name: 'uq_gps_patrol_seq',
  columns: <Object>{#patrolId, #sequenceNo},
  unique: true,
)
@TableIndex(
  name: 'idx_gps_sync_queue',
  columns: <Object>{#syncStatus, #patrolId, #sequenceNo},
)
@TableIndex(
  name: 'idx_gps_patrol_seg',
  columns: <Object>{#patrolId, #segmentIndex, #sequenceNo},
)
class GpsPoints extends Table {
  TextColumn get id => text()();
  TextColumn get patrolId => text()
      .references(PatrolSessions, #id, onDelete: KeyAction.cascade)();
  IntColumn get sequenceNo =>
      integer().check(sequenceNo.isBiggerOrEqualValue(1))();
  IntColumn get segmentIndex => integer()
      .withDefault(const Constant(0))
      .check(segmentIndex.isBiggerOrEqualValue(0))();
  RealColumn get latitude =>
      real().check(latitude.isBetweenValues(-90.0, 90.0))();
  RealColumn get longitude =>
      real().check(longitude.isBetweenValues(-180.0, 180.0))();
  RealColumn get altitude => real().withDefault(const Constant(0.0))();
  RealColumn get accuracy => real()
      .withDefault(const Constant(0.0))
      .check(accuracy.isBiggerOrEqualValue(0.0))();
  RealColumn get speed => real()
      .withDefault(const Constant(0.0))
      .check(speed.isBiggerOrEqualValue(0.0))();
  TextColumn get timestamp => text()();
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
  TextColumn get syncedAt => text().nullable()();
  TextColumn get createdAt => text()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}
