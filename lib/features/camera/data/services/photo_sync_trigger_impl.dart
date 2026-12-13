import 'dart:async';
import 'dart:math' as math;

import '../../../../core/config/sync_modes.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/sync/application/sync_coordinator.dart';
import '../../../../core/sync/domain/entities/sync_models.dart';
import '../../domain/entities/photo_capture_models.dart';
import '../../domain/services/i_photo_sync_trigger.dart';

/// Kết nối hàng đợi ảnh với [SyncCoordinator], theo dõi stream `PatrolPhotoDao.watchPhotosForPatrol`
/// để phát tiến trình `X/Y` thời gian thực khi bấm `"Đồng bộ ảnh ngay"`.
class PhotoSyncTriggerImpl implements IPhotoSyncTrigger {
  PhotoSyncTriggerImpl({
    required AppDatabase database,
    required this._syncCoordinator,
    required this._readPhotoSyncMode,
  }) : _db = database;

  final AppDatabase _db;
  final SyncCoordinator _syncCoordinator;
  final PhotoSyncMode Function() _readPhotoSyncMode;
  final Map<String, Future<PhotoSyncProgress>> _inFlightManualSyncs =
      <String, Future<PhotoSyncProgress>>{};

  @override
  Future<PhotoSyncProgress> syncPhotosNow({
    required String patrolId,
    void Function(PhotoSyncProgress progress)? onProgress,
  }) {
    final Future<PhotoSyncProgress>? existing = _inFlightManualSyncs[patrolId];
    if (existing != null) {
      if (onProgress == null) {
        return existing;
      }
      return existing.then((PhotoSyncProgress result) {
        onProgress(result);
        return result;
      });
    }

    late final Future<PhotoSyncProgress> trackedRun;
    trackedRun = _executeSyncPhotosNow(
      patrolId: patrolId,
      onProgress: onProgress,
    ).whenComplete(() {
      if (identical(_inFlightManualSyncs[patrolId], trackedRun)) {
        _inFlightManualSyncs.remove(patrolId);
      }
    });
    _inFlightManualSyncs[patrolId] = trackedRun;
    return trackedRun;
  }

  Future<PhotoSyncProgress> _executeSyncPhotosNow({
    required String patrolId,
    void Function(PhotoSyncProgress progress)? onProgress,
  }) async {
    final List<PatrolPhotoRow> initialRows =
        await _db.patrolPhotoDao.getPhotosForPatrol(patrolId);
    final List<PatrolPhotoRow> targetRows = initialRows
        .where(
          (PatrolPhotoRow r) =>
              r.localFileDeleted == 0 &&
              (r.syncStatus == 'pending' || r.syncStatus == 'failed'),
        )
        .toList(growable: false);

    final Set<String> targetIds =
        targetRows.map((PatrolPhotoRow r) => r.id).toSet();
    final int total = targetIds.length;

    if (total == 0) {
      const PhotoSyncProgress doneEmpty = PhotoSyncProgress.idle();
      onProgress?.call(doneEmpty);
      return doneEmpty;
    }

    onProgress?.call(
      PhotoSyncProgress(
        isSyncing: true,
        totalPhotos: total,
        syncedPhotos: 0,
        failedPhotos: 0,
        pendingPhotos: total,
        currentIndex: 0,
        currentFileName: targetRows.first.fileName,
        pausedDueToAuth: false,
        errorsVi: const <String>[],
      ),
    );

    final StreamSubscription<List<PatrolPhotoRow>> subscription =
        _db.patrolPhotoDao.watchPhotosForPatrol(patrolId).listen(
      (List<PatrolPhotoRow> rows) {
        final PhotoSyncProgress progress = _computeProgress(
          rows: rows,
          targetIds: targetIds,
          total: total,
          isSyncing: true,
          pausedDueToAuth: false,
          errorsVi: const <String>[],
        );
        onProgress?.call(progress);
      },
      onError: (Object _, StackTrace _) {},
    );

    late final SyncRunSummary summary;
    try {
      summary = await _syncCoordinator.syncPending(
        patrolId: patrolId,
        forceManualPhotos: true,
        ignoreBackoff: true,
      );
    } finally {
      await subscription.cancel();
    }

    final List<PatrolPhotoRow> finalRows =
        await _db.patrolPhotoDao.getPhotosForPatrol(patrolId);
    final PhotoSyncProgress finalProgress = _computeProgress(
      rows: finalRows,
      targetIds: targetIds,
      total: total,
      isSyncing: false,
      pausedDueToAuth: summary.pausedDueToAuth,
      errorsVi: summary.errorsVi,
    );
    onProgress?.call(finalProgress);
    return finalProgress;
  }

  @override
  Future<void> triggerAutoSyncIfEnabled({required String patrolId}) async {
    if (_readPhotoSyncMode() != PhotoSyncMode.auto) {
      return;
    }
    try {
      await _syncCoordinator.syncPending(patrolId: patrolId);
    } catch (_) {
      // Mất mạng hoặc lỗi đồng bộ không bao giờ làm hỏng thao tác lưu ảnh cục bộ.
    }
  }

  PhotoSyncProgress _computeProgress({
    required List<PatrolPhotoRow> rows,
    required Set<String> targetIds,
    required int total,
    required bool isSyncing,
    required bool pausedDueToAuth,
    required List<String> errorsVi,
  }) {
    int syncedCount = 0;
    int failedCount = 0;
    int pendingCount = 0;
    String? syncingFileName;
    final List<String> rowErrors = <String>[...errorsVi];

    for (final PatrolPhotoRow row in rows) {
      if (!targetIds.contains(row.id)) continue;
      switch (row.syncStatus) {
        case 'synced':
          syncedCount++;
          break;
        case 'failed':
          failedCount++;
          if (row.lastSyncError != null &&
              row.lastSyncError!.isNotEmpty &&
              !rowErrors.contains(row.lastSyncError!)) {
            rowErrors.add(row.lastSyncError!);
          }
          break;
        case 'syncing':
          pendingCount++;
          syncingFileName ??= row.fileName;
          break;
        default:
          pendingCount++;
          break;
      }
    }

    final int processed = syncedCount + failedCount;
    final int currentIndex = isSyncing
        ? (syncingFileName != null
            ? math.min(total, processed + 1)
            : processed)
        : processed;

    return PhotoSyncProgress(
      isSyncing: isSyncing,
      totalPhotos: total,
      syncedPhotos: syncedCount,
      failedPhotos: failedCount,
      pendingPhotos: pendingCount,
      currentIndex: currentIndex,
      currentFileName: isSyncing ? syncingFileName : null,
      pausedDueToAuth: pausedDueToAuth,
      errorsVi: List<String>.unmodifiable(rowErrors),
    );
  }
}
