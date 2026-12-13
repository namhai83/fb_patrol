import 'dart:async';
import 'dart:io';

import '../../config/sync_modes.dart';
import '../../constants/app_strings_vi.dart';
import '../../constants/tracking_defaults.dart';
import '../../database/app_database.dart';
import '../../network/connectivity_monitor.dart';
import '../../utils/sha256_helper.dart';
import '../data/adapters/direct_server_sync_adapter.dart';
import '../data/mappers/sync_payload_mapper.dart';
import '../domain/entities/sync_adapter_type.dart';
import '../domain/entities/sync_models.dart';
import '../domain/repositories/i_sync_repository.dart';

/// Điều phối đồng bộ Offline-First 4 bước bất biến:
/// `patrol_start` -> `gps_batch` -> `photo` -> `patrol_complete`.
class SyncCoordinator {
  SyncCoordinator({
    required AppDatabase database,
    required this._syncRepositoryProvider,
    this._syncRepositoryForSettings,
    required this._onRefreshSession,
    this._onAuthExpired,
    this._connectivityMonitor,
    this._mapper = const SyncPayloadMapper(),
    int initialGpsBatchSize = TrackingDefaults.gpsBatchSize,
  })  : _db = database,
        _initialGpsBatchSize =
            initialGpsBatchSize < 1 ? 1 : initialGpsBatchSize;

  final AppDatabase _db;
  final ISyncRepository Function() _syncRepositoryProvider;
  final FutureOr<ISyncRepository> Function(AppSettingsRow settings)?
      _syncRepositoryForSettings;
  final Future<bool> Function() _onRefreshSession;
  final void Function()? _onAuthExpired;
  final ConnectivityMonitor? _connectivityMonitor;
  final SyncPayloadMapper _mapper;
  final int _initialGpsBatchSize;

  Future<SyncRunSummary>? _activeRun;
  bool _activeRunIsPlainAutoSync = false;

  /// Thực thi đồng bộ hàng đợi cho toàn bộ phiên (hoặc 1 `patrolId` cụ thể).
  ///
  /// Khóa đồng thời (concurrency guard): các lời gọi song song không bao giờ chạy chồng
  /// chéo lên cùng một lô `gps_points` / `patrol_photos`.
  Future<SyncRunSummary> syncPending({
    String? patrolId,
    bool forceManualPhotos = false,
    bool ignoreBackoff = false,
    bool checkConnectivity = true,
  }) async {
    final bool isPlainAutoSync =
        patrolId == null && !forceManualPhotos && !ignoreBackoff;

    while (_activeRun != null) {
      final Future<SyncRunSummary> existing = _activeRun!;
      if (isPlainAutoSync && _activeRunIsPlainAutoSync) {
        return existing;
      }
      try {
        await existing;
      } catch (_) {
        // Đợi lượt chạy hiện hành kết thúc hoàn toàn trước khi kiểm tra lại _activeRun.
      }
    }

    _activeRunIsPlainAutoSync = isPlainAutoSync;
    final Future<SyncRunSummary> runFuture = _runSyncInternal(
      targetPatrolId: patrolId,
      forceManualPhotos: forceManualPhotos,
      ignoreBackoff: ignoreBackoff,
      checkConnectivity: checkConnectivity,
    );
    _activeRun = runFuture;
    try {
      return await runFuture;
    } finally {
      if (identical(_activeRun, runFuture)) {
        _activeRun = null;
        _activeRunIsPlainAutoSync = false;
      }
    }
  }

  /// Kiểm tra Mid-Session Adapter Switch Guard trước khi đổi Adapter trong Cài đặt.
  Future<AdapterSwitchCheckResult> checkCanSwitchAdapter(
    SyncAdapterType targetAdapter,
  ) async {
    final int pendingOutboxCount =
        await _db.syncOutboxDao.countActiveOutboxTasks();
    final TechnicianSessionRow? activeSession =
        await _db.technicianSessionDao.getActiveSession();

    final bool authProviderMismatch = activeSession != null &&
        ((targetAdapter == SyncAdapterType.supabaseStaging &&
                activeSession.authProvider != 'supabase') ||
            (targetAdapter == SyncAdapterType.directServer &&
                activeSession.authProvider != 'direct'));

    final bool allowed = pendingOutboxCount == 0 && !authProviderMismatch;
    return AdapterSwitchCheckResult(
      allowed: allowed,
      reasonVi: allowed ? null : AppStringsVi.adapterSwitchBlockedBody,
      pendingOutboxCount: pendingOutboxCount,
      authProviderMismatch: authProviderMismatch,
    );
  }

  Future<SyncRunSummary> _runSyncInternal({
    required String? targetPatrolId,
    required bool forceManualPhotos,
    required bool ignoreBackoff,
    required bool checkConnectivity,
  }) async {
    if (checkConnectivity && _connectivityMonitor != null) {
      final bool hasNet = await _connectivityMonitor.hasNetworkTransportNow();
      if (!hasNet) {
        return const SyncRunSummary(
          syncedSessions: 0,
          syncedGpsPoints: 0,
          syncedPhotos: 0,
          syncedReports: 0,
          pausedDueToAuth: false,
          errorsVi: <String>[],
        );
      }
    }

    final AppSettingsRow settings = await _db.appSettingsDao.getSettings();
    final ISyncRepository repo = _syncRepositoryForSettings != null
        ? await _syncRepositoryForSettings(settings)
        : _syncRepositoryProvider();
    final DirectServerSyncAdapter? directAdapter =
        repo is DirectServerSyncAdapter ? repo : null;
    directAdapter?.acquireRunLease();
    try {
      final PhotoSyncMode photoSyncMode =
          PhotoSyncMode.fromStorageValue(settings.photoSyncMode);

      final Set<String> patrolIds = await _collectCandidatePatrolIds(
        targetPatrolId: targetPatrolId,
        photoSyncMode: photoSyncMode,
        forceManualPhotos: forceManualPhotos,
        ignoreBackoff: ignoreBackoff,
      );

      final _SyncRunAccumulator acc = _SyncRunAccumulator();

      for (final String patrolId in patrolIds) {
        if (acc.pausedDueToAuth) break;
        await _syncSinglePatrol(
          repo: repo,
          patrolId: patrolId,
          photoSyncMode: photoSyncMode,
          forceManualPhotos: forceManualPhotos,
          ignoreBackoff: ignoreBackoff,
          acc: acc,
        );
      }

      return SyncRunSummary(
        syncedSessions: acc.syncedSessions,
        syncedGpsPoints: acc.syncedGpsPoints,
        syncedPhotos: acc.syncedPhotos,
        syncedReports: acc.syncedReports,
        pausedDueToAuth: acc.pausedDueToAuth,
        errorsVi: List<String>.unmodifiable(acc.errorsVi),
      );
    } finally {
      directAdapter?.releaseRunLease();
    }
  }

  Future<Set<String>> _collectCandidatePatrolIds({
    required String? targetPatrolId,
    required PhotoSyncMode photoSyncMode,
    required bool forceManualPhotos,
    required bool ignoreBackoff,
  }) async {
    if (targetPatrolId != null) {
      return <String>{targetPatrolId};
    }

    final DateTime nowUtc = DateTime.now().toUtc();
    final String nowIso = nowUtc.toIso8601String();
    final Set<String> ids = <String>{};

    final List<SyncOutboxRow> dispatchable =
        await _db.syncOutboxDao.getDispatchableTasks(
      nowUtcIso: nowIso,
      includeFailed: ignoreBackoff,
    );
    for (final SyncOutboxRow task in dispatchable) {
      ids.add(task.patrolId);
    }

    final List<PatrolSessionRow> pendingSessions =
        await _db.patrolSessionDao.getPendingOrFailedSessions(
      includeFailed: ignoreBackoff,
    );
    for (final PatrolSessionRow s in pendingSessions) {
      ids.add(s.id);
    }

    final List<PatrolReportRow> pendingReports =
        await _db.patrolReportDao.getPendingOrFailedReports(
      includeFailed: ignoreBackoff,
    );
    for (final PatrolReportRow r in pendingReports) {
      ids.add(r.patrolId);
    }

    final List<PatrolSessionRow> allSessions =
        await _db.patrolSessionDao.watchAllHistory().first;
    for (final PatrolSessionRow s in allSessions) {
      final int unsyncedGps = await _db.gpsPointDao.countUnsyncedForPatrol(
        s.id,
        includeFailed: ignoreBackoff,
      );
      if (unsyncedGps > 0) {
        ids.add(s.id);
        continue;
      }
      if (photoSyncMode == PhotoSyncMode.auto || forceManualPhotos) {
        final int unsyncedPhotos =
            await _db.patrolPhotoDao.countPendingPhotosForPatrol(
          s.id,
          includeFailed: ignoreBackoff,
        );
        if (unsyncedPhotos > 0) {
          ids.add(s.id);
        }
      }
    }

    if (!ignoreBackoff && ids.isNotEmpty) {
      final Set<String> skipPatrols = <String>{};
      for (final String patrolId in ids) {
        final PatrolSessionRow? session =
            await _db.patrolSessionDao.getById(patrolId);
        if (session == null) {
          skipPatrols.add(patrolId);
          continue;
        }
        final List<SyncOutboxRow> tasks =
            await _db.syncOutboxDao.getTasksForPatrol(patrolId);

        if (session.syncStatus != 'synced' &&
            (session.syncStatus == 'failed' ||
                !_isStepReady(
                  tasks: tasks,
                  entityType: 'patrol_start',
                  nowUtc: nowUtc,
                  ignoreBackoff: false,
                ))) {
          skipPatrols.add(patrolId);
          continue;
        }

        final bool step1Ready = (session.syncStatus != 'synced' ||
                _hasPendingOutbox(tasks, 'patrol_start')) &&
            session.syncStatus != 'failed' &&
            _isStepReady(
              tasks: tasks,
              entityType: 'patrol_start',
              nowUtc: nowUtc,
              ignoreBackoff: false,
            );
        final int pendingGps = await _db.gpsPointDao.countUnsyncedForPatrol(
          patrolId,
          includeFailed: false,
        );
        final bool step2Ready = pendingGps > 0 &&
            _isStepReady(
              tasks: tasks,
              entityType: 'gps_batch',
              nowUtc: nowUtc,
              ignoreBackoff: false,
            );
        final PatrolReportRow? report =
            await _db.patrolReportDao.getByPatrolId(patrolId);
        final bool reportPendingFlush =
            (report != null && report.syncStatus == 'pending') ||
                _hasPendingOutbox(tasks, 'patrol_complete');
        final bool shouldConsiderPhotos = photoSyncMode == PhotoSyncMode.auto ||
            forceManualPhotos ||
            reportPendingFlush;
        final int pendingPhotos = shouldConsiderPhotos
            ? await _db.patrolPhotoDao.countPendingPhotosForPatrol(
                patrolId,
                includeFailed: false,
              )
            : 0;
        final bool step3Ready = pendingPhotos > 0 &&
            _isStepReady(
              tasks: tasks,
              entityType: 'photo',
              nowUtc: nowUtc,
              ignoreBackoff: false,
            );
        final bool step4Ready = report != null &&
            report.syncStatus == 'pending' &&
            _isStepReady(
              tasks: tasks,
              entityType: 'patrol_complete',
              nowUtc: nowUtc,
              ignoreBackoff: false,
            );

        if (!step1Ready && !step2Ready && !step3Ready && !step4Ready) {
          skipPatrols.add(patrolId);
        }
      }
      ids.removeAll(skipPatrols);
    }

    return ids;
  }

  bool _hasPendingOutbox(List<SyncOutboxRow> tasks, String entityType) {
    return tasks.any(
      (SyncOutboxRow t) =>
          t.entityType == entityType &&
          (t.status == 'pending' || t.status == 'in_progress'),
    );
  }

  bool _isStepReady({
    required List<SyncOutboxRow> tasks,
    required String entityType,
    required DateTime nowUtc,
    required bool ignoreBackoff,
  }) {
    if (ignoreBackoff) return true;
    final List<SyncOutboxRow> stepTasks = tasks
        .where(
          (SyncOutboxRow t) =>
              t.entityType == entityType && t.status != 'done',
        )
        .toList(growable: false);
    if (stepTasks.isEmpty) {
      return true;
    }
    return stepTasks.any((SyncOutboxRow t) {
      if (t.status != 'pending') return false;
      if (t.nextRetryAt == null) return true;
      final DateTime? retryAt = DateTime.tryParse(t.nextRetryAt!);
      return retryAt == null || !retryAt.toUtc().isAfter(nowUtc);
    });
  }

  bool _isPhotoTaskReady({
    required List<SyncOutboxRow> tasks,
    required String photoId,
    required DateTime nowUtc,
    required bool ignoreBackoff,
  }) {
    if (ignoreBackoff) return true;
    final List<SyncOutboxRow> matching = tasks
        .where(
          (SyncOutboxRow t) =>
              t.entityType == 'photo' &&
              t.entityId == photoId &&
              t.status != 'done',
        )
        .toList(growable: false);
    if (matching.isEmpty) return true;
    return matching.any((SyncOutboxRow t) {
      if (t.status != 'pending') return false;
      if (t.nextRetryAt == null) return true;
      final DateTime? retryAt = DateTime.tryParse(t.nextRetryAt!);
      return retryAt == null || !retryAt.toUtc().isAfter(nowUtc);
    });
  }

  Future<void> _syncSinglePatrol({
    required ISyncRepository repo,
    required String patrolId,
    required PhotoSyncMode photoSyncMode,
    required bool forceManualPhotos,
    required bool ignoreBackoff,
    required _SyncRunAccumulator acc,
  }) async {
    final PatrolSessionRow? sessionRow =
        await _db.patrolSessionDao.getById(patrolId);
    if (sessionRow == null) return;

    final DateTime nowUtc = DateTime.now().toUtc();
    final List<SyncOutboxRow> tasks =
        await _db.syncOutboxDao.getTasksForPatrol(patrolId);

    // -------------------------------------------------------------------------
    // BƯỚC 1: upsertPatrolSession (kẹp active|ended_local|completed -> in_progress)
    // -------------------------------------------------------------------------
    final bool step1OutboxPending =
        await _db.syncOutboxDao.hasOutboxEntityForPatrol(
      patrolId: patrolId,
      entityType: 'patrol_start',
      includeFailed: ignoreBackoff,
    );
    if (sessionRow.syncStatus != 'synced' || step1OutboxPending) {
      final bool step1Ready = ignoreBackoff ||
          (sessionRow.syncStatus != 'failed' &&
              _isStepReady(
                tasks: tasks,
                entityType: 'patrol_start',
                nowUtc: nowUtc,
                ignoreBackoff: false,
              ));
      if (!step1Ready) {
        if (sessionRow.syncStatus != 'synced') {
          return;
        }
      } else {
        final bool step1Ok = await _runStep1Session(
          repo: repo,
          sessionRow: sessionRow,
          acc: acc,
        );
        if (!step1Ok) {
          return;
        }
      }
    }

    // -------------------------------------------------------------------------
    // BƯỚC 2: pushGpsPointsBatch theo lô 100 điểm (tự chia đôi khi gặp 413)
    // -------------------------------------------------------------------------
    final bool step2Ready = ignoreBackoff ||
        _isStepReady(
          tasks: tasks,
          entityType: 'gps_batch',
          nowUtc: nowUtc,
          ignoreBackoff: false,
        );
    if (step2Ready) {
      final bool step2Ok = await _runStep2GpsBatches(
        repo: repo,
        patrolId: patrolId,
        ignoreBackoff: ignoreBackoff,
        acc: acc,
      );
      if (!step2Ok) {
        return;
      }
    }

    // -------------------------------------------------------------------------
    // BƯỚC 3: uploadPhoto (auto mode, manual force, hoặc Report-Authorized Flush)
    // -------------------------------------------------------------------------
    final PatrolReportRow? reportRow =
        await _db.patrolReportDao.getByPatrolId(patrolId);
    final bool hasCompleteOutbox =
        await _db.syncOutboxDao.hasOutboxEntityForPatrol(
      patrolId: patrolId,
      entityType: 'patrol_complete',
      includeFailed: ignoreBackoff,
    );
    final bool reportEligibleForPhotoFlush = reportRow != null &&
        (reportRow.syncStatus == 'pending' ||
            reportRow.syncStatus == 'syncing' ||
            (ignoreBackoff && reportRow.syncStatus == 'failed'));
    final bool reportAuthorizedPhotoFlush =
        reportEligibleForPhotoFlush || hasCompleteOutbox;
    final bool shouldSyncPhotos = photoSyncMode == PhotoSyncMode.auto ||
        reportAuthorizedPhotoFlush ||
        forceManualPhotos;

    if (shouldSyncPhotos) {
      final bool step3Ready = ignoreBackoff ||
          _isStepReady(
            tasks: tasks,
            entityType: 'photo',
            nowUtc: nowUtc,
            ignoreBackoff: false,
          );
      if (step3Ready) {
        final bool step3Ok = await _runStep3Photos(
          repo: repo,
          patrolId: patrolId,
          technicianId: sessionRow.technicianId,
          ignoreBackoff: ignoreBackoff,
          nowUtc: nowUtc,
          tasks: tasks,
          acc: acc,
        );
        if (!step3Ok) {
          return;
        }
      }
    }

    // -------------------------------------------------------------------------
    // BƯỚC 4: submitCompletedReport (chỉ khi đã chốt patrol_reports & 0 GPS/Ảnh chờ)
    // -------------------------------------------------------------------------
    if (reportRow != null && reportRow.syncStatus != 'synced') {
      final bool step4Ready = ignoreBackoff ||
          (reportRow.syncStatus != 'failed' &&
              _isStepReady(
                tasks: tasks,
                entityType: 'patrol_complete',
                nowUtc: nowUtc,
                ignoreBackoff: false,
              ));
      if (step4Ready) {
        await _runStep4CompleteReport(
          repo: repo,
          patrolId: patrolId,
          technicianId: sessionRow.technicianId,
          reportRow: reportRow,
          ignoreBackoff: ignoreBackoff,
          acc: acc,
        );
      }
    } else if (hasCompleteOutbox &&
        (reportRow == null || reportRow.syncStatus == 'synced')) {
      await _db.syncOutboxDao.markDoneForPatrolAndType(
        patrolId: patrolId,
        entityType: 'patrol_complete',
        updatedAt: _nowIso(),
        includeFailed: ignoreBackoff,
      );
    }
  }

  Future<bool> _runStep1Session({
    required ISyncRepository repo,
    required PatrolSessionRow sessionRow,
    required _SyncRunAccumulator acc,
  }) async {
    final String patrolId = sessionRow.id;
    await _db.patrolSessionDao.updateSyncStatus(
      id: patrolId,
      syncStatus: 'syncing',
      updatedAt: _nowIso(),
    );

    final PatrolSessionEntity rawEntity =
        _mapper.patrolSessionFromRow(sessionRow);
    final PatrolSessionEntity clampedEntity = PatrolSessionEntity(
      id: rawEntity.id,
      technicianId: rawEntity.technicianId,
      technicianEmail: rawEntity.technicianEmail,
      technicianName: rawEntity.technicianName,
      routeCode: rawEntity.routeCode,
      patrolName: rawEntity.patrolName,
      initialNote: rawEntity.initialNote,
      referenceRouteId: rawEntity.referenceRouteId,
      referenceRouteName: rawEntity.referenceRouteName,
      status: _mapper.clampStep1Status(rawEntity.status),
      gpsIntervalSec: rawEntity.gpsIntervalSec,
      gpsDistanceFilterM: rawEntity.gpsDistanceFilterM,
      startedAt: rawEntity.startedAt,
      pausedAt: rawEntity.pausedAt,
      endedAt: rawEntity.endedAt,
      activeDurationSec: rawEntity.activeDurationSec,
      totalDistanceM: rawEntity.totalDistanceM,
      currentSegmentIndex: rawEntity.currentSegmentIndex,
      summaryNote: rawEntity.summaryNote,
      submittedAt: rawEntity.submittedAt,
      syncStatus: rawEntity.syncStatus,
      lastSyncError: rawEntity.lastSyncError,
      createdAt: rawEntity.createdAt,
      updatedAt: rawEntity.updatedAt,
    );

    try {
      await _executeWithAuthRetry<void>(
        () => repo.upsertPatrolSession(clampedEntity),
        acc: acc,
      );
      final String now = _nowIso();
      await _db.patrolSessionDao.updateSyncStatus(
        id: patrolId,
        syncStatus: 'synced',
        clearLastSyncError: true,
        updatedAt: now,
      );
      await _db.syncOutboxDao.markDoneForPatrolAndType(
        patrolId: patrolId,
        entityType: 'patrol_start',
        updatedAt: now,
      );
      acc.syncedSessions++;
      return true;
    } on SyncException catch (e) {
      if (e.statusCode == 409 && repo is ISyncRemoteStatusProbe) {
        final bool reconciled = await _tryReconcile409SessionConflict(
          probe: repo as ISyncRemoteStatusProbe,
          patrolId: patrolId,
          acc: acc,
        );
        if (reconciled) {
          return true;
        }
      }
      await _handleStepFailure(
        patrolId: patrolId,
        entityType: 'patrol_start',
        error: e,
        acc: acc,
        onMarkFailed: () => _db.patrolSessionDao.updateSyncStatus(
          id: patrolId,
          syncStatus: 'failed',
          lastSyncError: e.messageVi,
          updatedAt: _nowIso(),
        ),
        onRevertPending: () => _db.patrolSessionDao.updateSyncStatus(
          id: patrolId,
          syncStatus: 'pending',
          lastSyncError: e.messageVi,
          updatedAt: _nowIso(),
        ),
      );
      return false;
    }
  }

  Future<bool> _runStep2GpsBatches({
    required ISyncRepository repo,
    required String patrolId,
    required bool ignoreBackoff,
    required _SyncRunAccumulator acc,
  }) async {
    int currentBatchSize = _initialGpsBatchSize;

    while (true) {
      final List<GpsPointRow> claimed = await _db.gpsPointDao.claimPendingBatch(
        patrolId: patrolId,
        limit: currentBatchSize,
        includeFailed: ignoreBackoff,
      );
      if (claimed.isEmpty) {
        final int remainingUnsynced =
            await _db.gpsPointDao.countUnsyncedForPatrol(patrolId);
        if (remainingUnsynced == 0) {
          await _db.syncOutboxDao.markDoneForPatrolAndType(
            patrolId: patrolId,
            entityType: 'gps_batch',
            updatedAt: _nowIso(),
            includeFailed: ignoreBackoff,
          );
          return true;
        }
        return false;
      }

      final List<String> claimedIds =
          claimed.map((GpsPointRow r) => r.id).toList(growable: false);
      final List<GpsPointEntity> entities =
          claimed.map(_mapper.gpsPointFromRow).toList(growable: false);

      try {
        final SyncBatchResult result = await _executeWithAuthRetry<SyncBatchResult>(
          () => repo.pushGpsPointsBatch(patrolId: patrolId, points: entities),
          acc: acc,
        );

        final List<String> syncedIds = result.allSyncedIds;
        if (syncedIds.isNotEmpty) {
          await _db.gpsPointDao.markBatchSynced(
            ids: syncedIds,
            syncedAt: _nowIso(),
          );
          acc.syncedGpsPoints += syncedIds.length;
        }
        final Set<String> syncedSet = syncedIds.toSet();
        final List<String> remaining = claimedIds
            .where((String id) => !syncedSet.contains(id))
            .toList(growable: false);
        if (remaining.isNotEmpty) {
          await _db.gpsPointDao.markBatchPending(ids: remaining);
        }
      } on SyncException catch (e) {
        if (e.isPayloadTooLarge) {
          if (currentBatchSize > 1) {
            await _db.gpsPointDao.markBatchPending(ids: claimedIds);
            final int nextSize = currentBatchSize ~/ 2;
            currentBatchSize = nextSize < 1 ? 1 : nextSize;
            continue;
          }
          await _db.gpsPointDao.markBatchFailed(ids: claimedIds);
          await _recordOutboxFailure(
            patrolId: patrolId,
            entityType: 'gps_batch',
            error: e,
            acc: acc,
            permanent: true,
          );
          return false;
        }

        await _handleStepFailure(
          patrolId: patrolId,
          entityType: 'gps_batch',
          error: e,
          acc: acc,
          onMarkFailed: () => _db.gpsPointDao.markBatchFailed(ids: claimedIds),
          onRevertPending: () =>
              _db.gpsPointDao.markBatchPending(ids: claimedIds),
        );
        return false;
      }
    }
  }

  Future<bool> _runStep3Photos({
    required ISyncRepository repo,
    required String patrolId,
    required String technicianId,
    required bool ignoreBackoff,
    required DateTime nowUtc,
    required List<SyncOutboxRow> tasks,
    required _SyncRunAccumulator acc,
  }) async {
    final List<PatrolPhotoRow> queue =
        await _db.patrolPhotoDao.getUploadQueueForPatrol(
      patrolId,
      includeFailed: ignoreBackoff,
    );
    if (queue.isEmpty) {
      final int remainingPhotos =
          await _db.patrolPhotoDao.countPendingPhotosForPatrol(patrolId);
      if (remainingPhotos == 0) {
        await _db.syncOutboxDao.markDoneForPatrolAndType(
          patrolId: patrolId,
          entityType: 'photo',
          updatedAt: _nowIso(),
          includeFailed: ignoreBackoff,
        );
        return true;
      }
      return false;
    }

    for (final PatrolPhotoRow queued in queue) {
      if (!_isPhotoTaskReady(
        tasks: tasks,
        photoId: queued.id,
        nowUtc: nowUtc,
        ignoreBackoff: ignoreBackoff,
      )) {
        continue;
      }
      final PatrolPhotoRow? claimed = await _db.patrolPhotoDao.claimForUpload(
        queued.id,
        includeFailed: ignoreBackoff,
      );
      if (claimed == null) continue;

      bool retriedSha256 = false;
      PatrolPhotoRow activePhoto = claimed;

      while (true) {
        final PatrolPhotoEntity entity = _mapper.patrolPhotoFromRow(
          activePhoto,
          technicianId: technicianId,
        );
        try {
          final String remoteStoragePath =
              await _executeWithAuthRetry<String>(
            () => repo.uploadPhoto(photo: entity),
            acc: acc,
          );
          final String now = _nowIso();
          await _db.patrolPhotoDao.markSynced(
            id: activePhoto.id,
            remoteStoragePath: remoteStoragePath,
            syncedAt: now,
          );
          await _db.syncOutboxDao.markDoneForPatrolAndType(
            patrolId: patrolId,
            entityType: 'photo',
            entityId: activePhoto.id,
            updatedAt: now,
            includeFailed: ignoreBackoff,
          );
          acc.syncedPhotos++;
          break;
        } on SyncException catch (e) {
          if (e.isUnprocessableEntity &&
              !retriedSha256 &&
              await File(activePhoto.localFilePath).exists()) {
            retriedSha256 = true;
            final File f = File(activePhoto.localFilePath);
            final String freshSha = await Sha256Helper.sha256HexFromFile(f);
            final int freshSize = await f.length();
            await _db.patrolPhotoDao.updateFileIntegrity(
              id: activePhoto.id,
              fileSha256: freshSha,
              fileSizeBytes: freshSize,
            );
            activePhoto = activePhoto.copyWith(
              fileSha256: freshSha,
              fileSizeBytes: freshSize,
            );
            continue;
          }

          await _handleStepFailure(
            patrolId: patrolId,
            entityType: 'photo',
            entityId: activePhoto.id,
            error: e,
            acc: acc,
            onMarkFailed: () => _db.patrolPhotoDao.markFailed(
              id: activePhoto.id,
              error: e.messageVi,
            ),
            onRevertPending: () => _db.patrolPhotoDao.markPending(
              id: activePhoto.id,
              error: e.messageVi,
            ),
          );
          return false;
        }
      }
    }

    final int remainingPhotos =
        await _db.patrolPhotoDao.countPendingPhotosForPatrol(patrolId);
    if (remainingPhotos == 0) {
      await _db.syncOutboxDao.markDoneForPatrolAndType(
        patrolId: patrolId,
        entityType: 'photo',
        updatedAt: _nowIso(),
        includeFailed: ignoreBackoff,
      );
      return true;
    }
    return false;
  }

  Future<bool> _runStep4CompleteReport({
    required ISyncRepository repo,
    required String patrolId,
    required String technicianId,
    required PatrolReportRow reportRow,
    required bool ignoreBackoff,
    required _SyncRunAccumulator acc,
  }) async {
    // Pre-flight Guard: không được chốt completed khi còn GPS hoặc Ảnh chưa synced
    final int unsyncedGps =
        await _db.gpsPointDao.countUnsyncedForPatrol(patrolId);
    final int unsyncedPhotos =
        await _db.patrolPhotoDao.countPendingPhotosForPatrol(patrolId);
    if (unsyncedGps > 0 || unsyncedPhotos > 0) {
      return false;
    }

    final PatrolReportRow? claimedReport =
        await _db.patrolReportDao.claimForSubmit(
      reportRow.id,
      includeFailed: ignoreBackoff,
    );
    if (claimedReport == null) return true;

    bool retriedCountMismatch = false;
    final PatrolReportRow activeReport = claimedReport;

    while (true) {
      final List<PatrolPhotoRow> photos =
          await _db.patrolPhotoDao.getPhotosForPatrol(patrolId);
      final PatrolReportPayload payload = _mapper.patrolReportPayloadFromRows(
        report: activeReport,
        photos: photos,
      );

      try {
        final ReportSubmitResult result =
            await _executeWithAuthRetry<ReportSubmitResult>(
          () => repo.submitCompletedReport(payload: payload),
          acc: acc,
        );

        final String now = _nowIso();
        await _db.patrolReportDao.markSynced(
          id: activeReport.id,
          serverReportCode: result.serverReportCode,
          syncedAt: now,
        );
        await _db.patrolSessionDao.updateSyncStatus(
          id: patrolId,
          status: 'completed',
          syncStatus: 'synced',
          clearLastSyncError: true,
          updatedAt: now,
        );
        await _db.syncOutboxDao.markDoneForPatrolAndType(
          patrolId: patrolId,
          entityType: 'patrol_complete',
          updatedAt: now,
          includeFailed: ignoreBackoff,
        );
        acc.syncedReports++;
        return true;
      } on SyncException catch (e) {
        if (e.statusCode == 409 && repo is ISyncRemoteStatusProbe) {
          final bool reconciled = await _tryReconcile409ReportConflict(
            probe: repo as ISyncRemoteStatusProbe,
            patrolId: patrolId,
            reportRow: activeReport,
            acc: acc,
          );
          if (reconciled) {
            return true;
          }
        }

        if (e.isUnprocessableEntity && !retriedCountMismatch) {
          retriedCountMismatch = true;
          final DateTime retryNow = DateTime.now().toUtc();
          final List<SyncOutboxRow> retryTasks =
              await _db.syncOutboxDao.getTasksForPatrol(patrolId);
          await _runStep2GpsBatches(
            repo: repo,
            patrolId: patrolId,
            ignoreBackoff: ignoreBackoff,
            acc: acc,
          );
          await _runStep3Photos(
            repo: repo,
            patrolId: patrolId,
            technicianId: technicianId,
            ignoreBackoff: ignoreBackoff,
            nowUtc: retryNow,
            tasks: retryTasks,
            acc: acc,
          );
          final int remainingGps =
              await _db.gpsPointDao.countUnsyncedForPatrol(patrolId);
          final int remainingPhotos =
              await _db.patrolPhotoDao.countPendingPhotosForPatrol(patrolId);
          if (remainingGps == 0 && remainingPhotos == 0) {
            continue;
          }
        }

        await _handleStepFailure(
          patrolId: patrolId,
          entityType: 'patrol_complete',
          error: e,
          acc: acc,
          onMarkFailed: () => _db.patrolReportDao.markFailed(
            id: activeReport.id,
            error: e.messageVi,
          ),
          onRevertPending: () => _db.patrolReportDao.markPending(
            id: activeReport.id,
            error: e.messageVi,
          ),
        );
        return false;
      }
    }
  }

  Future<bool> _tryReconcile409SessionConflict({
    required ISyncRemoteStatusProbe probe,
    required String patrolId,
    required _SyncRunAccumulator acc,
  }) async {
    final int unsyncedGps =
        await _db.gpsPointDao.countUnsyncedForPatrol(patrolId);
    final int unsyncedPhotos =
        await _db.patrolPhotoDao.countPendingPhotosForPatrol(patrolId);
    final PatrolReportRow? localReport =
        await _db.patrolReportDao.getByPatrolId(patrolId);
    if (unsyncedGps > 0 || unsyncedPhotos > 0 || localReport == null) {
      return false;
    }

    try {
      final RemotePatrolState? remote = await _executeWithAuthRetry<RemotePatrolState?>(
        () => probe.fetchRemotePatrolState(patrolId),
        acc: acc,
      );
      if (remote == null || remote.status != 'completed') {
        return false;
      }
      if (remote.reportId != null && remote.reportId != localReport.id) {
        return false;
      }
      final String now = _nowIso();
      await _db.patrolSessionDao.updateSyncStatus(
        id: patrolId,
        status: 'completed',
        syncStatus: 'synced',
        clearLastSyncError: true,
        updatedAt: now,
      );
      await _db.patrolReportDao.markSynced(
        id: localReport.id,
        serverReportCode: remote.serverReportCode,
        syncedAt: now,
      );
      await _db.syncOutboxDao.markDoneForPatrolAndType(
        patrolId: patrolId,
        entityType: 'patrol_start',
        updatedAt: now,
      );
      await _db.syncOutboxDao.markDoneForPatrolAndType(
        patrolId: patrolId,
        entityType: 'patrol_complete',
        updatedAt: now,
      );
      acc.syncedSessions++;
      acc.syncedReports++;
      return true;
    } on SyncException {
      return false;
    }
  }

  Future<bool> _tryReconcile409ReportConflict({
    required ISyncRemoteStatusProbe probe,
    required String patrolId,
    required PatrolReportRow reportRow,
    required _SyncRunAccumulator acc,
  }) async {
    try {
      final RemotePatrolState? remote = await _executeWithAuthRetry<RemotePatrolState?>(
        () => probe.fetchRemotePatrolState(patrolId),
        acc: acc,
      );
      if (remote == null || remote.status != 'completed') {
        return false;
      }
      if (remote.reportId != null && remote.reportId != reportRow.id) {
        return false;
      }
      final String now = _nowIso();
      await _db.patrolReportDao.markSynced(
        id: reportRow.id,
        serverReportCode: remote.serverReportCode,
        syncedAt: now,
      );
      await _db.patrolSessionDao.updateSyncStatus(
        id: patrolId,
        status: 'completed',
        syncStatus: 'synced',
        clearLastSyncError: true,
        updatedAt: now,
      );
      await _db.syncOutboxDao.markDoneForPatrolAndType(
        patrolId: patrolId,
        entityType: 'patrol_complete',
        updatedAt: now,
      );
      acc.syncedReports++;
      return true;
    } on SyncException {
      return false;
    }
  }

  Future<T> _executeWithAuthRetry<T>(
    Future<T> Function() action, {
    required _SyncRunAccumulator acc,
  }) async {
    try {
      return await action();
    } on SyncException catch (e) {
      if (!e.isUnauthorized) rethrow;

      if (!acc.hasRefreshedTokenThisRun) {
        acc.hasRefreshedTokenThisRun = true;
        final bool refreshed = await _onRefreshSession();
        if (refreshed) {
          return await action();
        }
      }

      acc.pausedDueToAuth = true;
      _onAuthExpired?.call();
      rethrow;
    }
  }

  Future<void> _handleStepFailure({
    required String patrolId,
    required String entityType,
    String? entityId,
    required SyncException error,
    required _SyncRunAccumulator acc,
    required Future<void> Function() onMarkFailed,
    required Future<void> Function() onRevertPending,
  }) async {
    if (error.isUnauthorized) {
      await onRevertPending();
      acc.pausedDueToAuth = true;
      acc.errorsVi.add(error.messageVi);
      return;
    }

    if (error.isServerTransient) {
      await onRevertPending();
      await _recordOutboxFailure(
        patrolId: patrolId,
        entityType: entityType,
        entityId: entityId,
        error: error,
        acc: acc,
        permanent: false,
      );
      return;
    }

    // 400 / 409 / 413 / 422
    await onMarkFailed();
    await _recordOutboxFailure(
      patrolId: patrolId,
      entityType: entityType,
      entityId: entityId,
      error: error,
      acc: acc,
      permanent: true,
    );
  }

  Future<void> _recordOutboxFailure({
    required String patrolId,
    required String entityType,
    String? entityId,
    required SyncException error,
    required _SyncRunAccumulator acc,
    required bool permanent,
  }) async {
    acc.errorsVi.add(error.messageVi);
    final List<SyncOutboxRow> tasks =
        await _db.syncOutboxDao.getTasksForPatrol(patrolId);
    final String now = _nowIso();

    final List<SyncOutboxRow> exactTasks = entityId != null
        ? tasks
            .where(
              (SyncOutboxRow t) =>
                  t.entityType == entityType &&
                  t.entityId == entityId &&
                  t.status != 'done',
            )
            .toList(growable: false)
        : const <SyncOutboxRow>[];

    final List<SyncOutboxRow> targetTasks = exactTasks.isNotEmpty
        ? exactTasks
        : tasks
            .where(
              (SyncOutboxRow t) =>
                  t.entityType == entityType && t.status != 'done',
            )
            .toList(growable: false);

    for (final SyncOutboxRow t in targetTasks) {
      final int nextRetry = t.retryCount + 1;
      if (permanent || nextRetry > TrackingDefaults.retryBackoffSeconds.length) {
        await _db.syncOutboxDao.markFailed(
          id: t.id,
          retryCount: nextRetry,
          nextRetryAt: null,
          lastError: error.messageVi,
          updatedAt: now,
        );
      } else {
        final int delaySec = TrackingDefaults.retryBackoffSeconds[nextRetry - 1];
        final String nextRetryAt = DateTime.now()
            .toUtc()
            .add(Duration(seconds: delaySec))
            .toIso8601String();
        await _db.syncOutboxDao.markPendingRetry(
          id: t.id,
          retryCount: nextRetry,
          nextRetryAt: nextRetryAt,
          lastError: error.messageVi,
          updatedAt: now,
        );
      }
    }
  }

  String _nowIso() => DateTime.now().toUtc().toIso8601String();
}

class _SyncRunAccumulator {
  int syncedSessions = 0;
  int syncedGpsPoints = 0;
  int syncedPhotos = 0;
  int syncedReports = 0;
  bool pausedDueToAuth = false;
  bool hasRefreshedTokenThisRun = false;
  final List<String> errorsVi = <String>[];
}
