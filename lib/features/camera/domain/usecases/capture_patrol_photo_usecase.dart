import 'dart:typed_data';

import '../entities/patrol_photo_entity.dart';
import '../entities/photo_capture_models.dart';
import '../repositories/i_camera_repository.dart';

/// Use case thực thi pipeline chụp, đóng dấu Watermark, ghi EXIF, tính SHA-256 và lưu ảnh bền vững.
class CapturePatrolPhotoUseCase {
  const CapturePatrolPhotoUseCase(this._repository);

  final ICameraRepository _repository;

  Future<PatrolPhotoEntity> call({
    required String patrolId,
    required Uint8List sourceJpegBytes,
    PhotoGpsFix? liveFix,
    String? note,
  }) {
    return _repository.captureAndSavePhoto(
      patrolId: patrolId,
      sourceJpegBytes: sourceJpegBytes,
      liveFix: liveFix,
      note: note,
    );
  }
}
