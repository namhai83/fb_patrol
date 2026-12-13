import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/sync_config_provider.dart';
import '../../../../core/sync/presentation/providers/sync_providers.dart';
import '../../../settings/data/repositories/settings_repository_impl.dart';
import '../../domain/constants/camera_strings_vi.dart';
import '../../domain/entities/patrol_photo_entity.dart';
import '../../domain/entities/photo_capture_models.dart';
import '../../domain/services/i_camera_capture_service.dart';
import 'photo_dependencies_provider.dart';

/// Danh sách ảnh hiện trường của một phiên tuần tra (phản ứng trực tiếp từ SQLite).
final patrolPhotosStreamProvider =
    StreamProvider.autoDispose.family<List<PatrolPhotoEntity>, String>(
  (Ref ref, String patrolId) {
    return ref.watch(cameraRepositoryProvider).watchPhotosForPatrol(patrolId);
  },
);

/// Số lượng ảnh đang chờ/lỗi đồng bộ của phiên tuần tra (chưa bị xóa trên máy).
final pendingPhotoCountProvider =
    StreamProvider.autoDispose.family<int, String>(
  (Ref ref, String patrolId) {
    return ref
        .watch(cameraRepositoryProvider)
        .watchPendingPhotoCount(patrolId);
  },
);

/// Chế độ đồng bộ ảnh hiện hành (`auto` hoặc `manual`).
final Provider<PhotoSyncMode> photoSyncModeProvider =
    Provider.autoDispose<PhotoSyncMode>(
  (Ref ref) => ref.watch(syncConfigProvider).photoSyncMode,
);

/// Trạng thái điều khiển chụp ảnh, kiểm tra tọa độ GPS và xóa ảnh thủ công.
class PhotoCaptureState {
  const PhotoCaptureState({
    this.lastCapturedPhoto,
    this.currentGpsFix,
    this.isResolvingGps = false,
    this.isCameraInitialized = false,
    this.isCameraUnavailable = false,
    this.isCapturing = false,
    this.isDeleting = false,
    this.flashOption = CameraFlashOption.auto,
    this.gpsStatusMessageVi,
    this.errorMessageVi,
    this.infoMessageVi,
    this.lastDeleteResult,
  });

  final PatrolPhotoEntity? lastCapturedPhoto;
  final PhotoGpsFix? currentGpsFix;
  final bool isResolvingGps;
  final bool isCameraInitialized;
  final bool isCameraUnavailable;
  final bool isCapturing;
  final bool isDeleting;
  final CameraFlashOption flashOption;
  final String? gpsStatusMessageVi;
  final String? errorMessageVi;
  final String? infoMessageVi;
  final ManualPhotoDeleteResult? lastDeleteResult;

  bool get canCapture =>
      currentGpsFix != null && currentGpsFix!.isValid && !isCapturing;

  PhotoCaptureState copyWith({
    PatrolPhotoEntity? lastCapturedPhoto,
    bool clearLastCapturedPhoto = false,
    PhotoGpsFix? currentGpsFix,
    bool clearCurrentGpsFix = false,
    bool? isResolvingGps,
    bool? isCameraInitialized,
    bool? isCameraUnavailable,
    bool? isCapturing,
    bool? isDeleting,
    CameraFlashOption? flashOption,
    String? gpsStatusMessageVi,
    bool clearGpsStatusMessageVi = false,
    String? errorMessageVi,
    bool clearErrorMessageVi = false,
    String? infoMessageVi,
    bool clearInfoMessageVi = false,
    ManualPhotoDeleteResult? lastDeleteResult,
    bool clearLastDeleteResult = false,
  }) {
    return PhotoCaptureState(
      lastCapturedPhoto: clearLastCapturedPhoto
          ? null
          : (lastCapturedPhoto ?? this.lastCapturedPhoto),
      currentGpsFix: clearCurrentGpsFix
          ? null
          : (currentGpsFix ?? this.currentGpsFix),
      isResolvingGps: isResolvingGps ?? this.isResolvingGps,
      isCameraInitialized: isCameraInitialized ?? this.isCameraInitialized,
      isCameraUnavailable: isCameraUnavailable ?? this.isCameraUnavailable,
      isCapturing: isCapturing ?? this.isCapturing,
      isDeleting: isDeleting ?? this.isDeleting,
      flashOption: flashOption ?? this.flashOption,
      gpsStatusMessageVi: clearGpsStatusMessageVi
          ? null
          : (gpsStatusMessageVi ?? this.gpsStatusMessageVi),
      errorMessageVi: clearErrorMessageVi
          ? null
          : (errorMessageVi ?? this.errorMessageVi),
      infoMessageVi:
          clearInfoMessageVi ? null : (infoMessageVi ?? this.infoMessageVi),
      lastDeleteResult: clearLastDeleteResult
          ? null
          : (lastDeleteResult ?? this.lastDeleteResult),
    );
  }
}

final NotifierProvider<PhotoCaptureController, PhotoCaptureState>
    photoCaptureControllerProvider =
    NotifierProvider.autoDispose<PhotoCaptureController, PhotoCaptureState>(
  PhotoCaptureController.new,
);

/// Controller điều phối sẵn sàng GPS (chống Null Island), camera, lưu ảnh, chuyển chế độ và xóa ảnh thủ công.
class PhotoCaptureController extends Notifier<PhotoCaptureState> {
  @override
  PhotoCaptureState build() => const PhotoCaptureState();

  Future<PhotoGpsFix?> refreshGpsFix({
    required String patrolId,
    PhotoGpsFix? liveFix,
  }) async {
    state = state.copyWith(
      isResolvingGps: true,
      clearErrorMessageVi: true,
    );
    try {
      final PhotoGpsFix? resolved = await ref
          .read(resolvePhotoGpsFixUseCaseProvider)
          .call(patrolId: patrolId, liveFix: liveFix);
      if (!ref.mounted) return resolved;

      if (resolved == null || !resolved.isValid) {
        state = state.copyWith(
          isResolvingGps: false,
          clearCurrentGpsFix: true,
          gpsStatusMessageVi: CameraStringsVi.zeroGpsFixWarning,
        );
        return null;
      }

      state = state.copyWith(
        isResolvingGps: false,
        currentGpsFix: resolved,
        gpsStatusMessageVi: resolved.statusMessageVi,
      );
      return resolved;
    } finally {
      if (ref.mounted && state.isResolvingGps) {
        state = state.copyWith(isResolvingGps: false);
      }
    }
  }

  Future<void> initializeCamera() async {
    try {
      await ref.read(cameraCaptureServiceProvider).initialize();
      if (!ref.mounted) return;
      state = state.copyWith(
        isCameraInitialized: true,
        isCameraUnavailable: false,
        clearErrorMessageVi: true,
      );
    } on CameraDomainException catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isCameraInitialized: false,
        isCameraUnavailable: true,
        errorMessageVi: e.messageVi,
      );
    }
  }

  Future<void> setFlashOption(CameraFlashOption option) async {
    try {
      await ref.read(cameraCaptureServiceProvider).setFlashMode(option);
      if (!ref.mounted) return;
      state = state.copyWith(
        flashOption: option,
        clearErrorMessageVi: true,
      );
    } on CameraDomainException catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(errorMessageVi: e.messageVi);
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(errorMessageVi: CameraStringsVi.cameraFlashError);
    }
  }

  Future<PatrolPhotoEntity?> captureFromCamera({
    required String patrolId,
    PhotoGpsFix? liveFix,
    String? note,
  }) async {
    if (state.isCapturing) return null;
    state = state.copyWith(
      isCapturing: true,
      clearErrorMessageVi: true,
      clearInfoMessageVi: true,
    );
    try {
      final PhotoGpsFix? fix = await refreshGpsFix(
        patrolId: patrolId,
        liveFix: liveFix,
      );
      if (!ref.mounted) return null;
      if (fix == null || !fix.isValid) {
        state = state.copyWith(
          isCapturing: false,
          errorMessageVi: CameraStringsVi.zeroGpsFixWarning,
        );
        return null;
      }

      final Uint8List rawBytes =
          await ref.read(cameraCaptureServiceProvider).takePictureBytes();
      if (!ref.mounted) return null;

      return await _saveBytesInternal(
        patrolId: patrolId,
        sourceJpegBytes: rawBytes,
        liveFix: fix,
        note: note,
      );
    } on CameraDomainException catch (e) {
      if (!ref.mounted) return null;
      state = state.copyWith(
        isCapturing: false,
        errorMessageVi: e.messageVi,
      );
      return null;
    } catch (_) {
      if (!ref.mounted) return null;
      state = state.copyWith(
        isCapturing: false,
        errorMessageVi: CameraStringsVi.cameraCaptureError,
      );
      return null;
    } finally {
      if (ref.mounted && state.isCapturing) {
        state = state.copyWith(isCapturing: false);
      }
    }
  }

  Future<PatrolPhotoEntity?> saveCapturedBytes({
    required String patrolId,
    required Uint8List sourceJpegBytes,
    PhotoGpsFix? liveFix,
    String? note,
  }) async {
    if (state.isCapturing) return null;
    state = state.copyWith(
      isCapturing: true,
      clearErrorMessageVi: true,
      clearInfoMessageVi: true,
    );
    try {
      return await _saveBytesInternal(
        patrolId: patrolId,
        sourceJpegBytes: sourceJpegBytes,
        liveFix: liveFix,
        note: note,
      );
    } finally {
      if (ref.mounted && state.isCapturing) {
        state = state.copyWith(isCapturing: false);
      }
    }
  }

  Future<PatrolPhotoEntity?> _saveBytesInternal({
    required String patrolId,
    required Uint8List sourceJpegBytes,
    PhotoGpsFix? liveFix,
    String? note,
  }) async {
    try {
      final PatrolPhotoEntity saved = await ref
          .read(capturePatrolPhotoUseCaseProvider)
          .call(
            patrolId: patrolId,
            sourceJpegBytes: sourceJpegBytes,
            liveFix: liveFix,
            note: note,
          );
      if (!ref.mounted) return saved;
      state = state.copyWith(
        isCapturing: false,
        lastCapturedPhoto: saved,
        clearErrorMessageVi: true,
      );
      return saved;
    } on CameraDomainException catch (e) {
      if (!ref.mounted) return null;
      state = state.copyWith(
        isCapturing: false,
        errorMessageVi: e.messageVi,
      );
      return null;
    } catch (_) {
      if (!ref.mounted) return null;
      state = state.copyWith(
        isCapturing: false,
        errorMessageVi: CameraStringsVi.watermarkProcessError,
      );
      return null;
    } finally {
      if (ref.mounted && state.isCapturing) {
        state = state.copyWith(isCapturing: false);
      }
    }
  }

  Future<void> setPhotoSyncMode(
    PhotoSyncMode mode, {
    String? activePatrolId,
  }) async {
    await ref.read(settingsRepositoryProvider).updatePhotoSyncMode(mode);
    if (!ref.mounted) return;
    if (mode == PhotoSyncMode.auto) {
      if (activePatrolId != null) {
        unawaited(
          ref
              .read(photoSyncTriggerProvider)
              .triggerAutoSyncIfEnabled(patrolId: activePatrolId),
        );
      } else {
        unawaited(_triggerSyncSafely());
      }
    }
  }

  Future<void> _triggerSyncSafely() async {
    try {
      await ref.read(syncCoordinatorProvider).syncPending();
    } catch (_) {
      // Mất mạng hoặc lỗi đồng bộ không làm gián đoạn việc chuyển chế độ.
    }
  }

  Future<ManualPhotoDeleteResult> deleteLocalSyncedPhotos(
    List<String> photoIds, {
    required bool userConfirmed,
  }) async {
    if (state.isDeleting) {
      return const ManualPhotoDeleteResult(
        deletedIds: <String>[],
        skippedUnsyncedIds: <String>[],
        missingFileIds: <String>[],
      );
    }
    state = state.copyWith(
      isDeleting: true,
      clearErrorMessageVi: true,
      clearInfoMessageVi: true,
    );
    try {
      final ManualPhotoDeleteResult result = await ref
          .read(deleteLocalSyncedPhotosUseCaseProvider)
          .call(photoIds, userConfirmed: userConfirmed);
      if (!ref.mounted) return result;

      final String? infoMsg = result.deletedIds.isNotEmpty
          ? CameraStringsVi.syncedPhotosDeletedNotice(result.deletedIds.length)
          : null;
      state = state.copyWith(
        isDeleting: false,
        lastDeleteResult: result,
        infoMessageVi: infoMsg,
        errorMessageVi: result.warningMessageVi,
      );
      return result;
    } on CameraDomainException catch (e) {
      if (ref.mounted) {
        state = state.copyWith(
          isDeleting: false,
          errorMessageVi: e.messageVi,
        );
      }
      rethrow;
    } catch (_) {
      if (ref.mounted) {
        state = state.copyWith(
          isDeleting: false,
          errorMessageVi: CameraStringsVi.photoDeleteError,
        );
      }
      rethrow;
    } finally {
      if (ref.mounted && state.isDeleting) {
        state = state.copyWith(isDeleting: false);
      }
    }
  }

  void clearMessages() {
    state = state.copyWith(
      clearErrorMessageVi: true,
      clearInfoMessageVi: true,
    );
  }
}
