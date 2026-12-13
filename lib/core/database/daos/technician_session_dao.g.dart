// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'technician_session_dao.dart';

// ignore_for_file: type=lint
mixin _$TechnicianSessionDaoMixin on DatabaseAccessor<AppDatabase> {
  $TechnicianSessionsTable get technicianSessions =>
      attachedDatabase.technicianSessions;
  TechnicianSessionDaoManager get managers => TechnicianSessionDaoManager(this);
}

class TechnicianSessionDaoManager {
  final _$TechnicianSessionDaoMixin _db;
  TechnicianSessionDaoManager(this._db);
  $$TechnicianSessionsTableTableManager get technicianSessions =>
      $$TechnicianSessionsTableTableManager(
        _db.attachedDatabase,
        _db.technicianSessions,
      );
}
