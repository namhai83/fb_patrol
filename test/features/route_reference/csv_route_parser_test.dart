import 'package:fiber_patrol/features/route_reference/data/parsers/csv_route_parser.dart';
import 'package:fiber_patrol/features/route_reference/domain/entities/reference_route_entity.dart';
import 'package:fiber_patrol/features/route_reference/domain/entities/reference_waypoint_entity.dart';
import 'package:fiber_patrol/features/route_reference/domain/entities/route_parse_exception.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CsvRouteParser', () {
    test('xử lý UTF-8 BOM, sep=;, cột tiếng Việt, dấu phẩy trong ngoặc kép và sắp xếp số học stt (1,2,10)', () {
      const String csv = '\uFEFFsep=;\n'
          'STT;Tên;Vĩ độ;Kinh độ;Loại;Ghi chú\n'
          '10;Trạm cuối;21.0500;105.8500;;"Gần chợ, cầu vượt"\n'
          '2;Măng xông 2;21.0200;105.8200;;"Hộp 24FO | ngã tư"\n'
          '1;Cột đầu;21.0100;105.8100;;"Đầu tuyến"\n';

      final ParsedRouteData parsed = CsvRouteParser.parseSync(
        fileName: 'tuyen_excel.csv',
        content: csv,
      );

      expect(parsed.name, 'tuyen_excel');
      expect(parsed.sourceFormat, RouteSourceFormat.csv);
      expect(parsed.waypoints.length, 3);
      // Thứ tự sau sắp xếp số học stt: 1 -> 2 -> 10 (không phải 1 -> 10 -> 2)
      expect(parsed.waypoints[0].name, 'Cột đầu');
      expect(parsed.waypoints[0].waypointType, WaypointType.pole);
      expect(parsed.waypoints[0].sequenceNo, 0);

      expect(parsed.waypoints[1].name, 'Măng xông 2');
      expect(parsed.waypoints[1].waypointType, WaypointType.spliceClosure);
      expect(parsed.waypoints[1].note, 'Hộp 24FO | ngã tư');
      expect(parsed.waypoints[1].sequenceNo, 1);

      expect(parsed.waypoints[2].name, 'Trạm cuối');
      expect(parsed.waypoints[2].waypointType, WaypointType.station);
      expect(parsed.waypoints[2].note, 'Gần chợ, cầu vượt');
      expect(parsed.waypoints[2].sequenceNo, 2);

      // Polyline nối các điểm theo đúng thứ tự stt đã sắp xếp
      expect(parsed.polylines.length, 1);
      expect(parsed.polylines.first.length, 3);
      expect(parsed.polylines.first[0].latitude, 21.0100);
      expect(parsed.polylines.first[1].latitude, 21.0200);
      expect(parsed.polylines.first[2].latitude, 21.0500);
    });

    test('tự nhận diện dấu tab và dấu phẩy kể cả khi ghi chú chứa dấu ; hoặc |, giữ nguyên thứ tự khi không có stt', () {
      const String tsv =
          'latitude\tlongitude\tname\tnote\n'
          '10.770\t106.700\tPole 1\t"Note ; with | delimiters"\n'
          '10.775\t106.705\tSplice A\t"Second point"\n';

      final ParsedRouteData parsed = CsvRouteParser.parseSync(
        fileName: 'hcm_route.csv',
        content: tsv,
      );

      expect(parsed.waypoints.length, 2);
      expect(parsed.waypoints[0].name, 'Pole 1');
      expect(parsed.waypoints[0].waypointType, WaypointType.pole);
      expect(parsed.waypoints[1].name, 'Splice A');
      expect(parsed.waypoints[1].waypointType, WaypointType.spliceClosure);
      expect(parsed.polylines.length, 1);
    });

    test('từ chối CSV thiếu cột lat/lng, chỉ có tiêu đề, tọa độ không phải số hoặc ngoài WGS84', () {
      expect(
        () => CsvRouteParser.parseSync(
          fileName: 'header_only.csv',
          content: 'lat,lng,name\n',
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
        () => CsvRouteParser.parseSync(
          fileName: 'missing_lng.csv',
          content: 'lat,name\n21.0,Cot 1\n',
        ),
        throwsA(isA<RouteParseException>()),
      );

      expect(
        () => CsvRouteParser.parseSync(
          fileName: 'bad_num.csv',
          content: 'lat,lng\nnot_a_num,105.8\n',
        ),
        throwsA(isA<RouteParseException>()),
      );

      expect(
        () => CsvRouteParser.parseSync(
          fileName: 'bad_range.csv',
          content: 'lat,lng\n21.0,185.0\n',
        ),
        throwsA(isA<RouteParseException>()),
      );
    });
  });
}
