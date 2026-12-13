import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/constants/camera_strings_vi.dart';
import '../../domain/entities/photo_capture_models.dart';
import 'photo_dependencies_provider.dart';

final NotifierProvider<PhotoSyncProgressNotifier, PhotoSyncProgress>
    photoSyncProgressProvider =
    NotifierProvider.autoDispose<PhotoSyncProgressNotifier, PhotoSyncProgress>(
  PhotoSyncProgressNotifier.new,
);

/// Notifier quản lý tiến trình đồng bộ ảnh `X/Y` cho nút `"Đồng bộ ảnh ngay"`.
class PhotoSyncProgressNotifier extends Notifier<PhotoSyncProgress> {
  final Map<String, Future<PhotoSyncProgress>> _inFlightByPatrol =
      <String, Future<PhotoSyncProgress>>{};

  @override
  PhotoSyncProgress build() {
    ref.onDispose(_inFlightByPatrol.clear);
    return const PhotoSyncProgress.idle();
  }

  Future<PhotoSyncProgress> syncPhotosNow(String patrolId) {
    final Future<PhotoSyncProgress>? existing = _inFlightByPatrol[patrolId];
    if (existing != null) {
      return existing;
    }

    late final Future<PhotoSyncProgress> trackedRun;
    trackedRun = _executeSync(patrolId).whenComplete(() {
      if (identical(_inFlightByPatrol[patrolId], trackedRun)) {
        _inFlightByPatrol.remove(patrolId);
      }
    });
    _inFlightByPatrol[patrolId] = trackedRun;
    return trackedRun;
  }

  Future<PhotoSyncProgress> _executeSync(String patrolId) async {
    try {
      final PhotoSyncProgress finalProgress = await ref
          .read(syncPhotosNowUseCaseProvider)
          .call(
            patrolId: patrolId,
            onProgress: (PhotoSyncProgress progress) {
              if (!ref.mounted) return;
              state = progress;
            },
          );
      if (ref.mounted) {
        state = finalProgress;
      }
      return finalProgress;
    } catch (_) {
      final PhotoSyncProgress snapshot =
          ref.mounted ? state : const PhotoSyncProgress.idle();
      final List<String> errors = <String>[
        ...snapshot.errorsVi,
        if (!snapshot.errorsVi
            .contains(CameraStringsVi.photoSyncUnexpectedError))
          CameraStringsVi.photoSyncUnexpectedError,
      ];
      final PhotoSyncProgress failedProgress = PhotoSyncProgress(
        isSyncing: false,
        totalPhotos: snapshot.totalPhotos,
        syncedPhotos: snapshot.syncedPhotos,
        failedPhotos: snapshot.failedPhotos,
        pendingPhotos: snapshot.pendingPhotos,
        currentIndex: snapshot.currentIndex,
        currentFileName: null,
        pausedDueToAuth: snapshot.pausedDueToAuth,
        errorsVi: List<String>.unmodifiable(errors),
      );
      if (ref.mounted) {
        state = failedProgress;
      }
      return failedProgress;
    } finally {
      if (ref.mounted && state.isSyncing) {
        state = PhotoSyncProgress(
          isSyncing: false,
          totalPhotos: state.totalPhotos,
          syncedPhotos: state.syncedPhotos,
          failedPhotos: state.failedPhotos,
          pendingPhotos: state.pendingPhotos,
          currentIndex: state.currentIndex,
          currentFileName: null,
          pausedDueToAuth: state.pausedDueToAuth,
          errorsVi: state.errorsVi,
        );
      }
    }
  }

  void reset() {
    state = const PhotoSyncProgress.idle();
  }
}
