import 'dart:convert';
import 'dart:math' as math;

import 'package:path/path.dart' as p;

import '../../../../core/utils/geo_math.dart';
import '../../domain/entities/lat_lng_point.dart';
import '../../domain/entities/reference_waypoint_entity.dart';
import '../../domain/entities/route_parse_exception.dart';

/// Các hàm trợ giúp dùng chung cho bộ đọc tuyến cáp KML/GeoJSON/CSV (chạy an toàn trong Isolate).
abstract final class RouteParseHelpers {
  static String decodeUtf8Strict(List<int> bytes) {
    if (bytes.isEmpty) {
      throw RouteParseException(
        messageVi: 'Không thể đọc file tuyến cáp: tệp rỗng hoặc không có dữ liệu.',
      );
    }
    try {
      return utf8.decode(bytes);
    } on FormatException catch (e) {
      throw RouteParseException(
        messageVi:
            'Không thể đọc file tuyến cáp: mã hóa ký tự không phải UTF-8 hợp lệ.',
        technicalDetail: e.message,
      );
    }
  }

  static String stripBomAndValidateNonEmpty(String content) {
    final String stripped = content.replaceFirst(RegExp(r'^\uFEFF+'), '');
    if (stripped.trim().isEmpty) {
      throw RouteParseException(
        messageVi: 'Không thể đọc file tuyến cáp: tệp rỗng hoặc không có dữ liệu.',
      );
    }
    return stripped;
  }

  static String extractBaseRouteName(String fileName) {
    final String base = p.basenameWithoutExtension(fileName.trim()).trim();
    return base.isEmpty ? 'Tuyến tham chiếu' : base;
  }

  static LatLngPoint buildValidatedPoint({
    required double latitude,
    required double longitude,
    double? altitude,
    String? contextHint,
  }) {
    if (!GeoMath.isValidWgs84(latitude, longitude)) {
      final String hint = contextHint == null ? '' : ' ($contextHint)';
      throw RouteParseException(
        messageVi:
            'Không thể đọc file tuyến cáp: tọa độ WGS84 không hợp lệ$hint.',
        technicalDetail: 'lat=$latitude, lng=$longitude',
      );
    }
    if (altitude != null && !altitude.isFinite) {
      final String hint = contextHint == null ? '' : ' ($contextHint)';
      throw RouteParseException(
        messageVi: 'Không thể đọc file tuyến cáp: cao độ không hợp lệ$hint.',
        technicalDetail: 'alt=$altitude',
      );
    }
    return LatLngPoint(
      latitude: latitude,
      longitude: longitude,
      altitude: altitude,
    );
  }

  static ({double minLat, double maxLat, double minLng, double maxLng})
      computeBoundingBox({
    required List<List<LatLngPoint>> polylines,
    required List<ParsedWaypointData> waypoints,
  }) {
    double minLat = double.infinity;
    double maxLat = -double.infinity;
    double minLng = double.infinity;
    double maxLng = -double.infinity;
    bool hasAny = false;

    for (final List<LatLngPoint> branch in polylines) {
      for (final LatLngPoint pt in branch) {
        hasAny = true;
        minLat = math.min(minLat, pt.latitude);
        maxLat = math.max(maxLat, pt.latitude);
        minLng = math.min(minLng, pt.longitude);
        maxLng = math.max(maxLng, pt.longitude);
      }
    }

    for (final ParsedWaypointData wp in waypoints) {
      hasAny = true;
      minLat = math.min(minLat, wp.latitude);
      maxLat = math.max(maxLat, wp.latitude);
      minLng = math.min(minLng, wp.longitude);
      maxLng = math.max(maxLng, wp.longitude);
    }

    if (!hasAny) {
      throw RouteParseException(
        messageVi:
            'Không thể đọc file tuyến cáp: không tìm thấy đoạn tuyến hoặc điểm mốc hợp lệ nào.',
      );
    }

    return (
      minLat: minLat,
      maxLat: maxLat,
      minLng: minLng,
      maxLng: maxLng,
    );
  }

  static String? nullIfBlank(String? value) {
    if (value == null) return null;
    final String trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}
