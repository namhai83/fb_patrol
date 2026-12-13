import '../entities/photo_capture_models.dart';
import '../repositories/i_camera_repository.dart';

/// Use case xóa thủ công tệp ảnh gốc khỏi bộ nhớ máy (chỉ cho phép với ảnh `synced` và đã xác nhận).
class DeleteLocalSyncedPhotosUseCase {
  const DeleteLocalSyncedPhotosUseCase(this._repository);

  final ICameraRepository _repository;

  Future<ManualPhotoDeleteResult> call(
    List<String> photoIds, {
    required bool userConfirmed,
  }) {
    return _repository.deleteLocalSyncedPhotos(
      photoIds,
      userConfirmed: userConfirmed,
    );
  }
}
