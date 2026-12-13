import 'package:fiber_patrol/core/utils/geo_math.dart';
import 'package:fiber_patrol/features/patrol/domain/entities/gps_point_entity.dart';
import 'package:fiber_patrol/features/patrol/domain/services/gps_dual_trigger_filter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('GpsDualTriggerFilter', () {
    final DateTime t0 = DateTime.utc(2026, 11, 30, 8, 0, 0);

    test('chấp nhận ngay điểm hợp lệ đầu tiên và điểm đầu của segment mới với deltaDistanceM = 0', () {
      final GpsDualTriggerFilter filter = GpsDualTriggerFilter();

      final DualTriggerDecision d0 = filter.evaluate(
        GpsSample(latitude: 21.0285, longitude: 105.8542, accuracy: 4.5, timestamp: t0),
        segmentIndex: 0,
      );
      expect(d0.accepted, isTrue);
      expect(d0.deltaDistanceM, 0.0);
      expect(d0.isSegmentAnchor, isTrue);

      // Nhảy ~2 km trong 1 giây khi đổi segmentIndex = 1 -> phải chấp nhận ngay với delta = 0.0
      final DualTriggerDecision d1 = filter.evaluate(
        GpsSample(
          latitude: 21.0465,
          longitude: 105.8542,
          accuracy: 5.0,
          timestamp: t0.add(const Duration(seconds: 1)),
        ),
        segmentIndex: 1,
      );
      expect(d1.accepted, isTrue);
      expect(d1.deltaDistanceM, 0.0);
      expect(d1.isSegmentAnchor, isTrue);
      expect(filter.activeSegmentIndex, 1);
    });

    test('từ chối khi < 10s VÀ < 15m; chấp nhận khi >= 10s HOẶC >= 15m', () {
      final GpsDualTriggerFilter filter = GpsDualTriggerFilter(
        intervalSec: 10,
        distanceFilterM: 15.0,
      );

      const double baseLat = 21.028500;
      const double baseLng = 105.854200;
      filter.evaluate(
        GpsSample(latitude: baseLat, longitude: baseLng, accuracy: 5.0, timestamp: t0),
        segmentIndex: 0,
      );

      // ~11.1m sau 9 giây -> bị từ chối
      final double lat11m = baseLat + 0.0001;
      expect(GeoMath.haversineMeters(baseLat, baseLng, lat11m, baseLng), lessThan(15.0));
      final DualTriggerDecision rejected = filter.evaluate(
        GpsSample(
          latitude: lat11m,
          longitude: baseLng,
          accuracy: 5.0,
          timestamp: t0.add(const Duration(seconds: 9)),
        ),
        segmentIndex: 0,
      );
      expect(rejected.accepted, isFalse);
      expect(rejected.rejectionReason, 'below_dual_trigger_threshold');

      // Đứng yên (0m) nhưng đủ 10 giây -> chấp nhận theo ngưỡng thời gian
      final DualTriggerDecision acceptedByTime = filter.evaluate(
        GpsSample(
          latitude: baseLat,
          longitude: baseLng,
          accuracy: 5.0,
          timestamp: t0.add(const Duration(seconds: 10)),
        ),
        segmentIndex: 0,
      );
      expect(acceptedByTime.accepted, isTrue);
      expect(acceptedByTime.elapsedSec, 10);
      expect(acceptedByTime.deltaDistanceM, 0.0);

      // Sau 4 giây nhưng di chuyển >= 15m (~22.2m) -> chấp nhận theo ngưỡng khoảng cách
      final double lat22m = baseLat + 0.0002;
      final double expectedDist =
          GeoMath.haversineMeters(baseLat, baseLng, lat22m, baseLng);
      expect(expectedDist, greaterThanOrEqualTo(15.0));
      final DualTriggerDecision acceptedByDist = filter.evaluate(
        GpsSample(
          latitude: lat22m,
          longitude: baseLng,
          accuracy: 5.0,
          timestamp: t0.add(const Duration(seconds: 14)),
        ),
        segmentIndex: 0,
      );
      expect(acceptedByDist.accepted, isTrue);
      expect(acceptedByDist.elapsedSec, 4);
      expect(acceptedByDist.deltaDistanceM, closeTo(expectedDist, 0.001));
    });

    test('loại bỏ tọa độ NaN, Infinity, ngoài miền WGS84, accuracy âm và lệch thời gian âm', () {
      final GpsDualTriggerFilter filter = GpsDualTriggerFilter();

      expect(
        filter
            .evaluate(
              GpsSample(latitude: double.nan, longitude: 105.8, timestamp: t0),
              segmentIndex: 0,
            )
            .accepted,
        isFalse,
      );
      expect(
        filter
            .evaluate(
              GpsSample(latitude: 21.0, longitude: double.infinity, timestamp: t0),
              segmentIndex: 0,
            )
            .accepted,
        isFalse,
      );
      expect(
        filter
            .evaluate(
              GpsSample(latitude: 91.0, longitude: 105.8, timestamp: t0),
              segmentIndex: 0,
            )
            .accepted,
        isFalse,
      );
      expect(
        filter
            .evaluate(
              GpsSample(latitude: 21.0, longitude: -181.0, timestamp: t0),
              segmentIndex: 0,
            )
            .accepted,
        isFalse,
      );
      expect(
        filter
            .evaluate(
              GpsSample(
                latitude: 21.0,
                longitude: 105.8,
                accuracy: -1.0,
                timestamp: t0,
              ),
              segmentIndex: 0,
            )
            .accepted,
        isFalse,
      );
      expect(
        filter
            .evaluate(
              GpsSample(
                latitude: 21.0,
                longitude: 105.8,
                accuracy: double.nan,
                timestamp: t0,
              ),
              segmentIndex: 0,
            )
            .accepted,
        isFalse,
      );

      // Hợp lệ với speed âm (-1.0) và altitude NaN -> chuẩn hóa thành 0.0 và chấp nhận
      final DualTriggerDecision anchor = filter.evaluate(
        GpsSample(
          latitude: 21.0,
          longitude: 105.8,
          altitude: double.nan,
          accuracy: 6.0,
          speed: -1.0,
          timestamp: t0,
        ),
        segmentIndex: 0,
      );
      expect(anchor.accepted, isTrue);
      expect(filter.lastAcceptedSample?.altitude, 0.0);
      expect(filter.lastAcceptedSample?.speed, 0.0);

      // Lệch thời gian âm (timestamp cũ hơn điểm neo) -> bị từ chối
      final DualTriggerDecision stale = filter.evaluate(
        GpsSample(
          latitude: 21.01,
          longitude: 105.81,
          accuracy: 5.0,
          timestamp: t0.subtract(const Duration(seconds: 5)),
        ),
        segmentIndex: 0,
      );
      expect(stale.accepted, isFalse);
      expect(stale.rejectionReason, 'negative_time_skew');

      // Lệch thời gian âm dưới 1 giây (-500ms) dù nhảy >= 15m -> vẫn phải từ chối
      final DualTriggerDecision subSecondStale = filter.evaluate(
        GpsSample(
          latitude: 21.05,
          longitude: 105.85,
          accuracy: 5.0,
          timestamp: t0.subtract(const Duration(milliseconds: 500)),
        ),
        segmentIndex: 0,
      );
      expect(subSecondStale.accepted, isFalse);
      expect(subSecondStale.rejectionReason, 'negative_time_skew');
      expect(filter.lastAcceptedSample?.timestamp, t0);
    });

    test('hỗ trợ updateThresholds và seedLastAccepted từ DB khi khôi phục cùng segment', () {
      final GpsDualTriggerFilter filter = GpsDualTriggerFilter();
      filter.seedLastAccepted(
        GpsSample(latitude: 21.0, longitude: 105.8, accuracy: 4.0, timestamp: t0),
        segmentIndex: 2,
      );
      filter.updateThresholds(intervalSec: 20, distanceFilterM: 30.0);

      // Sau 15 giây (< 20s) và < 30m -> từ chối
      final DualTriggerDecision underNewThreshold = filter.evaluate(
        GpsSample(
          latitude: 21.0001,
          longitude: 105.8,
          accuracy: 4.0,
          timestamp: t0.add(const Duration(seconds: 15)),
        ),
        segmentIndex: 2,
      );
      expect(underNewThreshold.accepted, isFalse);

      // Sau 20 giây -> chấp nhận
      final DualTriggerDecision atNewThreshold = filter.evaluate(
        GpsSample(
          latitude: 21.0001,
          longitude: 105.8,
          accuracy: 4.0,
          timestamp: t0.add(const Duration(seconds: 20)),
        ),
        segmentIndex: 2,
      );
      expect(atNewThreshold.accepted, isTrue);
    });
  });
}
