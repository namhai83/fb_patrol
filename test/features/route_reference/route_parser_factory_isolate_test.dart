import 'dart:convert';

import 'package:fiber_patrol/features/route_reference/data/parsers/route_parser_factory.dart';
import 'package:fiber_patrol/features/route_reference/domain/entities/reference_route_entity.dart';
import 'package:fiber_patrol/features/route_reference/domain/entities/route_parse_exception.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const RouteParserFactory factory = RouteParserFactory();

  group('RouteParserFactory (Isolate.run)', () {
    test('phân tích qua Isolate.run cho KML, GeoJSON, CSV (không phân biệt hoa thường đuôi tệp)', () async {
      const String kml = '''
<kml><Document><name>KML Iso</name>
<Placemark><LineString><coordinates>105.8,21.0 105.9,21.1</coordinates></LineString></Placemark>
</Document></kml>
''';
      final ParsedRouteData kmlRes = await factory.parseBytes(
        fileName: 'ROUTE.KML',
        bytes: utf8.encode(kml),
      );
      expect(kmlRes.sourceFormat, RouteSourceFormat.kml);
      expect(kmlRes.polylines.first.length, 2);

      const String geojson =
          '{"type":"Feature","properties":{"name":"Trạm 1"},"geometry":{"type":"Point","coordinates":[105.8,21.0]}}';
      final ParsedRouteData geoRes = await factory.parseContent(
        fileName: 'route.GeoJSON',
        content: geojson,
      );
      expect(geoRes.sourceFormat, RouteSourceFormat.geojson);
      expect(geoRes.waypoints.length, 1);

      final StringBuffer largeCsv = StringBuffer('stt,lat,lng,name\n');
      for (int i = 1; i <= 2500; i++) {
        final double lat = 21.0 + (i * 0.0001);
        final double lng = 105.8 + (i * 0.0001);
        largeCsv.writeln('$i,$lat,$lng,Cột $i');
      }
      final ParsedRouteData csvRes = await factory.parseBytes(
        fileName: 'large.csv',
        bytes: utf8.encode(largeCsv.toString()),
      );
      expect(csvRes.sourceFormat, RouteSourceFormat.csv);
      expect(csvRes.waypoints.length, 2500);
      expect(csvRes.polylines.single.length, 2500);
    });

    test('từ chối định dạng tệp lạ, tệp 0 byte và bytes không phải UTF-8', () async {
      await expectLater(
        () => factory.parseContent(fileName: 'route.gpx', content: '<gpx/>'),
        throwsA(
          isA<RouteParseException>().having(
            (RouteParseException e) => e.messageVi,
            'messageVi',
            startsWith('Không thể đọc file tuyến cáp'),
          ),
        ),
      );

      await expectLater(
        () => factory.parseBytes(fileName: 'empty.csv', bytes: const <int>[]),
        throwsA(isA<RouteParseException>()),
      );

      await expectLater(
        () => factory.parseBytes(
          fileName: 'bad_utf8.csv',
          bytes: const <int>[0xFF, 0xFE, 0x80],
        ),
        throwsA(
          isA<RouteParseException>().having(
            (RouteParseException e) => e.messageVi,
            'messageVi',
            startsWith('Không thể đọc file tuyến cáp'),
          ),
        ),
      );
    });
  });
}
