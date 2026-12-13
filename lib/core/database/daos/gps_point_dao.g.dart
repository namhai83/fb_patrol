// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'gps_point_dao.dart';

// ignore_for_file: type=lint
mixin _$GpsPointDaoMixin on DatabaseAccessor<AppDatabase> {
  $ReferenceRoutesTable get referenceRoutes => attachedDatabase.referenceRoutes;
  $PatrolSessionsTable get patrolSessions => attachedDatabase.patrolSessions;
  $GpsPointsTable get gpsPoints => attachedDatabase.gpsPoints;
  GpsPointDaoManager get managers => GpsPointDaoManager(this);
}

class GpsPointDaoManager {
  final _$GpsPointDaoMixin _db;
  GpsPointDaoManager(this._db);
  $$ReferenceRoutesTableTableManager get referenceRoutes =>
      $$ReferenceRoutesTableTableManager(
        _db.attachedDatabase,
        _db.referenceRoutes,
      );
  $$PatrolSessionsTableTableManager get patrolSessions =>
      $$PatrolSessionsTableTableManager(
        _db.attachedDatabase,
        _db.patrolSessions,
      );
  $$GpsPointsTableTableManager get gpsPoints =>
      $$GpsPointsTableTableManager(_db.attachedDatabase, _db.gpsPoints);
}
