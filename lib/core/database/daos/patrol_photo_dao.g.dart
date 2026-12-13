// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'patrol_photo_dao.dart';

// ignore_for_file: type=lint
mixin _$PatrolPhotoDaoMixin on DatabaseAccessor<AppDatabase> {
  $ReferenceRoutesTable get referenceRoutes => attachedDatabase.referenceRoutes;
  $PatrolSessionsTable get patrolSessions => attachedDatabase.patrolSessions;
  $PatrolPhotosTable get patrolPhotos => attachedDatabase.patrolPhotos;
  PatrolPhotoDaoManager get managers => PatrolPhotoDaoManager(this);
}

class PatrolPhotoDaoManager {
  final _$PatrolPhotoDaoMixin _db;
  PatrolPhotoDaoManager(this._db);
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
  $$PatrolPhotosTableTableManager get patrolPhotos =>
      $$PatrolPhotosTableTableManager(_db.attachedDatabase, _db.patrolPhotos);
}
