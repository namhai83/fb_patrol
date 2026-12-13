import 'dart:math' as math;

/// Các hàm tính toán hình học trắc địa WGS84 thuần Dart (không phụ thuộc Flutter/plugin).
abstract final class GeoMath {
  static const double earthRadiusMeters = 6371000.0;

  /// Khoảng cách Haversine (mét) giữa 2 tọa độ WGS84.
  static double haversineMeters(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    if (!isValidWgs84(lat1, lng1) || !isValidWgs84(lat2, lng2)) {
      return 0.0;
    }
    if (lat1 == lat2 && lng1 == lng2) {
      return 0.0;
    }

    final double dLat = _degToRad(lat2 - lat1);
    final double dLng = _degToRad(lng2 - lng1);
    final double rLat1 = _degToRad(lat1);
    final double rLat2 = _degToRad(lat2);

    final double sinHalfLat = math.sin(dLat / 2.0);
    final double sinHalfLng = math.sin(dLng / 2.0);

    final double a = (sinHalfLat * sinHalfLat) +
        math.cos(rLat1) * math.cos(rLat2) * (sinHalfLng * sinHalfLng);
    final double clampedA = a.clamp(0.0, 1.0);
    final double c = 2.0 * math.atan2(math.sqrt(clampedA), math.sqrt(1.0 - clampedA));
    return earthRadiusMeters * c;
  }

  /// Tổng độ dài (mét) của một chuỗi tọa độ liên tục.
  static double polylineLengthMeters(
    List<({double latitude, double longitude})> points,
  ) {
    if (points.length < 2) return 0.0;
    double total = 0.0;
    for (int i = 1; i < points.length; i++) {
      total += haversineMeters(
        points[i - 1].latitude,
        points[i - 1].longitude,
        points[i].latitude,
        points[i].longitude,
      );
    }
    return total;
  }

  /// Tổng độ dài (mét) của lộ trình phân đoạn theo `segmentIndex`
  /// (không nối thẳng qua khoảng tạm dừng giữa các đoạn khác nhau).
  static double segmentedTrackLengthMeters(
    List<({int segmentIndex, double latitude, double longitude})> points,
  ) {
    if (points.length < 2) return 0.0;
    double total = 0.0;
    for (int i = 1; i < points.length; i++) {
      if (points[i].segmentIndex != points[i - 1].segmentIndex) {
        continue;
      }
      total += haversineMeters(
        points[i - 1].latitude,
        points[i - 1].longitude,
        points[i].latitude,
        points[i].longitude,
      );
    }
    return total;
  }

  /// Kiểm tra tọa độ nằm trong miền WGS84 hợp lệ (`[-90, 90]` và `[-180, 180]`).
  static bool isValidWgs84(double latitude, double longitude) {
    return latitude.isFinite &&
        longitude.isFinite &&
        latitude >= -90.0 &&
        latitude <= 90.0 &&
        longitude >= -180.0 &&
        longitude <= 180.0;
  }

  /// Kiểm tra tọa độ Null Island `(0.0, 0.0)` không hợp lệ khi chụp ảnh GPS.
  static bool isNullIsland(double latitude, double longitude) {
    return latitude == 0.0 && longitude == 0.0;
  }

  static double _degToRad(double degrees) => degrees * (math.pi / 180.0);
}
