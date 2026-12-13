// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'patrol_session_dao.dart';

// ignore_for_file: type=lint
mixin _$PatrolSessionDaoMixin on DatabaseAccessor<AppDatabase> {
  $ReferenceRoutesTable get referenceRoutes => attachedDatabase.referenceRoutes;
  $PatrolSessionsTable get patrolSessions => attachedDatabase.patrolSessions;
  PatrolSessionDaoManager get managers => PatrolSessionDaoManager(this);
}

class PatrolSessionDaoManager {
  final _$PatrolSessionDaoMixin _db;
  PatrolSessionDaoManager(this._db);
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
}
