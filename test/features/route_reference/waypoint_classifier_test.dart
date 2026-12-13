import 'package:fiber_patrol/features/route_reference/domain/entities/reference_waypoint_entity.dart';
import 'package:fiber_patrol/features/route_reference/domain/services/waypoint_classifier.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('WaypointClassifier', () {
    test('nhận diện cột/trụ/pole tiếng Việt có dấu, không dấu và tiếng Anh', () {
      expect(WaypointClassifier.classify(name: 'Cột 14'), WaypointType.pole);
      expect(WaypointClassifier.classify(name: 'Cot_01'), WaypointType.pole);
      expect(WaypointClassifier.classify(name: 'Trụ BTLT 8.5m'), WaypointType.pole);
      expect(WaypointClassifier.classify(name: 'Tru 09'), WaypointType.pole);
      expect(WaypointClassifier.classify(name: 'Pole-12'), WaypointType.pole);
      expect(
        WaypointClassifier.classify(styleUrl: '#poleStyle'),
        WaypointType.waypoint,
      );
      expect(
        WaypointClassifier.classify(styleUrl: '#pole'),
        WaypointType.pole,
      );
    });

    test('nhận diện măng xông / splice / mx', () {
      expect(
        WaypointClassifier.classify(name: 'Măng xông 02'),
        WaypointType.spliceClosure,
      );
      expect(
        WaypointClassifier.classify(name: 'Mang xong A'),
        WaypointType.spliceClosure,
      );
      expect(
        WaypointClassifier.classify(name: 'Splice_1'),
        WaypointType.spliceClosure,
      );
      expect(
        WaypointClassifier.classify(name: 'MX-03'),
        WaypointType.spliceClosure,
      );
      expect(
        WaypointClassifier.classify(description: 'Hộp splice_closure 24FO'),
        WaypointType.spliceClosure,
      );
    });

    test('nhận diện trạm / station / pop', () {
      expect(WaypointClassifier.classify(name: 'Trạm A'), WaypointType.station);
      expect(
        WaypointClassifier.classify(name: 'Tram POP Cầu Giấy'),
        WaypointType.station,
      );
      expect(
        WaypointClassifier.classify(name: 'Station-East'),
        WaypointType.station,
      );
      expect(
        WaypointClassifier.classify(name: 'POP-HN01'),
        WaypointType.station,
      );
    });

    test('ưu tiên explicitType trước name/description và fallback về waypoint', () {
      expect(
        WaypointClassifier.classify(
          explicitType: 'splice_closure',
          name: 'Cột 01',
        ),
        WaypointType.spliceClosure,
      );
      expect(
        WaypointClassifier.classify(
          explicitType: 'station',
          name: 'Măng xông 01',
        ),
        WaypointType.station,
      );
      // Không khớp nhầm substring như "cotton" -> "cot"
      expect(
        WaypointClassifier.classify(name: 'Cotton Warehouse'),
        WaypointType.waypoint,
      );
      expect(
        WaypointClassifier.classify(name: 'Điểm rẽ nhánh'),
        WaypointType.waypoint,
      );
      expect(WaypointClassifier.classify(), WaypointType.waypoint);
    });
  });
}
