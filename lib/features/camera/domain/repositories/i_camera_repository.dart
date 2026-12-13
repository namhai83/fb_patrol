import 'dart:typed_data';

import '../entities/patrol_photo_entity.dart';
import '../entities/photo_capture_models.dart';

/// Kho lưu trữ nghiệp vụ ảnh hiện trường (Pure Dart).
abstract interface class ICameraRepository {
  Stream<List<PatrolPhotoEntity>> watchPhotosForPatrol(String patrolId);

  Future<List<PatrolPhotoEntity>> getPhotosForPatrol(String patrolId);

  Stream<int> watchPendingPhotoCount(String patrolId);

  Future<int> countPendingPhotosForPatrol(
    String patrolId, {
    bool includeFailed = true,
  });

  Future<PatrolPhotoEntity> captureAndSavePhoto({
    required String patrolId,
    required Uint8List sourceJpegBytes,
    PhotoGpsFix? liveFix,
    String? note,
  });

  Future<ManualPhotoDeleteResult> deleteLocalSyncedPhotos(
    List<String> photoIds, {
    required bool userConfirmed,
  });
}
