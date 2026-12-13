// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'patrol_report_dao.dart';

// ignore_for_file: type=lint
mixin _$PatrolReportDaoMixin on DatabaseAccessor<AppDatabase> {
  $ReferenceRoutesTable get referenceRoutes => attachedDatabase.referenceRoutes;
  $PatrolSessionsTable get patrolSessions => attachedDatabase.patrolSessions;
  $PatrolReportsTable get patrolReports => attachedDatabase.patrolReports;
  $GpsPointsTable get gpsPoints => attachedDatabase.gpsPoints;
  $PatrolPhotosTable get patrolPhotos => attachedDatabase.patrolPhotos;
  PatrolReportDaoManager get managers => PatrolReportDaoManager(this);
}

class PatrolReportDaoManager {
  final _$PatrolReportDaoMixin _db;
  PatrolReportDaoManager(this._db);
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
  $$PatrolReportsTableTableManager get patrolReports =>
      $$PatrolReportsTableTableManager(_db.attachedDatabase, _db.patrolReports);
  $$GpsPointsTableTableManager get gpsPoints =>
      $$GpsPointsTableTableManager(_db.attachedDatabase, _db.gpsPoints);
  $$PatrolPhotosTableTableManager get patrolPhotos =>
      $$PatrolPhotosTableTableManager(_db.attachedDatabase, _db.patrolPhotos);
}
