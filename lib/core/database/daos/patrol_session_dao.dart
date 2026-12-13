import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables/patrol_sessions_table.dart';

part 'patrol_session_dao.g.dart';

@DriftAccessor(tables: <Type>[PatrolSessions])
class PatrolSessionDao extends DatabaseAccessor<AppDatabase>
    with _$PatrolSessionDaoMixin {
  PatrolSessionDao(super.attachedDatabase);

  Future<PatrolSessionRow?> getById(String id) {
    return (select(patrolSessions)
          ..where((PatrolSessions t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  Stream<PatrolSessionRow?> watchById(String id) {
    return (select(patrolSessions)
          ..where((PatrolSessions t) => t.id.equals(id)))
        .watchSingleOrNull();
  }

  Future<PatrolSessionRow?> getOngoingSession() {
    return (select(patrolSessions)
          ..where(
            (PatrolSessions t) =>
                t.status.isIn(const <String>['active', 'paused']),
          )
          ..orderBy(<OrderingTerm Function(PatrolSessions)>[
            (PatrolSessions t) => OrderingTerm.desc(t.startedAt),
          ])
          ..limit(1))
        .getSingleOrNull();
  }

  Stream<PatrolSessionRow?> watchOngoingSession() {
    return (select(patrolSessions)
          ..where(
            (PatrolSessions t) =>
                t.status.isIn(const <String>['active', 'paused']),
          )
          ..orderBy(<OrderingTerm Function(PatrolSessions)>[
            (PatrolSessions t) => OrderingTerm.desc(t.startedAt),
          ])
          ..limit(1))
        .watchSingleOrNull();
  }

  Future<List<PatrolSessionRow>> getEndedLocalSessions() {
    return (select(patrolSessions)
          ..where((PatrolSessions t) => t.status.equals('ended_local'))
          ..orderBy(<OrderingTerm Function(PatrolSessions)>[
            (PatrolSessions t) => OrderingTerm.desc(t.endedAt),
          ]))
        .get();
  }

  Future<List<PatrolSessionRow>> getPendingOrFailedSessions({
    bool includeFailed = true,
  }) {
    final List<String> statuses = includeFailed
        ? const <String>['pending', 'failed']
        : const <String>['pending'];
    return (select(patrolSessions)
          ..where((PatrolSessions t) => t.syncStatus.isIn(statuses))
          ..orderBy(<OrderingTerm Function(PatrolSessions)>[
            (PatrolSessions t) => OrderingTerm.asc(t.createdAt),
          ]))
        .get();
  }

  Future<int> countAllPendingOrFailed() async {
    final Expression<int> countExp = patrolSessions.id.count();
    final TypedResult row = await (selectOnly(patrolSessions)
          ..addColumns(<Expression<Object>>[countExp])
          ..where(
            patrolSessions.syncStatus.isIn(const <String>[
              'pending',
              'syncing',
              'failed',
            ]),
          ))
        .getSingle();
    return row.read(countExp) ?? 0;
  }

  Stream<List<PatrolSessionRow>> watchHistoryForTechnician(
    String technicianId,
  ) {
    return (select(patrolSessions)
          ..where((PatrolSessions t) => t.technicianId.equals(technicianId))
          ..orderBy(<OrderingTerm Function(PatrolSessions)>[
            (PatrolSessions t) => OrderingTerm.desc(t.startedAt),
          ]))
        .watch();
  }

  Stream<List<PatrolSessionRow>> watchAllHistory() {
    return (select(patrolSessions)
          ..orderBy(<OrderingTerm Function(PatrolSessions)>[
            (PatrolSessions t) => OrderingTerm.desc(t.startedAt),
          ]))
        .watch();
  }

  Future<void> insertSession(PatrolSessionsCompanion session) async {
    await into(patrolSessions).insert(session);
  }

  Future<void> upsertSession(PatrolSessionsCompanion session) async {
    await into(patrolSessions).insertOnConflictUpdate(session);
  }

  Future<int> updateLifecycleStatus({
    required String id,
    required String status,
    String? pausedAt,
    bool clearPausedAt = false,
    String? endedAt,
    int? activeDurationSec,
    int? currentSegmentIndex,
    String? summaryNote,
    String? submittedAt,
    String? syncStatus,
    required String updatedAt,
  }) {
    return (update(patrolSessions)..where((PatrolSessions t) => t.id.equals(id)))
        .write(
      PatrolSessionsCompanion(
        status: Value<String>(status),
        pausedAt: clearPausedAt
            ? const Value<String?>(null)
            : (pausedAt != null
                  ? Value<String?>(pausedAt)
                  : const Value<String?>.absent()),
        endedAt: endedAt != null
            ? Value<String?>(endedAt)
            : const Value<String?>.absent(),
        activeDurationSec: activeDurationSec != null
            ? Value<int>(activeDurationSec)
            : const Value<int>.absent(),
        currentSegmentIndex: currentSegmentIndex != null
            ? Value<int>(currentSegmentIndex)
            : const Value<int>.absent(),
        summaryNote: summaryNote != null
            ? Value<String?>(summaryNote)
            : const Value<String?>.absent(),
        submittedAt: submittedAt != null
            ? Value<String?>(submittedAt)
            : const Value<String?>.absent(),
        syncStatus: syncStatus != null
            ? Value<String>(syncStatus)
            : const Value<String>.absent(),
        updatedAt: Value<String>(updatedAt),
      ),
    );
  }

  Future<void> addDistanceAndDuration({
    required String id,
    required double deltaDistanceM,
    required int activeDurationSec,
    required String updatedAt,
  }) {
    return transaction(() async {
      final PatrolSessionRow? current = await getById(id);
      if (current == null) return;
      final double nextDistance =
          current.totalDistanceM + (deltaDistanceM < 0 ? 0.0 : deltaDistanceM);
      await (update(patrolSessions)
            ..where((PatrolSessions t) => t.id.equals(id)))
          .write(
        PatrolSessionsCompanion(
          totalDistanceM: Value<double>(nextDistance),
          activeDurationSec: Value<int>(activeDurationSec),
          updatedAt: Value<String>(updatedAt),
        ),
      );
    });
  }

  Future<int> updateSyncStatus({
    required String id,
    required String syncStatus,
    String? lastSyncError,
    bool clearLastSyncError = false,
    String? status,
    required String updatedAt,
  }) {
    return (update(patrolSessions)..where((PatrolSessions t) => t.id.equals(id)))
        .write(
      PatrolSessionsCompanion(
        syncStatus: Value<String>(syncStatus),
        lastSyncError: clearLastSyncError
            ? const Value<String?>(null)
            : (lastSyncError != null
                  ? Value<String?>(lastSyncError)
                  : const Value<String?>.absent()),
        status: status != null
            ? Value<String>(status)
            : const Value<String>.absent(),
        updatedAt: Value<String>(updatedAt),
      ),
    );
  }

  Future<int> resetStuckSyncingToPending({required String updatedAt}) {
    return (update(patrolSessions)
          ..where((PatrolSessions t) => t.syncStatus.equals('syncing')))
        .write(
      PatrolSessionsCompanion(
        syncStatus: const Value<String>('pending'),
        updatedAt: Value<String>(updatedAt),
      ),
    );
  }
}
