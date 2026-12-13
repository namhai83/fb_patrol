import '../entities/photo_capture_models.dart';
import '../services/i_photo_gps_fix_resolver.dart';

/// Use case phân giải tọa độ GPS hợp lệ theo thứ tự ưu tiên:
/// Live Fix -> Điểm GPS gần nhất của phiên -> Vị trí cuối của thiết bị.
class ResolvePhotoGpsFixUseCase {
  const ResolvePhotoGpsFixUseCase(this._resolver);

  final IPhotoGpsFixResolver _resolver;

  Future<PhotoGpsFix?> call({
    required String patrolId,
    PhotoGpsFix? liveFix,
  }) {
    return _resolver.resolveFix(patrolId: patrolId, liveFix: liveFix);
  }
}
