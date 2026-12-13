// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'reference_route_dao.dart';

// ignore_for_file: type=lint
mixin _$ReferenceRouteDaoMixin on DatabaseAccessor<AppDatabase> {
  $ReferenceRoutesTable get referenceRoutes => attachedDatabase.referenceRoutes;
  $ReferenceWaypointsTable get referenceWaypoints =>
      attachedDatabase.referenceWaypoints;
  ReferenceRouteDaoManager get managers => ReferenceRouteDaoManager(this);
}

class ReferenceRouteDaoManager {
  final _$ReferenceRouteDaoMixin _db;
  ReferenceRouteDaoManager(this._db);
  $$ReferenceRoutesTableTableManager get referenceRoutes =>
      $$ReferenceRoutesTableTableManager(
        _db.attachedDatabase,
        _db.referenceRoutes,
      );
  $$ReferenceWaypointsTableTableManager get referenceWaypoints =>
      $$ReferenceWaypointsTableTableManager(
        _db.attachedDatabase,
        _db.referenceWaypoints,
      );
}
