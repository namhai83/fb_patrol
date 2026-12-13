import '../entities/photo_capture_models.dart';
import '../services/i_photo_sync_trigger.dart';

/// Use case kích hoạt `"Đồng bộ ảnh ngay"` (bỏ qua chế độ manual & backoff) kèm tiến trình `X/Y`.
class SyncPhotosNowUseCase {
  const SyncPhotosNowUseCase(this._syncTrigger);

  final IPhotoSyncTrigger _syncTrigger;

  Future<PhotoSyncProgress> call({
    required String patrolId,
    void Function(PhotoSyncProgress progress)? onProgress,
  }) {
    return _syncTrigger.syncPhotosNow(
      patrolId: patrolId,
      onProgress: onProgress,
    );
  }
}
