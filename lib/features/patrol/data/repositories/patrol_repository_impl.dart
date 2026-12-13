import 'dart:async';

import 'package:drift/drift.dart';
import 'package:fiber_patrol/core/database/app_database.dart';
import 'package:uuid/uuid.dart';

import '../../domain/constants/patrol_strings_vi.dart';
import '../../domain/entities/gps_point_entity.dart';
import '../../domain/entities/patrol_session_entity.dart';
import '../../domain/repositories/i_patrol_repository.dart';
import '../datasources/patrol_local_datasource.dart';

/// Triển khai [IPatrolRepository] trên nền tảng SQLite Drift SSOT & hàng đợi `sync_outbox`.
class PatrolRepositoryImpl implements IPatrolRepository {
  PatrolRepositoryImpl({
    required PatrolLocalDatasource localDatasource,
    this._uuid = const Uuid(),
    DateTime Function()? clock,
    this._onTriggerSync,
  })  : _local = localDatasource,
        _clock = clock ?? (() => DateTime.now().toUtc());

  final PatrolLocalDatasource _local;
  final Uuid _uuid;
  final DateTime Function() _clock;
  final void Function()? _onTriggerSync;
  final Map<String, String> _lastLifecycleOutboxIds = <String, String>{};

  @override
  Future<PatrolSessionEntity?> getSessionById(String patrolId) {
    return _local.getSessionById(patrolId);
  }

  @override
  Stream<PatrolSessionEntity?> watchSessionById(String patrolId) {
    return _local.watchSessionById(patrolId);
  }

  @override
  Future<PatrolSessionEntity?> getOngoingSession() {
    return _local.getOngoingSession();
  }

  @override
  Stream<PatrolSessionEntity?> watchOngoingSession() {
    return _local.watchOngoingSession();
  }

  @override
  Future<List<PatrolSessionEntity>> getEndedLocalSessions() {
    return _local.getEndedLocalSessions();
  }

  @override
  Stream<List<PatrolSessionEntity>> watchHistoryForTechnician(
    String technicianId,
  ) {
    return _local.watchHistoryForTechnician(technicianId);
  }

  @override
  Stream<List<PatrolSessionEntity>> watchAllHistory() {
    return _local.watchAllHistory();
  }

  @override
  Future<List<GpsPointEntity>> getPointsForPatrol(String patrolId) {
    return _local.getPointsForPatrol(patrolId);
  }

  @override
  Stream<List<GpsPointEntity>> watchPointsForPatrol(String patrolId) {
    return _local.watchPointsForPatrol(patrolId);
  }

  @override
  Stream<int> watchPendingGpsCount(String patrolId) {
    return _local.watchPendingGpsCount(patrolId);
  }

  @override
  Future<({int lastSeq, int lastSeg})> getLastSequenceAndSegment(
    String patrolId,
  ) {
    return _local.getLastSequenceAndSegment(patrolId);
  }

  @override
  Future<PatrolSessionEntity> createAndStartSession(
    StartPatrolInput input,
  ) async {
    final String routeCode = input.routeCode.trim();
    if (routeCode.isEmpty) {
      throw const PatrolDomainException(
        PatrolStringsVi.routeCodeRequiredError,
        code: 'route_code_required',
      );
    }

    final TechnicianSessionRow? activeTech =
        await _local.getActiveTechnicianSession();
    if (activeTech == null) {
      throw const PatrolDomainException(
        PatrolStringsVi.technicianNotAuthenticatedError,
        code: 'technician_not_authenticated',
      );
    }

    final AppSettingsRow settings = await _local.getAppSettings();
    final DateTime nowUtc = (input.startedAtUtc ?? _clock()).toUtc();
    final String nowIso = nowUtc.toIso8601String();
    final String patrolId = _uuid.v4();
    final String effectivePatrolName =
        (input.patrolName != null && input.patrolName!.trim().isNotEmpty)
            ? input.patrolName!.trim()
            : PatrolStringsVi.defaultPatrolName(routeCode);
    final String? cleanInitialNote =
        (input.initialNote != null && input.initialNote!.trim().isNotEmpty)
            ? input.initialNote!.trim()
            : null;
    final String? cleanRefId =
        (input.referenceRouteId != null &&
                input.referenceRouteId!.trim().isNotEmpty)
            ? input.referenceRouteId!.trim()
            : null;
    final String? cleanRefName =
        (input.referenceRouteName != null &&
                input.referenceRouteName!.trim().isNotEmpty)
            ? input.referenceRouteName!.trim()
            : null;

    await _local.runInTransaction(() async {
      await _local.insertSession(
        PatrolSessionsCompanion.insert(
          id: patrolId,
          technicianId: activeTech.technicianId,
          technicianEmail: activeTech.technicianEmail,
          technicianName: activeTech.technicianName,
          routeCode: routeCode,
          patrolName: effectivePatrolName,
          initialNote: Value<String?>(cleanInitialNote),
          referenceRouteId: Value<String?>(cleanRefId),
          referenceRouteName: Value<String?>(cleanRefName),
          status: const Value<String>('active'),
          gpsIntervalSec: Value<int>(settings.gpsIntervalSec),
          gpsDistanceFilterM: Value<double>(settings.gpsDistanceFilterM),
          startedAt: nowIso,
          activeDurationSec: const Value<int>(0),
          totalDistanceM: const Value<double>(0.0),
          currentSegmentIndex: const Value<int>(0),
          syncStatus: const Value<String>('pending'),
          createdAt: nowIso,
          updatedAt: nowIso,
        ),
      );

      await _local.enqueueOutboxTask(
        SyncOutboxCompanion.insert(
          id: _uuid.v4(),
          entityType: 'patrol_start',
          entityId: patrolId,
          patrolId: patrolId,
          createdAt: nowIso,
          updatedAt: nowIso,
        ),
      );
    });

    final PatrolSessionEntity? created = await _local.getSessionById(patrolId);
    if (created == null) {
      throw const PatrolDomainException(
        PatrolStringsVi.patrolNotFoundError,
        code: 'patrol_not_found',
      );
    }

    return created;
  }

  @override
  Future<void> abortUnstartedSession(String patrolId) async {
    _lastLifecycleOutboxIds.remove(patrolId);
    await _local.runInTransaction(() async {
      final int pointCount = await _local.countPointsForPatrol(patrolId);
      if (pointCount == 0) {
        await _local.deleteSessionCascade(patrolId);
      }
    });
  }

  @override
  Future<PatrolSessionEntity> pauseSession({
    required String patrolId,
    required int activeDurationSec,
    required DateTime nowUtc,
  }) async {
    final String nowIso = nowUtc.toUtc().toIso8601String();
    final String outboxId = _uuid.v4();
    final PatrolSessionEntity? updated = await _local.runInTransaction(() async {
      final PatrolSessionEntity? existing =
          await _local.getSessionById(patrolId);
      if (existing == null) {
        throw const PatrolDomainException(
          PatrolStringsVi.patrolNotFoundError,
          code: 'patrol_not_found',
        );
      }

      await _local.updateLifecycleStatus(
        id: patrolId,
        status: PatrolSessionStatus.paused.storageValue,
        pausedAt: nowIso,
        activeDurationSec: activeDurationSec < 0 ? 0 : activeDurationSec,
        syncStatus: PatrolSyncStatus.pending.storageValue,
        updatedAt: nowIso,
      );

      await _local.enqueueOutboxTask(
        SyncOutboxCompanion.insert(
          id: outboxId,
          entityType: 'patrol_start',
          entityId: patrolId,
          patrolId: patrolId,
          createdAt: nowIso,
          updatedAt: nowIso,
        ),
      );

      return _local.getSessionById(patrolId);
    });

    if (updated == null) {
      throw const PatrolDomainException(
        PatrolStringsVi.patrolNotFoundError,
        code: 'patrol_not_found',
      );
    }
    _lastLifecycleOutboxIds[patrolId] = outboxId;
    return updated;
  }

  @override
  Future<PatrolSessionEntity> resumeSession({
    required String patrolId,
    required DateTime nowUtc,
  }) async {
    final String nowIso = nowUtc.toUtc().toIso8601String();
    final String outboxId = _uuid.v4();
    final PatrolSessionEntity? updated = await _local.runInTransaction(() async {
      final PatrolSessionEntity? existing =
          await _local.getSessionById(patrolId);
      if (existing == null) {
        throw const PatrolDomainException(
          PatrolStringsVi.patrolNotFoundError,
          code: 'patrol_not_found',
        );
      }

      final int nextSegmentIndex = existing.currentSegmentIndex + 1;
      await _local.updateLifecycleStatus(
        id: patrolId,
        status: PatrolSessionStatus.active.storageValue,
        clearPausedAt: true,
        currentSegmentIndex: nextSegmentIndex,
        syncStatus: PatrolSyncStatus.pending.storageValue,
        updatedAt: nowIso,
      );

      await _local.enqueueOutboxTask(
        SyncOutboxCompanion.insert(
          id: outboxId,
          entityType: 'patrol_start',
          entityId: patrolId,
          patrolId: patrolId,
          createdAt: nowIso,
          updatedAt: nowIso,
        ),
      );

      return _local.getSessionById(patrolId);
    });

    if (updated == null) {
      throw const PatrolDomainException(
        PatrolStringsVi.patrolNotFoundError,
        code: 'patrol_not_found',
      );
    }
    _lastLifecycleOutboxIds[patrolId] = outboxId;
    return updated;
  }

  @override
  Future<PatrolSessionEntity> endSession({
    required String patrolId,
    required int activeDurationSec,
    required double totalDistanceM,
    required DateTime nowUtc,
  }) async {
    final String nowIso = nowUtc.toUtc().toIso8601String();
    final PatrolSessionEntity? updated = await _local.runInTransaction(() async {
      final PatrolSessionEntity? existing =
          await _local.getSessionById(patrolId);
      if (existing == null) {
        throw const PatrolDomainException(
          PatrolStringsVi.patrolNotFoundError,
          code: 'patrol_not_found',
        );
      }

      await _local.updateEndedSession(
        id: patrolId,
        endedAt: nowIso,
        activeDurationSec: activeDurationSec,
        totalDistanceM: totalDistanceM,
        updatedAt: nowIso,
      );

      await _local.enqueueOutboxTask(
        SyncOutboxCompanion.insert(
          id: _uuid.v4(),
          entityType: 'patrol_start',
          entityId: patrolId,
          patrolId: patrolId,
          createdAt: nowIso,
          updatedAt: nowIso,
        ),
      );

      return _local.getSessionById(patrolId);
    });

    if (updated == null) {
      throw const PatrolDomainException(
        PatrolStringsVi.patrolNotFoundError,
        code: 'patrol_not_found',
      );
    }
    _scheduleNonBlockingSync();
    return updated;
  }

  @override
  Future<void> recordGpsPoint({
    required String patrolId,
    required GpsSample sample,
    required int sequenceNo,
    required int segmentIndex,
    required double deltaDistanceM,
    required int activeDurationSec,
    DateTime? nowUtc,
  }) async {
    final GpsSample clean = sample.sanitized();
    final double safeAccuracy =
        (!clean.accuracy.isFinite || clean.accuracy < 0.0) ? 0.0 : clean.accuracy;
    final String nowIso = (nowUtc ?? _clock()).toUtc().toIso8601String();

    await _local.runInTransaction(() async {
      await _local.insertPointAndUpdatePatrol(
        point: GpsPointsCompanion.insert(
          id: _uuid.v4(),
          patrolId: patrolId,
          sequenceNo: sequenceNo,
          segmentIndex: Value<int>(segmentIndex),
          latitude: clean.latitude,
          longitude: clean.longitude,
          altitude: Value<double>(clean.altitude),
          accuracy: Value<double>(safeAccuracy),
          speed: Value<double>(clean.speed),
          timestamp: clean.timestamp.toUtc().toIso8601String(),
          syncStatus: const Value<String>('pending'),
          createdAt: nowIso,
        ),
        deltaDistanceM: deltaDistanceM < 0.0 ? 0.0 : deltaDistanceM,
        activeDurationSec: activeDurationSec < 0 ? 0 : activeDurationSec,
        updatedAt: nowIso,
      );

      await _local.enqueueOutboxTask(
        SyncOutboxCompanion.insert(
          id: _uuid.v4(),
          entityType: 'gps_batch',
          entityId: patrolId,
          patrolId: patrolId,
          createdAt: nowIso,
          updatedAt: nowIso,
        ),
      );
    });
  }

  @override
  Future<PatrolSessionEntity> incrementSegmentForCrashRecovery({
    required String patrolId,
    required int nextSegmentIndex,
    required int activeDurationSec,
    DateTime? nowUtc,
  }) async {
    final String nowIso = (nowUtc ?? _clock()).toUtc().toIso8601String();
    final PatrolSessionEntity? updated = await _local.runInTransaction(() async {
      await _local.updateLifecycleStatus(
        id: patrolId,
        status: PatrolSessionStatus.active.storageValue,
        clearPausedAt: true,
        currentSegmentIndex: nextSegmentIndex,
        activeDurationSec: activeDurationSec < 0 ? 0 : activeDurationSec,
        syncStatus: PatrolSyncStatus.pending.storageValue,
        updatedAt: nowIso,
      );

      await _local.enqueueOutboxTask(
        SyncOutboxCompanion.insert(
          id: _uuid.v4(),
          entityType: 'patrol_start',
          entityId: patrolId,
          patrolId: patrolId,
          createdAt: nowIso,
          updatedAt: nowIso,
        ),
      );

      return _local.getSessionById(patrolId);
    });

    if (updated == null) {
      throw const PatrolDomainException(
        PatrolStringsVi.patrolNotFoundError,
        code: 'patrol_not_found',
      );
    }
    return updated;
  }

  @override
  Future<void> restoreSessionLifecycleSnapshot(
    PatrolSessionEntity snapshot,
  ) async {
    final String? outboxId = _lastLifecycleOutboxIds.remove(snapshot.id);
    await _local.runInTransaction(() async {
      await _local.updateLifecycleStatus(
        id: snapshot.id,
        status: snapshot.status,
        pausedAt: snapshot.pausedAt?.toUtc().toIso8601String(),
        clearPausedAt: snapshot.pausedAt == null,
        endedAt: snapshot.endedAt?.toUtc().toIso8601String(),
        activeDurationSec: snapshot.activeDurationSec,
        currentSegmentIndex: snapshot.currentSegmentIndex,
        syncStatus: snapshot.syncStatus,
        updatedAt: snapshot.updatedAt.toUtc().toIso8601String(),
      );
      if (outboxId != null) {
        await _local.deleteOutboxTaskById(outboxId);
      }
    });
  }

  @override
  void triggerBackgroundSync() {
    _scheduleNonBlockingSync();
  }

  void _scheduleNonBlockingSync() {
    final void Function()? trigger = _onTriggerSync;
    if (trigger == null) return;
    unawaited(Future<void>.microtask(trigger));
  }
}
