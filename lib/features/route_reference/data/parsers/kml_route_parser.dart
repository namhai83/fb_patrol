import 'package:xml/xml.dart';

import '../../domain/entities/lat_lng_point.dart';
import '../../domain/entities/reference_route_entity.dart';
import '../../domain/entities/reference_waypoint_entity.dart';
import '../../domain/entities/route_parse_exception.dart';
import '../../domain/services/waypoint_classifier.dart';
import 'route_parse_helpers.dart';

/// Bộ đọc định dạng `.kml` thuần Dart (hoạt động an toàn trong `Isolate.run`).
abstract final class KmlRouteParser {
  static ParsedRouteData parseSync({
    required String fileName,
    required String content,
  }) {
    final String normalized = RouteParseHelpers.stripBomAndValidateNonEmpty(
      content,
    );

    final XmlDocument document;
    try {
      document = XmlDocument.parse(normalized);
    } on XmlException catch (e) {
      throw RouteParseException(
        messageVi:
            'Không thể đọc file tuyến cáp: cấu trúc XML/KML không hợp lệ.',
        technicalDetail: e.toString(),
      );
    } on StateError catch (e) {
      throw RouteParseException(
        messageVi:
            'Không thể đọc file tuyến cáp: cấu trúc XML/KML không hợp lệ.',
        technicalDetail: e.toString(),
      );
    }

    final XmlElement root = document.rootElement;
    final String rootLocalName = root.name.local.toLowerCase();
    if (rootLocalName != 'kml' &&
        rootLocalName != 'document' &&
        rootLocalName != 'folder' &&
        rootLocalName != 'placemark') {
      throw RouteParseException(
        messageVi:
            'Không thể đọc file tuyến cáp: tệp XML không phải định dạng KML hợp lệ.',
        technicalDetail: 'Unexpected root element <${root.name.qualified}>',
      );
    }

    final String routeName = _resolveRouteName(document, fileName);
    final List<List<LatLngPoint>> polylines = <List<LatLngPoint>>[];
    final List<ParsedWaypointData> waypoints = <ParsedWaypointData>[];

    final List<XmlElement> placemarks =
        document.findAllElements('Placemark', namespaceUri: '*').toList();

    if (placemarks.isNotEmpty) {
      for (final XmlElement placemark in placemarks) {
        final String? name = _directChildText(placemark, 'name');
        final String? description = _directChildText(placemark, 'description');
        final String? styleUrl = _directChildText(placemark, 'styleUrl');

        final Iterable<XmlElement> lineStrings =
            placemark.findAllElements('LineString', namespaceUri: '*');
        for (final XmlElement lineString in lineStrings) {
          final List<LatLngPoint> pts = _parseLineString(lineString);
          polylines.add(pts);
        }

        final Iterable<XmlElement> points =
            placemark.findAllElements('Point', namespaceUri: '*');
        for (final XmlElement point in points) {
          final LatLngPoint coord = _parseSinglePoint(point);
          final WaypointType wpType = WaypointClassifier.classify(
            name: name,
            description: description,
            styleUrl: styleUrl,
          );
          waypoints.add(
            ParsedWaypointData(
              sequenceNo: waypoints.length,
              name: name,
              waypointType: wpType,
              note: description,
              latitude: coord.latitude,
              longitude: coord.longitude,
              altitude: coord.altitude,
            ),
          );
        }
      }
    } else {
      for (final XmlElement lineString
          in document.findAllElements('LineString', namespaceUri: '*')) {
        polylines.add(_parseLineString(lineString));
      }
      for (final XmlElement point
          in document.findAllElements('Point', namespaceUri: '*')) {
        final LatLngPoint coord = _parseSinglePoint(point);
        waypoints.add(
          ParsedWaypointData(
            sequenceNo: waypoints.length,
            name: null,
            waypointType: WaypointType.waypoint,
            note: null,
            latitude: coord.latitude,
            longitude: coord.longitude,
            altitude: coord.altitude,
          ),
        );
      }
    }

    final ({double minLat, double maxLat, double minLng, double maxLng}) bbox =
        RouteParseHelpers.computeBoundingBox(
      polylines: polylines,
      waypoints: waypoints,
    );

    return ParsedRouteData(
      name: routeName,
      sourceFormat: RouteSourceFormat.kml,
      originalFileName: fileName,
      polylines: polylines,
      waypoints: waypoints,
      minLat: bbox.minLat,
      maxLat: bbox.maxLat,
      minLng: bbox.minLng,
      maxLng: bbox.maxLng,
    );
  }

  static String _resolveRouteName(XmlDocument document, String fileName) {
    for (final XmlElement doc
        in document.findAllElements('Document', namespaceUri: '*')) {
      final String? docName = _directChildText(doc, 'name');
      if (docName != null) return docName;
    }
    for (final XmlElement folder
        in document.findAllElements('Folder', namespaceUri: '*')) {
      final String? folderName = _directChildText(folder, 'name');
      if (folderName != null) return folderName;
    }
    return RouteParseHelpers.extractBaseRouteName(fileName);
  }

  static String? _directChildText(XmlElement parent, String localName) {
    for (final XmlElement child
        in parent.findElements(localName, namespaceUri: '*')) {
      final String? text = RouteParseHelpers.nullIfBlank(child.innerText);
      if (text != null) return text;
    }
    return null;
  }

  static List<LatLngPoint> _parseLineString(XmlElement lineString) {
    final Iterable<XmlElement> coordElements =
        lineString.findAllElements('coordinates', namespaceUri: '*');
    if (coordElements.isEmpty) {
      throw RouteParseException(
        messageVi:
            'Không thể đọc file tuyến cáp: thẻ <LineString> thiếu <coordinates>.',
      );
    }

    final List<LatLngPoint> points = _parseCoordinatesText(
      coordElements.first.innerText,
    );
    if (points.length < 2) {
      throw RouteParseException(
        messageVi:
            'Không thể đọc file tuyến cáp: <LineString> cần tối thiểu 2 điểm tọa độ hợp lệ.',
      );
    }
    return points;
  }

  static LatLngPoint _parseSinglePoint(XmlElement point) {
    final Iterable<XmlElement> coordElements =
        point.findAllElements('coordinates', namespaceUri: '*');
    if (coordElements.isEmpty) {
      throw RouteParseException(
        messageVi:
            'Không thể đọc file tuyến cáp: thẻ <Point> thiếu <coordinates>.',
      );
    }

    final List<LatLngPoint> points = _parseCoordinatesText(
      coordElements.first.innerText,
    );
    if (points.isEmpty) {
      throw RouteParseException(
        messageVi:
            'Không thể đọc file tuyến cáp: thẻ <Point> không có tọa độ hợp lệ.',
      );
    }
    return points.first;
  }

  static List<LatLngPoint> _parseCoordinatesText(String rawText) {
    final String trimmed = rawText.trim();
    if (trimmed.isEmpty) {
      throw RouteParseException(
        messageVi:
            'Không thể đọc file tuyến cáp: thẻ <coordinates> KML bị rỗng.',
      );
    }

    final List<String> tuples = trimmed.split(RegExp(r'\s+'));
    final List<LatLngPoint> result = <LatLngPoint>[];

    for (final String tuple in tuples) {
      if (tuple.isEmpty) continue;
      final List<String> parts = tuple.split(',');
      if (parts.length < 2) {
        throw RouteParseException(
          messageVi:
              'Không thể đọc file tuyến cáp: chuỗi tọa độ KML không đúng định dạng lon,lat[,alt].',
          technicalDetail: 'Invalid tuple "$tuple"',
        );
      }

      final double? lng = double.tryParse(parts[0].trim());
      final double? lat = double.tryParse(parts[1].trim());
      if (lng == null || lat == null) {
        throw RouteParseException(
          messageVi:
              'Không thể đọc file tuyến cáp: tọa độ KML chứa giá trị không phải số.',
          technicalDetail: 'Non-numeric tuple "$tuple"',
        );
      }

      double? alt;
      if (parts.length >= 3 && parts[2].trim().isNotEmpty) {
        alt = double.tryParse(parts[2].trim());
        if (alt == null) {
          throw RouteParseException(
            messageVi:
                'Không thể đọc file tuyến cáp: cao độ KML không phải số hợp lệ.',
            technicalDetail: 'Invalid altitude in "$tuple"',
          );
        }
      }

      result.add(
        RouteParseHelpers.buildValidatedPoint(
          latitude: lat,
          longitude: lng,
          altitude: alt,
          contextHint: 'KML',
        ),
      );
    }

    return result;
  }
}
