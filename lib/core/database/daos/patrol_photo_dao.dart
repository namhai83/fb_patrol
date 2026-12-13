import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables/patrol_photos_table.dart';

part 'patrol_photo_dao.g.dart';

@DriftAccessor(tables: <Type>[PatrolPhotos])
class PatrolPhotoDao extends DatabaseAccessor<AppDatabase>
    with _$PatrolPhotoDaoMixin {
  PatrolPhotoDao(super.attachedDatabase);

  Future<void> insertPhoto(PatrolPhotosCompanion photo) async {
    await into(patrolPhotos).insert(photo);
  }

  Future<PatrolPhotoRow?> getById(String id) {
    return (select(patrolPhotos)..where((PatrolPhotos t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  Stream<List<PatrolPhotoRow>> watchPhotosForPatrol(String patrolId) {
    return (select(patrolPhotos)
          ..where((PatrolPhotos t) => t.patrolId.equals(patrolId))
          ..orderBy(<OrderingTerm Function(PatrolPhotos)>[
            (PatrolPhotos t) => OrderingTerm.asc(t.capturedAt),
          ]))
        .watch();
  }

  Future<List<PatrolPhotoRow>> getPhotosForPatrol(String patrolId) {
    return (select(patrolPhotos)
          ..where((PatrolPhotos t) => t.patrolId.equals(patrolId))
          ..orderBy(<OrderingTerm Function(PatrolPhotos)>[
            (PatrolPhotos t) => OrderingTerm.asc(t.capturedAt),
          ]))
        .get();
  }

  Stream<int> watchPendingPhotoCount(String patrolId) {
    final Expression<int> countExp = patrolPhotos.id.count();
    return (selectOnly(patrolPhotos)
          ..addColumns(<Expression<Object>>[countExp])
          ..where(
            patrolPhotos.patrolId.equals(patrolId) &
                patrolPhotos.syncStatus.isIn(const <String>[
                  'pending',
                  'failed',
                ]) &
                patrolPhotos.localFileDeleted.equals(0),
          ))
        .watchSingle()
        .map((TypedResult r) => r.read(countExp) ?? 0);
  }

  Future<int> countPendingPhotosForPatrol(
    String patrolId, {
    bool includeFailed = true,
  }) async {
    final List<String> statuses = includeFailed
        ? const <String>['pending', 'syncing', 'failed']
        : const <String>['pending', 'syncing'];
    final Expression<int> countExp = patrolPhotos.id.count();
    final TypedResult row = await (selectOnly(patrolPhotos)
          ..addColumns(<Expression<Object>>[countExp])
          ..where(
            patrolPhotos.patrolId.equals(patrolId) &
                patrolPhotos.syncStatus.isIn(statuses),
          ))
        .getSingle();
    return row.read(countExp) ?? 0;
  }

  Future<int> countForPatrol(String patrolId) async {
    final Expression<int> countExp = patrolPhotos.id.count();
    final TypedResult row = await (selectOnly(patrolPhotos)
          ..addColumns(<Expression<Object>>[countExp])
          ..where(patrolPhotos.patrolId.equals(patrolId)))
        .getSingle();
    return row.read(countExp) ?? 0;
  }

  Future<int> countAllPendingOrFailed() async {
    final Expression<int> countExp = patrolPhotos.id.count();
    final TypedResult row = await (selectOnly(patrolPhotos)
          ..addColumns(<Expression<Object>>[countExp])
          ..where(
            patrolPhotos.syncStatus.isIn(const <String>[
              'pending',
              'syncing',
              'failed',
            ]),
          ))
        .getSingle();
    return row.read(countExp) ?? 0;
  }

  Future<List<PatrolPhotoRow>> getUploadQueueForPatrol(
    String patrolId, {
    bool includeFailed = false,
  }) {
    final List<String> statuses = includeFailed
        ? const <String>['pending', 'failed']
        : const <String>['pending'];
    return (select(patrolPhotos)
          ..where(
            (PatrolPhotos t) =>
                t.patrolId.equals(patrolId) &
                t.syncStatus.isIn(statuses) &
                t.localFileDeleted.equals(0),
          )
          ..orderBy(<OrderingTerm Function(PatrolPhotos)>[
            (PatrolPhotos t) => OrderingTerm.asc(t.capturedAt),
          ]))
        .get();
  }

  Future<PatrolPhotoRow?> claimForUpload(
    String photoId, {
    bool includeFailed = false,
  }) {
    final List<String> statuses = includeFailed
        ? const <String>['pending', 'failed']
        : const <String>['pending'];
    return transaction(() async {
      final PatrolPhotoRow? row = await (select(patrolPhotos)
            ..where(
              (PatrolPhotos t) =>
                  t.id.equals(photoId) &
                  t.syncStatus.isIn(statuses) &
                  t.localFileDeleted.equals(0),
            ))
          .getSingleOrNull();
      if (row == null) return null;

      await (update(patrolPhotos)
            ..where((PatrolPhotos t) => t.id.equals(photoId)))
          .write(
        const PatrolPhotosCompanion(syncStatus: Value<String>('syncing')),
      );
      return row.copyWith(syncStatus: 'syncing');
    });
  }

  Future<int> markSynced({
    required String id,
    required String remoteStoragePath,
    required String syncedAt,
  }) {
    return (update(patrolPhotos)..where((PatrolPhotos t) => t.id.equals(id)))
        .write(
      PatrolPhotosCompanion(
        syncStatus: const Value<String>('synced'),
        remoteStoragePath: Value<String?>(remoteStoragePath),
        lastSyncError: const Value<String?>(null),
        syncedAt: Value<String?>(syncedAt),
      ),
    );
  }

  Future<int> markFailed({required String id, required String error}) {
    return (update(patrolPhotos)..where((PatrolPhotos t) => t.id.equals(id)))
        .write(
      PatrolPhotosCompanion(
        syncStatus: const Value<String>('failed'),
        lastSyncError: Value<String?>(error),
      ),
    );
  }

  Future<int> markPending({required String id, String? error}) {
    return (update(patrolPhotos)..where((PatrolPhotos t) => t.id.equals(id)))
        .write(
      PatrolPhotosCompanion(
        syncStatus: const Value<String>('pending'),
        lastSyncError: error != null
            ? Value<String?>(error)
            : const Value<String?>.absent(),
      ),
    );
  }

  Future<int> updateFileIntegrity({
    required String id,
    required String fileSha256,
    required int fileSizeBytes,
  }) {
    return (update(patrolPhotos)..where((PatrolPhotos t) => t.id.equals(id)))
        .write(
      PatrolPhotosCompanion(
        fileSha256: Value<String>(fileSha256),
        fileSizeBytes: Value<int>(fileSizeBytes),
      ),
    );
  }

  Future<int> markLocalFilesDeleted(List<String> photoIds) {
    if (photoIds.isEmpty) return Future<int>.value(0);
    return (update(patrolPhotos)
          ..where(
            (PatrolPhotos t) =>
                t.id.isIn(photoIds) & t.syncStatus.equals('synced'),
          ))
        .write(const PatrolPhotosCompanion(localFileDeleted: Value<int>(1)));
  }

  Future<int> resetStuckSyncingToPending() {
    return (update(patrolPhotos)
          ..where((PatrolPhotos t) => t.syncStatus.equals('syncing')))
        .write(
      const PatrolPhotosCompanion(syncStatus: Value<String>('pending')),
    );
  }
}
