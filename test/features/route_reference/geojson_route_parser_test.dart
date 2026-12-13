import 'package:fiber_patrol/features/route_reference/data/parsers/geojson_route_parser.dart';
import 'package:fiber_patrol/features/route_reference/domain/entities/lat_lng_point.dart';
import 'package:fiber_patrol/features/route_reference/domain/entities/reference_route_entity.dart';
import 'package:fiber_patrol/features/route_reference/domain/entities/reference_waypoint_entity.dart';
import 'package:fiber_patrol/features/route_reference/domain/entities/route_parse_exception.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('GeoJsonRouteParser', () {
    test('đọc FeatureCollection gồm LineString, MultiLineString, GeometryCollection và Point', () {
      const String geojson = '''
{
  "type": "FeatureCollection",
  "name": "Tuyến Quang Bắc",
  "features": [
    {
      "type": "Feature",
      "properties": {"name": "Trục chính"},
      "geometry": {
        "type": "LineString",
        "coordinates": [
          [105.8000, 21.0200, 10.0],
          [105.8100, 21.0300, 12.0]
        ]
      }
    },
    {
      "type": "Feature",
      "properties": {},
      "geometry": {
        "type": "MultiLineString",
        "coordinates": [
          [[105.8100, 21.0300], [105.8200, 21.0350]],
          [[105.8200, 21.0350], [105.8300, 21.0400]]
        ]
      }
    },
    {
      "type": "Feature",
      "properties": {
        "name": "Mốc bất kỳ",
        "type": "splice_closure",
        "note": "Măng xông ngã ba"
      },
      "geometry": {
        "type": "GeometryCollection",
        "geometries": [
          {
            "type": "Point",
            "coordinates": [105.8150, 21.0325]
          }
        ]
      }
    },
    {
      "type": "Feature",
      "properties": {"name": "Trạm B"},
      "geometry": {
        "type": "Point",
        "coordinates": [105.8300, 21.0400]
      }
    }
  ]
}
''';

      final ParsedRouteData parsed = GeoJsonRouteParser.parseSync(
        fileName: 'route.geojson',
        content: geojson,
      );

      expect(parsed.name, 'Tuyến Quang Bắc');
      expect(parsed.sourceFormat, RouteSourceFormat.geojson);
      expect(parsed.polylines.length, 3);
      expect(
        parsed.polylines[0][0],
        const LatLngPoint(
          latitude: 21.0200,
          longitude: 105.8000,
          altitude: 10.0,
        ),
      );
      expect(parsed.waypoints.length, 2);
      expect(parsed.waypoints[0].waypointType, WaypointType.spliceClosure);
      expect(parsed.waypoints[0].note, 'Măng xông ngã ba');
      expect(parsed.waypoints[1].waypointType, WaypointType.station);
      expect(parsed.minLat, 21.0200);
      expect(parsed.maxLat, 21.0400);
      expect(parsed.minLng, 105.8000);
      expect(parsed.maxLng, 105.8300);
    });

    test('hỗ trợ đối tượng Feature đơn hoặc Geometry đơn lẻ', () {
      const String singleFeature = '''
{
  "type": "Feature",
  "properties": {"name": "Cột 99"},
  "geometry": {"type": "Point", "coordinates": [108.2022, 16.0544]}
}
''';
      final ParsedRouteData parsed = GeoJsonRouteParser.parseSync(
        fileName: 'da_nang.json',
        content: singleFeature,
      );

      expect(parsed.name, 'Cột 99');
      expect(parsed.waypoints.single.waypointType, WaypointType.pole);
      expect(parsed.waypoints.single.latitude, 16.0544);
      expect(parsed.waypoints.single.longitude, 108.2022);
    });

    test('từ chối JSON lỗi, sai type, tọa độ ngoài WGS84 hoặc không phải số', () {
      expect(
        () => GeoJsonRouteParser.parseSync(
          fileName: 'bad.geojson',
          content: '{invalid json',
        ),
        throwsA(
          isA<RouteParseException>().having(
            (RouteParseException e) => e.messageVi,
            'messageVi',
            startsWith('Không thể đọc file tuyến cáp'),
          ),
        ),
      );

      expect(
        () => GeoJsonRouteParser.parseSync(
          fileName: 'bad_type.geojson',
          content: '{"type": "Polygon", "coordinates": []}',
        ),
        throwsA(isA<RouteParseException>()),
      );

      expect(
        () => GeoJsonRouteParser.parseSync(
          fileName: 'bad_coords.geojson',
          content:
              '{"type": "Point", "coordinates": [190.0, 21.0]}',
        ),
        throwsA(isA<RouteParseException>()),
      );

      expect(
        () => GeoJsonRouteParser.parseSync(
          fileName: 'non_num.geojson',
          content:
              '{"type": "Point", "coordinates": ["105.8", 21.0]}',
        ),
        throwsA(isA<RouteParseException>()),
      );
    });
  });
}
