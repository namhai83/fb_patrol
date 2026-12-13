import 'package:fiber_patrol/features/route_reference/data/parsers/kml_route_parser.dart';
import 'package:fiber_patrol/features/route_reference/domain/entities/lat_lng_point.dart';
import 'package:fiber_patrol/features/route_reference/domain/entities/reference_route_entity.dart';
import 'package:fiber_patrol/features/route_reference/domain/entities/reference_waypoint_entity.dart';
import 'package:fiber_patrol/features/route_reference/domain/entities/route_parse_exception.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('KmlRouteParser', () {
    test('đọc KML có namespace mặc định, Folder lồng nhau, MultiGeometry, CDATA và đảo trục [lng,lat,alt]', () {
      const String kml = '''
<?xml version="1.0" encoding="UTF-8"?>
<kml xmlns="http://www.opengis.net/kml/2.2">
  <Document>
    <name>Tuyến Cáp HN - HP</name>
    <Folder>
      <name>Nhánh chính</name>
      <Placemark>
        <name>Đoạn trục</name>
        <MultiGeometry>
          <LineString>
            <coordinates>
              105.804817,21.028511,12.5 105.810000,21.030000,15.0
            </coordinates>
          </LineString>
          <LineString>
            <coordinates>
              105.810000,21.030000 105.820000,21.035000
            </coordinates>
          </LineString>
        </MultiGeometry>
      </Placemark>
      <Folder>
        <name>Điểm mốc</name>
        <Placemark>
          <name>Cột BTLT 01</name>
          <description><![CDATA[Cột đầu tuyến gần ngã tư]]></description>
          <Point>
            <coordinates>105.804817,21.028511,12.5</coordinates>
          </Point>
        </Placemark>
        <Placemark>
          <name>Măng xông MX-02</name>
          <Point>
            <coordinates>105.815000,21.032000</coordinates>
          </Point>
        </Placemark>
        <Placemark>
          <name>Trạm POP Gia Lâm</name>
          <Point>
            <coordinates>105.825000,21.040000</coordinates>
          </Point>
        </Placemark>
      </Folder>
    </Folder>
  </Document>
</kml>
''';

      final ParsedRouteData parsed = KmlRouteParser.parseSync(
        fileName: 'tuyen_hn_hp.kml',
        content: kml,
      );

      expect(parsed.name, 'Tuyến Cáp HN - HP');
      expect(parsed.sourceFormat, RouteSourceFormat.kml);
      expect(parsed.polylines.length, 2);
      expect(
        parsed.polylines.first.first,
        const LatLngPoint(
          latitude: 21.028511,
          longitude: 105.804817,
          altitude: 12.5,
        ),
      );
      expect(parsed.waypoints.length, 3);
      expect(parsed.waypoints[0].waypointType, WaypointType.pole);
      expect(parsed.waypoints[0].note, 'Cột đầu tuyến gần ngã tư');
      expect(parsed.waypoints[1].waypointType, WaypointType.spliceClosure);
      expect(parsed.waypoints[2].waypointType, WaypointType.station);

      expect(parsed.minLat, closeTo(21.028511, 1e-6));
      expect(parsed.maxLat, closeTo(21.040000, 1e-6));
      expect(parsed.minLng, closeTo(105.804817, 1e-6));
      expect(parsed.maxLng, closeTo(105.825000, 1e-6));
    });

    test('dùng tên file làm fallback khi thiếu Document/Folder name và hỗ trợ prefix namespace kml:', () {
      const String kml = '''
<kml:kml xmlns:kml="http://www.opengis.net/kml/2.2">
  <kml:Placemark>
    <kml:name>Điểm mốc đơn</kml:name>
    <kml:Point>
      <kml:coordinates>106.7000,10.7700</kml:coordinates>
    </kml:Point>
  </kml:Placemark>
</kml:kml>
''';

      final ParsedRouteData parsed = KmlRouteParser.parseSync(
        fileName: 'Tuyen_Mien_Nam.KML',
        content: kml,
      );

      expect(parsed.name, 'Tuyen_Mien_Nam');
      expect(parsed.polylines, isEmpty);
      expect(parsed.waypoints.length, 1);
      expect(parsed.waypoints.first.latitude, 10.77);
      expect(parsed.waypoints.first.longitude, 106.70);
    });

    test('từ chối KML rỗng, XML lỗi cú pháp, tọa độ ngoài WGS84 hoặc không phải số', () {
      expect(
        () => KmlRouteParser.parseSync(fileName: 'empty.kml', content: '   '),
        throwsA(
          isA<RouteParseException>().having(
            (RouteParseException e) => e.messageVi,
            'messageVi',
            startsWith('Không thể đọc file tuyến cáp'),
          ),
        ),
      );

      expect(
        () => KmlRouteParser.parseSync(
          fileName: 'bad.kml',
          content: '<kml><Document></kml>',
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
        () => KmlRouteParser.parseSync(
          fileName: 'out_of_range.kml',
          content: '''
<kml><Placemark><Point><coordinates>105.8,95.0</coordinates></Point></Placemark></kml>
''',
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
        () => KmlRouteParser.parseSync(
          fileName: 'non_numeric.kml',
          content: '''
<kml><Placemark><LineString><coordinates>abc,21.0 105.8,21.1</coordinates></LineString></Placemark></kml>
''',
        ),
        throwsA(isA<RouteParseException>()),
      );
    });
  });
}
