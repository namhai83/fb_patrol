import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables/gps_points_table.dart';
import '../tables/patrol_photos_table.dart';
import '../tables/patrol_reports_table.dart';
import '../tables/patrol_sessions_table.dart';

part 'patrol_report_dao.g.dart';

@DriftAccessor(
  tables: <Type>[PatrolReports, PatrolSessions, GpsPoints, PatrolPhotos],
)
class PatrolReportDao extends DatabaseAccessor<AppDatabase>
    with _$PatrolReportDaoMixin {
  PatrolReportDao(super.attachedDatabase);

  Future<PatrolReportRow?> getByPatrolId(String patrolId) {
    return (select(patrolReports)
          ..where((PatrolReports t) => t.patrolId.equals(patrolId)))
        .getSingleOrNull();
  }

  Stream<PatrolReportRow?> watchByPatrolId(String patrolId) {
    return (select(patrolReports)
          ..where((PatrolReports t) => t.patrolId.equals(patrolId)))
        .watchSingleOrNull();
  }

  Stream<List<PatrolReportRow>> watchAllReports() {
    return (select(patrolReports)
          ..orderBy(<OrderingTerm Function(PatrolReports)>[
            (PatrolReports t) => OrderingTerm.desc(t.submittedAt),
          ]))
        .watch();
  }

  Future<List<PatrolReportRow>> getPendingOrFailedReports({
    bool includeFailed = true,
  }) {
    final List<String> statuses = includeFailed
        ? const <String>['pending', 'failed']
        : const <String>['pending'];
    return (select(patrolReports)
          ..where((PatrolReports t) => t.syncStatus.isIn(statuses))
          ..orderBy(<OrderingTerm Function(PatrolReports)>[
            (PatrolReports t) => OrderingTerm.asc(t.submittedAt),
          ]))
        .get();
  }

  Future<int> countAllPendingOrFailed() async {
    final Expression<int> countExp = patrolReports.id.count();
    final TypedResult row = await (selectOnly(patrolReports)
          ..addColumns(<Expression<Object>>[countExp])
          ..where(
            patrolReports.syncStatus.isIn(const <String>[
              'pending',
              'syncing',
              'failed',
            ]),
          ))
        .getSingle();
    return row.read(countExp) ?? 0;
  }

  Future<PatrolReportRow> upsertReportFromPatrolSnapshot({
    required String reportId,
    required String patrolId,
    required String? summaryNote,
    required String utcNow,
  }) {
    return transaction(() async {
      final PatrolSessionRow session = await (select(patrolSessions)
            ..where((PatrolSessions t) => t.id.equals(patrolId)))
          .getSingle();

      final PatrolReportRow? existing = await (select(patrolReports)
            ..where((PatrolReports t) => t.patrolId.equals(patrolId)))
          .getSingleOrNull();
      final bool preserveSynced = existing?.syncStatus == 'synced';

      final Expression<int> gpsCountExp = gpsPoints.id.count();
      final TypedResult gpsCountRow = await (selectOnly(gpsPoints)
            ..addColumns(<Expression<Object>>[gpsCountExp])
            ..where(gpsPoints.patrolId.equals(patrolId)))
          .getSingle();
      final int gpsCount = gpsCountRow.read(gpsCountExp) ?? 0;

      final Expression<int> photoCountExp = patrolPhotos.id.count();
      final TypedResult photoCountRow = await (selectOnly(patrolPhotos)
            ..addColumns(<Expression<Object>>[photoCountExp])
            ..where(patrolPhotos.patrolId.equals(patrolId)))
          .getSingle();
      final int photoCount = photoCountRow.read(photoCountExp) ?? 0;

      final String effectiveEndedAt = session.endedAt ?? utcNow;

      final PatrolReportsCompanion companion = PatrolReportsCompanion.insert(
        id: reportId,
        patrolId: patrolId,
        technicianId: session.technicianId,
        technicianEmail: session.technicianEmail,
        technicianName: session.technicianName,
        routeCode: session.routeCode,
        patrolName: session.patrolName,
        initialNote: Value<String?>(session.initialNote),
        referenceRouteName: Value<String?>(session.referenceRouteName),
        startedAt: session.startedAt,
        endedAt: effectiveEndedAt,
        activeDurationSec: Value<int>(session.activeDurationSec),
        totalDistanceM: Value<double>(session.totalDistanceM),
        gpsPointCount: Value<int>(gpsCount),
        photoCount: Value<int>(photoCount),
        summaryNote: Value<String?>(summaryNote),
        submittedAt: utcNow,
        syncStatus: const Value<String>('pending'),
        createdAt: utcNow,
      );

      await into(patrolReports).insert(
        companion,
        onConflict: DoUpdate<$PatrolReportsTable, PatrolReportRow>(
          ($PatrolReportsTable t) => PatrolReportsCompanion(
            summaryNote: Value<String?>(summaryNote),
            submittedAt: Value<String>(utcNow),
            endedAt: Value<String>(effectiveEndedAt),
            activeDurationSec: Value<int>(session.activeDurationSec),
            totalDistanceM: Value<double>(session.totalDistanceM),
            gpsPointCount: Value<int>(gpsCount),
            photoCount: Value<int>(photoCount),
            syncStatus: preserveSynced
                ? const Value<String>('synced')
                : const Value<String>('pending'),
            lastSyncError: preserveSynced
                ? const Value<String?>.absent()
                : const Value<String?>(null),
          ),
          target: <Column<Object>>[patrolReports.patrolId],
        ),
      );

      return (select(patrolReports)
            ..where((PatrolReports t) => t.patrolId.equals(patrolId)))
          .getSingle();
    });
  }

  Future<PatrolReportRow?> claimForSubmit(
    String reportId, {
    bool includeFailed = false,
  }) {
    final List<String> statuses = includeFailed
        ? const <String>['pending', 'failed']
        : const <String>['pending'];
    return transaction(() async {
      final PatrolReportRow? row = await (select(patrolReports)
            ..where(
              (PatrolReports t) =>
                  t.id.equals(reportId) & t.syncStatus.isIn(statuses),
            ))
          .getSingleOrNull();
      if (row == null) return null;

      await (update(patrolReports)
            ..where((PatrolReports t) => t.id.equals(reportId)))
          .write(
        const PatrolReportsCompanion(syncStatus: Value<String>('syncing')),
      );
      return row.copyWith(syncStatus: 'syncing');
    });
  }

  Future<int> markSynced({
    required String id,
    String? serverReportCode,
    required String syncedAt,
  }) {
    return (update(patrolReports)..where((PatrolReports t) => t.id.equals(id)))
        .write(
      PatrolReportsCompanion(
        syncStatus: const Value<String>('synced'),
        serverReportCode: serverReportCode != null
            ? Value<String?>(serverReportCode)
            : const Value<String?>.absent(),
        lastSyncError: const Value<String?>(null),
        syncedAt: Value<String?>(syncedAt),
      ),
    );
  }

  Future<int> markFailed({required String id, required String error}) {
    return (update(patrolReports)..where((PatrolReports t) => t.id.equals(id)))
        .write(
      PatrolReportsCompanion(
        syncStatus: const Value<String>('failed'),
        lastSyncError: Value<String?>(error),
      ),
    );
  }

  Future<int> markPending({required String id, String? error}) {
    return (update(patrolReports)..where((PatrolReports t) => t.id.equals(id)))
        .write(
      PatrolReportsCompanion(
        syncStatus: const Value<String>('pending'),
        lastSyncError: error != null
            ? Value<String?>(error)
            : const Value<String?>.absent(),
      ),
    );
  }

  Future<int> resetStuckSyncingToPending() {
    return (update(patrolReports)
          ..where((PatrolReports t) => t.syncStatus.equals('syncing')))
        .write(
      const PatrolReportsCompanion(syncStatus: Value<String>('pending')),
    );
  }
}
