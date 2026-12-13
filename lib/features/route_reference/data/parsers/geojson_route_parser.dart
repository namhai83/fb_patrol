import 'dart:convert';

import '../../domain/entities/lat_lng_point.dart';
import '../../domain/entities/reference_route_entity.dart';
import '../../domain/entities/reference_waypoint_entity.dart';
import '../../domain/entities/route_parse_exception.dart';
import '../../domain/services/waypoint_classifier.dart';
import 'route_parse_helpers.dart';

/// Bộ đọc định dạng `.geojson` / `.json` thuần Dart (hoạt động an toàn trong `Isolate.run`).
abstract final class GeoJsonRouteParser {
  static const Set<String> _supportedRootTypes = <String>{
    'FeatureCollection',
    'Feature',
    'GeometryCollection',
    'LineString',
    'MultiLineString',
    'Point',
  };

  static ParsedRouteData parseSync({
    required String fileName,
    required String content,
  }) {
    final String normalized = RouteParseHelpers.stripBomAndValidateNonEmpty(
      content,
    );

    final Object? decoded;
    try {
      decoded = jsonDecode(normalized);
    } on FormatException catch (e) {
      throw RouteParseException(
        messageVi:
            'Không thể đọc file tuyến cáp: dữ liệu JSON/GeoJSON không hợp lệ.',
        technicalDetail: e.message,
      );
    }

    if (decoded is! Map<String, dynamic>) {
      throw RouteParseException(
        messageVi:
            'Không thể đọc file tuyến cáp: đối tượng gốc GeoJSON phải là JSON object.',
      );
    }

    final Object? rawType = decoded['type'];
    if (rawType is! String || !_supportedRootTypes.contains(rawType)) {
      throw RouteParseException(
        messageVi:
            'Không thể đọc file tuyến cáp: trường "type" trong GeoJSON không hợp lệ hoặc không được hỗ trợ.',
        technicalDetail: 'type=$rawType',
      );
    }

    final List<List<LatLngPoint>> polylines = <List<LatLngPoint>>[];
    final List<ParsedWaypointData> waypoints = <ParsedWaypointData>[];
    String? discoveredName = _readNonEmptyString(decoded['name']);

    if (rawType == 'FeatureCollection') {
      final Object? rawFeatures = decoded['features'];
      if (rawFeatures is! List<dynamic>) {
        throw RouteParseException(
          messageVi:
              'Không thể đọc file tuyến cáp: FeatureCollection thiếu danh sách "features" hợp lệ.',
        );
      }
      for (final Object? item in rawFeatures) {
        if (item is! Map<String, dynamic>) {
          throw RouteParseException(
            messageVi:
                'Không thể đọc file tuyến cáp: phần tử trong "features" không phải JSON object.',
          );
        }
        discoveredName ??= _extractFeatureName(item);
        _parseFeature(
          feature: item,
          polylines: polylines,
          waypoints: waypoints,
        );
      }
    } else if (rawType == 'Feature') {
      discoveredName ??= _extractFeatureName(decoded);
      _parseFeature(
        feature: decoded,
        polylines: polylines,
        waypoints: waypoints,
      );
    } else {
      _parseGeometry(
        geometry: decoded,
        properties: null,
        polylines: polylines,
        waypoints: waypoints,
      );
    }

    final ({double minLat, double maxLat, double minLng, double maxLng}) bbox =
        RouteParseHelpers.computeBoundingBox(
      polylines: polylines,
      waypoints: waypoints,
    );

    return ParsedRouteData(
      name: discoveredName ?? RouteParseHelpers.extractBaseRouteName(fileName),
      sourceFormat: RouteSourceFormat.geojson,
      originalFileName: fileName,
      polylines: polylines,
      waypoints: waypoints,
      minLat: bbox.minLat,
      maxLat: bbox.maxLat,
      minLng: bbox.minLng,
      maxLng: bbox.maxLng,
    );
  }

  static void _parseFeature({
    required Map<String, dynamic> feature,
    required List<List<LatLngPoint>> polylines,
    required List<ParsedWaypointData> waypoints,
  }) {
    if (feature['type'] != 'Feature') {
      throw RouteParseException(
        messageVi:
            'Không thể đọc file tuyến cáp: phần tử Feature có trường "type" không hợp lệ.',
      );
    }
    final Object? rawProps = feature['properties'];
    final Map<String, dynamic>? props =
        rawProps is Map<String, dynamic> ? rawProps : null;

    final Object? rawGeom = feature['geometry'];
    if (rawGeom == null) {
      return;
    }
    if (rawGeom is! Map<String, dynamic>) {
      throw RouteParseException(
        messageVi:
            'Không thể đọc file tuyến cáp: trường "geometry" trong Feature không hợp lệ.',
      );
    }

    _parseGeometry(
      geometry: rawGeom,
      properties: props,
      polylines: polylines,
      waypoints: waypoints,
    );
  }

  static void _parseGeometry({
    required Map<String, dynamic> geometry,
    required Map<String, dynamic>? properties,
    required List<List<LatLngPoint>> polylines,
    required List<ParsedWaypointData> waypoints,
  }) {
    final Object? geomType = geometry['type'];
    if (geomType is! String) {
      throw RouteParseException(
        messageVi:
            'Không thể đọc file tuyến cáp: đối tượng geometry thiếu trường "type".',
      );
    }

    switch (geomType) {
      case 'GeometryCollection':
        final Object? rawGeoms = geometry['geometries'];
        if (rawGeoms is! List<dynamic>) {
          throw RouteParseException(
            messageVi:
                'Không thể đọc file tuyến cáp: GeometryCollection thiếu mảng "geometries".',
          );
        }
        for (final Object? child in rawGeoms) {
          if (child is! Map<String, dynamic>) {
            throw RouteParseException(
              messageVi:
                  'Không thể đọc file tuyến cáp: phần tử trong GeometryCollection không hợp lệ.',
            );
          }
          _parseGeometry(
            geometry: child,
            properties: properties,
            polylines: polylines,
            waypoints: waypoints,
          );
        }
      case 'LineString':
        polylines.add(_parseCoordinateLine(geometry['coordinates']));
      case 'MultiLineString':
        final Object? rawLines = geometry['coordinates'];
        if (rawLines is! List<dynamic>) {
          throw RouteParseException(
            messageVi:
                'Không thể đọc file tuyến cáp: MultiLineString thiếu mảng tọa độ hợp lệ.',
          );
        }
        for (final Object? line in rawLines) {
          polylines.add(_parseCoordinateLine(line));
        }
      case 'Point':
        final LatLngPoint pt = _parsePosition(geometry['coordinates']);
        final String? name = _readFirstString(
          properties,
          const <String>['name', 'title', 'label'],
        );
        final String? note = _readFirstString(
          properties,
          const <String>['note', 'description', 'ghi_chu'],
        );
        final String? explicitType = _readFirstString(
          properties,
          const <String>['type', 'waypoint_type', 'waypointType', 'loai'],
        );
        final WaypointType wpType = WaypointClassifier.classify(
          explicitType: explicitType,
          name: name,
          description: note,
        );
        waypoints.add(
          ParsedWaypointData(
            sequenceNo: waypoints.length,
            name: name,
            waypointType: wpType,
            note: note,
            latitude: pt.latitude,
            longitude: pt.longitude,
            altitude: pt.altitude,
          ),
        );
      default:
        throw RouteParseException(
          messageVi:
              'Không thể đọc file tuyến cáp: loại hình học GeoJSON "$geomType" không được hỗ trợ.',
        );
    }
  }

  static List<LatLngPoint> _parseCoordinateLine(Object? rawLine) {
    if (rawLine is! List<dynamic> || rawLine.length < 2) {
      throw RouteParseException(
        messageVi:
            'Không thể đọc file tuyến cáp: LineString GeoJSON cần tối thiểu 2 điểm tọa độ.',
      );
    }
    return rawLine.map(_parsePosition).toList();
  }

  static LatLngPoint _parsePosition(Object? rawPosition) {
    if (rawPosition is! List<dynamic> || rawPosition.length < 2) {
      throw RouteParseException(
        messageVi:
            'Không thể đọc file tuyến cáp: tọa độ GeoJSON phải ở dạng [kinh độ, vĩ độ].',
      );
    }

    final Object? rawLng = rawPosition[0];
    final Object? rawLat = rawPosition[1];
    if (rawLng is! num || rawLat is! num) {
      throw RouteParseException(
        messageVi:
            'Không thể đọc file tuyến cáp: tọa độ GeoJSON chứa giá trị không phải số.',
      );
    }

    double? alt;
    if (rawPosition.length >= 3 && rawPosition[2] != null) {
      final Object? rawAlt = rawPosition[2];
      if (rawAlt is! num) {
        throw RouteParseException(
          messageVi:
              'Không thể đọc file tuyến cáp: cao độ GeoJSON không phải số hợp lệ.',
        );
      }
      alt = rawAlt.toDouble();
    }

    return RouteParseHelpers.buildValidatedPoint(
      latitude: rawLat.toDouble(),
      longitude: rawLng.toDouble(),
      altitude: alt,
      contextHint: 'GeoJSON',
    );
  }

  static String? _extractFeatureName(Map<String, dynamic> feature) {
    final Object? rawProps = feature['properties'];
    if (rawProps is! Map<String, dynamic>) return null;
    return _readFirstString(
      rawProps,
      const <String>['route_name', 'name', 'title'],
    );
  }

  static String? _readFirstString(
    Map<String, dynamic>? map,
    List<String> keys,
  ) {
    if (map == null) return null;
    for (final String key in keys) {
      final String? value = _readNonEmptyString(map[key]);
      if (value != null) return value;
    }
    return null;
  }

  static String? _readNonEmptyString(Object? value) {
    if (value is String) {
      return RouteParseHelpers.nullIfBlank(value);
    }
    return null;
  }
}
