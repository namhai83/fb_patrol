import '../../../../core/utils/geo_math.dart';
import '../constants/camera_strings_vi.dart';
import '../entities/photo_capture_models.dart';

/// Định dạng chuỗi Watermark chuẩn cho ảnh hiện trường (Pure Dart).
///
/// Quy tắc bất biến:
/// - Kiểm tra tọa độ WGS84 hợp lệ và khác Null Island `(0.0, 0.0)`.
/// - Định dạng nghiêm ngặt: `"Vĩ độ: <lat6> | Kinh độ: <lng6>\n<dd/MM/yyyy HH:mm:ss>"` theo giờ địa phương.
/// - Tuyệt đối không chứa mã tuyến, tên tuyến, tên kỹ thuật viên hay ghi chú ảnh.
abstract final class WatermarkTextFormatter {
  static void assertValidPhotoCoordinates(double latitude, double longitude) {
    if (!GeoMath.isValidWgs84(latitude, longitude) ||
        GeoMath.isNullIsland(latitude, longitude)) {
      throw const MissingValidGpsFixException(
        CameraStringsVi.zeroGpsFixWarning,
      );
    }
  }

  static String format(WatermarkPayload payload) {
    assertValidPhotoCoordinates(payload.latitude, payload.longitude);

    final DateTime localTime = payload.capturedAt.toLocal();
    final String lat = payload.latitude.toStringAsFixed(6);
    final String lng = payload.longitude.toStringAsFixed(6);
    final String dd = localTime.day.toString().padLeft(2, '0');
    final String mm = localTime.month.toString().padLeft(2, '0');
    final String yyyy = localTime.year.toString().padLeft(4, '0');
    final String hh = localTime.hour.toString().padLeft(2, '0');
    final String min = localTime.minute.toString().padLeft(2, '0');
    final String ss = localTime.second.toString().padLeft(2, '0');

    return '${CameraStringsVi.watermarkLatPrefix}: $lat | '
        '${CameraStringsVi.watermarkLngPrefix}: $lng\n'
        '$dd/$mm/$yyyy $hh:$min:$ss';
  }
}
