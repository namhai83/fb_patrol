import 'package:drift/drift.dart';
import 'package:fiber_patrol/core/database/app_database.dart';
import 'package:fiber_patrol/core/database/tables/patrol_sessions_table.dart';

import '../../domain/entities/gps_point_entity.dart';
import '../../domain/entities/patrol_session_entity.dart';

/// Nguồn dữ liệu SQLite cục bộ (Drift SSOT) cho tính năng Tuần tra.
class PatrolLocalDatasource {
  PatrolLocalDatasource(this._db);

  final AppDatabase _db;

  Future<T> runInTransaction<T>(Future<T> Function() action) {
    return _db.transaction(action);
  }

  Future<TechnicianSessionRow?> getActiveTechnicianSession() {
    return _db.technicianSessionDao.getActiveSession();
  }

  Future<AppSettingsRow> getAppSettings() {
    return _db.appSettingsDao.getSettings();
  }

  Future<PatrolSessionEntity?> getSessionById(String patrolId) async {
    final PatrolSessionRow? row = await _db.patrolSessionDao.getById(patrolId);
    return row == null ? null : mapSessionRow(row);
  }

  Stream<PatrolSessionEntity?> watchSessionById(String patrolId) {
    return _db.patrolSessionDao.watchById(patrolId).map(
      (PatrolSessionRow? row) => row == null ? null : mapSessionRow(row),
    );
  }

  Future<PatrolSessionEntity?> getOngoingSession() async {
    final PatrolSessionRow? row = await _db.patrolSessionDao.getOngoingSession();
    return row == null ? null : mapSessionRow(row);
  }

  Stream<PatrolSessionEntity?> watchOngoingSession() {
    return _db.patrolSessionDao.watchOngoingSession().map(
      (PatrolSessionRow? row) => row == null ? null : mapSessionRow(row),
    );
  }

  Future<List<PatrolSessionEntity>> getEndedLocalSessions() async {
    final List<PatrolSessionRow> rows =
        await _db.patrolSessionDao.getEndedLocalSessions();
    return rows.map(mapSessionRow).toList(growable: false);
  }

  Stream<List<PatrolSessionEntity>> watchHistoryForTechnician(
    String technicianId,
  ) {
    return _db.patrolSessionDao
        .watchHistoryForTechnician(technicianId)
        .map((List<PatrolSessionRow> rows) => rows.map(mapSessionRow).toList(growable: false));
  }

  Stream<List<PatrolSessionEntity>> watchAllHistory() {
    return _db.patrolSessionDao
        .watchAllHistory()
        .map((List<PatrolSessionRow> rows) => rows.map(mapSessionRow).toList(growable: false));
  }

  Future<List<GpsPointEntity>> getPointsForPatrol(String patrolId) async {
    final List<GpsPointRow> rows =
        await _db.gpsPointDao.getPointsForPatrol(patrolId);
    return rows.map(mapGpsPointRow).toList(growable: false);
  }

  Stream<List<GpsPointEntity>> watchPointsForPatrol(String patrolId) {
    return _db.gpsPointDao
        .watchPointsForPatrol(patrolId)
        .map((List<GpsPointRow> rows) => rows.map(mapGpsPointRow).toList(growable: false));
  }

  Stream<int> watchPendingGpsCount(String patrolId) {
    return _db.gpsPointDao.watchPendingCountForPatrol(patrolId);
  }

  Future<({int lastSeq, int lastSeg})> getLastSequenceAndSegment(
    String patrolId,
  ) {
    return _db.gpsPointDao.getLastSequenceAndSegment(patrolId);
  }

  Future<void> insertSession(PatrolSessionsCompanion companion) {
    return _db.patrolSessionDao.insertSession(companion);
  }

  Future<void> deleteSessionCascade(String patrolId) async {
    await (_db.delete(_db.patrolSessions)
          ..where((PatrolSessions t) => t.id.equals(patrolId)))
        .go();
  }

  Future<int> countPointsForPatrol(String patrolId) {
    return _db.gpsPointDao.countForPatrol(patrolId);
  }

  Future<int> updateLifecycleStatus({
    required String id,
    required String status,
    String? pausedAt,
    bool clearPausedAt = false,
    String? endedAt,
    int? activeDurationSec,
    int? currentSegmentIndex,
    String? syncStatus,
    required String updatedAt,
  }) {
    return _db.patrolSessionDao.updateLifecycleStatus(
      id: id,
      status: status,
      pausedAt: pausedAt,
      clearPausedAt: clearPausedAt,
      endedAt: endedAt,
      activeDurationSec: activeDurationSec,
      currentSegmentIndex: currentSegmentIndex,
      syncStatus: syncStatus,
      updatedAt: updatedAt,
    );
  }

  Future<int> updateEndedSession({
    required String id,
    required String endedAt,
    required int activeDurationSec,
    required double totalDistanceM,
    required String updatedAt,
  }) {
    return (_db.update(_db.patrolSessions)
          ..where((PatrolSessions t) => t.id.equals(id)))
        .write(
      PatrolSessionsCompanion(
        status: const Value<String>('ended_local'),
        pausedAt: const Value<String?>(null),
        endedAt: Value<String?>(endedAt),
        activeDurationSec: Value<int>(activeDurationSec < 0 ? 0 : activeDurationSec),
        totalDistanceM: Value<double>(totalDistanceM < 0.0 ? 0.0 : totalDistanceM),
        syncStatus: const Value<String>('pending'),
        updatedAt: Value<String>(updatedAt),
      ),
    );
  }

  Future<void> insertPointAndUpdatePatrol({
    required GpsPointsCompanion point,
    required double deltaDistanceM,
    required int activeDurationSec,
    required String updatedAt,
  }) {
    return _db.gpsPointDao.insertPointAndUpdatePatrol(
      point: point,
      deltaDistanceM: deltaDistanceM,
      activeDurationSec: activeDurationSec,
      updatedAt: updatedAt,
    );
  }

  Future<void> enqueueOutboxTask(SyncOutboxCompanion task) {
    return _db.syncOutboxDao.enqueueTask(task);
  }

  Future<void> deleteOutboxTaskById(String taskId) async {
    await (_db.delete(_db.syncOutbox)..where((t) => t.id.equals(taskId))).go();
  }

  static PatrolSessionEntity mapSessionRow(PatrolSessionRow row) {
    return PatrolSessionEntity(
      id: row.id,
      technicianId: row.technicianId,
      technicianEmail: row.technicianEmail,
      technicianName: row.technicianName,
      routeCode: row.routeCode,
      patrolName: row.patrolName,
      initialNote: row.initialNote,
      referenceRouteId: row.referenceRouteId,
      referenceRouteName: row.referenceRouteName,
      status: row.status,
      gpsIntervalSec: row.gpsIntervalSec,
      gpsDistanceFilterM: row.gpsDistanceFilterM,
      startedAt: DateTime.parse(row.startedAt).toUtc(),
      pausedAt:
          row.pausedAt != null ? DateTime.parse(row.pausedAt!).toUtc() : null,
      endedAt: row.endedAt != null ? DateTime.parse(row.endedAt!).toUtc() : null,
      activeDurationSec: row.activeDurationSec,
      totalDistanceM: row.totalDistanceM,
      currentSegmentIndex: row.currentSegmentIndex,
      summaryNote: row.summaryNote,
      submittedAt: row.submittedAt != null
          ? DateTime.parse(row.submittedAt!).toUtc()
          : null,
      syncStatus: row.syncStatus,
      lastSyncError: row.lastSyncError,
      createdAt: DateTime.parse(row.createdAt).toUtc(),
      updatedAt: DateTime.parse(row.updatedAt).toUtc(),
    );
  }

  static GpsPointEntity mapGpsPointRow(GpsPointRow row) {
    return GpsPointEntity(
      id: row.id,
      patrolId: row.patrolId,
      sequenceNo: row.sequenceNo,
      segmentIndex: row.segmentIndex,
      latitude: row.latitude,
      longitude: row.longitude,
      altitude: row.altitude,
      accuracy: row.accuracy,
      speed: row.speed,
      timestamp: DateTime.parse(row.timestamp).toUtc(),
      syncStatus: row.syncStatus,
      syncedAt:
          row.syncedAt != null ? DateTime.parse(row.syncedAt!).toUtc() : null,
      createdAt: DateTime.parse(row.createdAt).toUtc(),
    );
  }
}
