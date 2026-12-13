import 'package:fiber_patrol/core/utils/geo_math.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('GeoMath', () {
    test('haversineMeters trả 0 cho cùng một điểm và tính đúng khoảng cách thực tế', () {
      expect(GeoMath.haversineMeters(21.0285, 105.8542, 21.0285, 105.8542), 0.0);

      // Hồ Hoàn Kiếm -> Lăng Bác (~2.2–2.6 km)
      final double dist = GeoMath.haversineMeters(
        21.028511,
        105.852020,
        21.036780,
        105.834710,
      );
      expect(dist, greaterThan(1800.0));
      expect(dist, lessThan(2500.0));
    });

    test('polylineLengthMeters và segmentedTrackLengthMeters không nối qua khoảng tạm dừng', () {
      expect(GeoMath.polylineLengthMeters(const []), 0.0);
      expect(
        GeoMath.polylineLengthMeters(const [
          (latitude: 21.0, longitude: 105.8),
        ]),
        0.0,
      );

      final double seg0 = GeoMath.haversineMeters(21.0, 105.8, 21.001, 105.8);
      final double seg1 = GeoMath.haversineMeters(21.05, 105.85, 21.051, 105.85);
      final double segmentedTotal = GeoMath.segmentedTrackLengthMeters(const [
        (segmentIndex: 0, latitude: 21.0, longitude: 105.8),
        (segmentIndex: 0, latitude: 21.001, longitude: 105.8),
        (segmentIndex: 1, latitude: 21.05, longitude: 105.85),
        (segmentIndex: 1, latitude: 21.051, longitude: 105.85),
      ]);

      expect(segmentedTotal, closeTo(seg0 + seg1, 0.01));
    });

    test('isValidWgs84 và isNullIsland kiểm tra chính xác biên độ', () {
      expect(GeoMath.isValidWgs84(90.0, 180.0), isTrue);
      expect(GeoMath.isValidWgs84(-90.0, -180.0), isTrue);
      expect(GeoMath.isValidWgs84(90.0001, 105.0), isFalse);
      expect(GeoMath.isValidWgs84(21.0, -180.1), isFalse);
      expect(GeoMath.isValidWgs84(double.nan, 105.0), isFalse);
      expect(GeoMath.isValidWgs84(21.0, double.infinity), isFalse);

      expect(GeoMath.isNullIsland(0.0, 0.0), isTrue);
      expect(GeoMath.isNullIsland(21.0, 105.0), isFalse);
    });
  });
}
