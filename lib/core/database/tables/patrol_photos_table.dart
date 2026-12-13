// ignore_for_file: recursive_getters

import 'package:drift/drift.dart';

import 'patrol_sessions_table.dart';

@DataClassName('PatrolPhotoRow')
@TableIndex(
  name: 'idx_photos_patrol_captured',
  columns: <Object>{#patrolId, #capturedAt},
)
@TableIndex(
  name: 'idx_photos_sync_queue',
  columns: <Object>{#syncStatus, #createdAt},
)
@TableIndex(
  name: 'idx_photos_retention',
  columns: <Object>{#syncStatus, #localFileDeleted},
)
class PatrolPhotos extends Table {
  TextColumn get id => text()();
  TextColumn get patrolId => text()
      .references(PatrolSessions, #id, onDelete: KeyAction.cascade)();
  TextColumn get localFilePath => text()();
  IntColumn get localFileDeleted => integer()
      .withDefault(const Constant(0))
      .check(localFileDeleted.isIn(const <int>[0, 1]))();
  TextColumn get fileName => text()();
  IntColumn get fileSizeBytes =>
      integer().check(fileSizeBytes.isBiggerThanValue(0))();
  TextColumn get fileSha256 => text().check(fileSha256.length.equals(64))();
  TextColumn get remoteStoragePath => text().nullable()();
  RealColumn get latitude =>
      real().check(latitude.isBetweenValues(-90.0, 90.0))();
  RealColumn get longitude =>
      real().check(longitude.isBetweenValues(-180.0, 180.0))();
  RealColumn get altitude => real().nullable()();
  TextColumn get capturedAt => text()();
  TextColumn get watermarkText => text()();
  IntColumn get exifWritten => integer()
      .withDefault(const Constant(1))
      .check(exifWritten.isIn(const <int>[0, 1]))();
  TextColumn get note => text().nullable()();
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
