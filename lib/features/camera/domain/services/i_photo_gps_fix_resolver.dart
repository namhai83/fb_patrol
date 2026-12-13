import '../entities/photo_capture_models.dart';

/// Giao diện phân giải tọa độ GPS hợp lệ (chống Null Island) khi chụp ảnh (Pure Dart).
abstract interface class IPhotoGpsFixResolver {
  Future<PhotoGpsFix?> resolveFix({
    required String patrolId,
    PhotoGpsFix? liveFix,
  });
}
