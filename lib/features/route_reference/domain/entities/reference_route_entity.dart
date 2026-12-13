import 'lat_lng_point.dart';
import 'reference_waypoint_entity.dart';

/// Định dạng tệp tuyến cáp tham chiếu được hỗ trợ.
enum RouteSourceFormat {
  kml('kml'),
  geojson('geojson'),
  csv('csv');

  const RouteSourceFormat(this.storageValue);

  final String storageValue;

  static RouteSourceFormat fromStorageValue(String value) {
    switch (value) {
      case 'kml':
        return RouteSourceFormat.kml;
      case 'geojson':
        return RouteSourceFormat.geojson;
      case 'csv':
        return RouteSourceFormat.csv;
      default:
        throw ArgumentError.value(value, 'value', 'Unsupported route format');
    }
  }

  static RouteSourceFormat? fromFileName(String fileName) {
    final String lower = fileName.trim().toLowerCase();
    if (lower.endsWith('.kml')) {
      return RouteSourceFormat.kml;
    }
    if (lower.endsWith('.geojson') || lower.endsWith('.json')) {
      return RouteSourceFormat.geojson;
    }
    if (lower.endsWith('.csv')) {
      return RouteSourceFormat.csv;
    }
    return null;
  }
}

/// Kết quả phân tích tệp tuyến cáp trước khi lưu SQLite.
class ParsedRouteData {
  const ParsedRouteData({
    required this.name,
    required this.sourceFormat,
    required this.originalFileName,
    required this.polylines,
    required this.waypoints,
    required this.minLat,
    required this.maxLat,
    required this.minLng,
    required this.maxLng,
  });

  final String name;
  final RouteSourceFormat sourceFormat;
  final String originalFileName;
  final List<List<LatLngPoint>> polylines;
  final List<ParsedWaypointData> waypoints;
  final double minLat;
  final double maxLat;
  final double minLng;
  final double maxLng;
}

/// Thực thể tuyến cáp tham chiếu đã lưu trong cơ sở dữ liệu cục bộ.
class ReferenceRouteEntity {
  const ReferenceRouteEntity({
    required this.id,
    required this.name,
    required this.sourceFormat,
    required this.originalFileName,
    required this.polylines,
    required this.waypointCount,
    required this.minLat,
    required this.maxLat,
    required this.minLng,
    required this.maxLng,
    required this.importedAt,
  });

  final String id;
  final String name;
  final RouteSourceFormat sourceFormat;
  final String originalFileName;
  final List<List<LatLngPoint>> polylines;
  final int waypointCount;
  final double minLat;
  final double maxLat;
  final double minLng;
  final double maxLng;
  final DateTime importedAt;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ReferenceRouteEntity &&
            other.id == id &&
            other.name == name &&
            other.sourceFormat == sourceFormat &&
            other.originalFileName == originalFileName &&
            other.waypointCount == waypointCount &&
            other.minLat == minLat &&
            other.maxLat == maxLat &&
            other.minLng == minLng &&
            other.maxLng == maxLng &&
            other.importedAt == importedAt &&
            _polylinesEqual(other.polylines, polylines));
  }

  @override
  int get hashCode => Object.hash(
        id,
        name,
        sourceFormat,
        originalFileName,
        waypointCount,
        minLat,
        maxLat,
        minLng,
        maxLng,
        importedAt,
        Object.hashAll(
          polylines.map((List<LatLngPoint> branch) => Object.hashAll(branch)),
        ),
      );

  static bool _polylinesEqual(
    List<List<LatLngPoint>> a,
    List<List<LatLngPoint>> b,
  ) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      final List<LatLngPoint> branchA = a[i];
      final List<LatLngPoint> branchB = b[i];
      if (branchA.length != branchB.length) return false;
      for (int j = 0; j < branchA.length; j++) {
        if (branchA[j] != branchB[j]) return false;
      }
    }
    return true;
  }
}
