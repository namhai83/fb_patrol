import '../entities/reference_route_entity.dart';

/// Giao diện thuần Dart phân tích tệp tuyến cáp (`.kml`, `.geojson`, `.csv`).
abstract interface class IRouteFileParser {
  Future<ParsedRouteData> parseBytes({
    required String fileName,
    required List<int> bytes,
  });

  Future<ParsedRouteData> parseContent({
    required String fileName,
    required String content,
  });
}
