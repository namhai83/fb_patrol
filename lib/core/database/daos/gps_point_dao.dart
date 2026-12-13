import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables/gps_points_table.dart';
import '../tables/patrol_sessions_table.dart';

part 'gps_point_dao.g.dart';

@DriftAccessor(tables: <Type>[GpsPoints, PatrolSessions])
class GpsPointDao extends DatabaseAccessor<AppDatabase>
    with _$GpsPointDaoMixin {
  GpsPointDao(super.attachedDatabase);

  Future<void> insertPoint(GpsPointsCompanion point) async {
    await into(gpsPoints).insert(point, mode: InsertMode.insertOrIgnore);
  }

  Future<void> insertBatch(List<GpsPointsCompanion> points) async {
    if (points.isEmpty) return;
    await batch((Batch b) {
      b.insertAll(gpsPoints, points, mode: InsertMode.insertOrIgnore);
    });
  }

  Future<void> insertPointAndUpdatePatrol({
    required GpsPointsCompanion point,
    required double deltaDistanceM,
    required int activeDurationSec,
    required String updatedAt,
  }) {
    return transaction(() async {
      await into(gpsPoints).insert(point, mode: InsertMode.insertOrIgnore);
      if (point.patrolId.present) {
        final String patrolId = point.patrolId.value;
        final PatrolSessionRow? current = await (select(patrolSessions)
              ..where((PatrolSessions t) => t.id.equals(patrolId)))
            .getSingleOrNull();
        if (current != null) {
          final double nextDistance =
              current.totalDistanceM +
              (deltaDistanceM < 0 ? 0.0 : deltaDistanceM);
          await (update(patrolSessions)
                ..where((PatrolSessions t) => t.id.equals(patrolId)))
              .write(
            PatrolSessionsCompanion(
              totalDistanceM: Value<double>(nextDistance),
              activeDurationSec: Value<int>(activeDurationSec),
              updatedAt: Value<String>(updatedAt),
            ),
          );
        }
      }
    });
  }

  Stream<List<GpsPointRow>> watchPointsForPatrol(String patrolId) {
    return (select(gpsPoints)
          ..where((GpsPoints t) => t.patrolId.equals(patrolId))
          ..orderBy(<OrderingTerm Function(GpsPoints)>[
            (GpsPoints t) => OrderingTerm.asc(t.sequenceNo),
          ]))
        .watch();
  }

  Future<List<GpsPointRow>> getPointsForPatrol(String patrolId) {
    return (select(gpsPoints)
          ..where((GpsPoints t) => t.patrolId.equals(patrolId))
          ..orderBy(<OrderingTerm Function(GpsPoints)>[
            (GpsPoints t) => OrderingTerm.asc(t.sequenceNo),
          ]))
        .get();
  }

  Future<({int lastSeq, int lastSeg})> getLastSequenceAndSegment(
    String patrolId,
  ) async {
    final Expression<int> maxSeqExp = gpsPoints.sequenceNo.max();
    final Expression<int> maxSegExp = gpsPoints.segmentIndex.max();
    final TypedResult? row = await (selectOnly(gpsPoints)
          ..addColumns(<Expression<Object>>[maxSeqExp, maxSegExp])
          ..where(gpsPoints.patrolId.equals(patrolId)))
        .getSingleOrNull();
    return (
      lastSeq: row?.read(maxSeqExp) ?? 0,
      lastSeg: row?.read(maxSegExp) ?? 0,
    );
  }

  Stream<int> watchPendingCountForPatrol(String patrolId) {
    final Expression<int> countExp = gpsPoints.id.count();
    return (selectOnly(gpsPoints)
          ..addColumns(<Expression<Object>>[countExp])
          ..where(
            gpsPoints.patrolId.equals(patrolId) &
                gpsPoints.syncStatus.isIn(const <String>['pending', 'failed']),
          ))
        .watchSingle()
        .map((TypedResult r) => r.read(countExp) ?? 0);
  }

  Future<int> countForPatrol(String patrolId) async {
    final Expression<int> countExp = gpsPoints.id.count();
    final TypedResult row = await (selectOnly(gpsPoints)
          ..addColumns(<Expression<Object>>[countExp])
          ..where(gpsPoints.patrolId.equals(patrolId)))
        .getSingle();
    return row.read(countExp) ?? 0;
  }

  Future<int> countUnsyncedForPatrol(
    String patrolId, {
    bool includeFailed = true,
  }) async {
    final List<String> statuses = includeFailed
        ? const <String>['pending', 'syncing', 'failed']
        : const <String>['pending', 'syncing'];
    final Expression<int> countExp = gpsPoints.id.count();
    final TypedResult row = await (selectOnly(gpsPoints)
          ..addColumns(<Expression<Object>>[countExp])
          ..where(
            gpsPoints.patrolId.equals(patrolId) &
                gpsPoints.syncStatus.isIn(statuses),
          ))
        .getSingle();
    return row.read(countExp) ?? 0;
  }

  Future<int> countAllPendingOrFailed() async {
    final Expression<int> countExp = gpsPoints.id.count();
    final TypedResult row = await (selectOnly(gpsPoints)
          ..addColumns(<Expression<Object>>[countExp])
          ..where(
            gpsPoints.syncStatus.isIn(const <String>[
              'pending',
              'syncing',
              'failed',
            ]),
          ))
        .getSingle();
    return row.read(countExp) ?? 0;
  }

  Future<List<GpsPointRow>> claimPendingBatch({
    required String patrolId,
    int limit = 100,
    bool includeFailed = false,
  }) {
    final List<String> statuses = includeFailed
        ? const <String>['pending', 'failed']
        : const <String>['pending'];
    return transaction(() async {
      final List<GpsPointRow> batchRows = await (select(gpsPoints)
            ..where(
              (GpsPoints t) =>
                  t.patrolId.equals(patrolId) & t.syncStatus.isIn(statuses),
            )
            ..orderBy(<OrderingTerm Function(GpsPoints)>[
              (GpsPoints t) => OrderingTerm.asc(t.sequenceNo),
            ])
            ..limit(limit))
          .get();

      if (batchRows.isEmpty) {
        return batchRows;
      }

      final List<String> ids =
          batchRows.map((GpsPointRow r) => r.id).toList(growable: false);
      await (update(gpsPoints)..where((GpsPoints t) => t.id.isIn(ids))).write(
        const GpsPointsCompanion(syncStatus: Value<String>('syncing')),
      );

      return batchRows
          .map((GpsPointRow r) => r.copyWith(syncStatus: 'syncing'))
          .toList(growable: false);
    });
  }

  Future<int> markBatchSynced({
    required List<String> ids,
    required String syncedAt,
  }) {
    if (ids.isEmpty) return Future<int>.value(0);
    return (update(gpsPoints)..where((GpsPoints t) => t.id.isIn(ids))).write(
      GpsPointsCompanion(
        syncStatus: const Value<String>('synced'),
        syncedAt: Value<String?>(syncedAt),
      ),
    );
  }

  Future<int> markBatchFailed({required List<String> ids}) {
    if (ids.isEmpty) return Future<int>.value(0);
    return (update(gpsPoints)..where((GpsPoints t) => t.id.isIn(ids))).write(
      const GpsPointsCompanion(syncStatus: Value<String>('failed')),
    );
  }

  Future<int> markBatchPending({required List<String> ids}) {
    if (ids.isEmpty) return Future<int>.value(0);
    return (update(gpsPoints)..where((GpsPoints t) => t.id.isIn(ids))).write(
      const GpsPointsCompanion(syncStatus: Value<String>('pending')),
    );
  }

  Future<int> resetStuckSyncingToPending() {
    return (update(gpsPoints)
          ..where((GpsPoints t) => t.syncStatus.equals('syncing')))
        .write(const GpsPointsCompanion(syncStatus: Value<String>('pending')));
  }
}
