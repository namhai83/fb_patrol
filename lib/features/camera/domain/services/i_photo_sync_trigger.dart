import '../entities/photo_capture_models.dart';

/// Giao diện kích hoạt đồng bộ hàng đợi ảnh và theo dõi tiến trình `X/Y` (Pure Dart).
abstract interface class IPhotoSyncTrigger {
  Future<PhotoSyncProgress> syncPhotosNow({
    required String patrolId,
    void Function(PhotoSyncProgress progress)? onProgress,
  });

  Future<void> triggerAutoSyncIfEnabled({required String patrolId});
}
