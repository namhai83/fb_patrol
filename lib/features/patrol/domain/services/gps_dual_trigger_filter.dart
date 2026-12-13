import 'package:fiber_patrol/core/constants/tracking_defaults.dart';
import 'package:fiber_patrol/core/utils/geo_math.dart';

import '../entities/gps_point_entity.dart';

/// Bộ lọc kép Dual-Trigger OR thuần Dart:
/// Chấp nhận điểm GPS khi `(Δt >= intervalSec) || (haversineDistanceM >= distanceFilterM)`.
///
/// - Điểm hợp lệ đầu tiên của phiên hoặc ngay sau khi đổi `segmentIndex` (Tiếp tục / Recovery)
///   luôn được chấp nhận ngay lập tức với `deltaDistanceM = 0.0` để neo đoạn mới.
/// - Loại bỏ tọa độ ngoài miền WGS84, `NaN`/`Infinity`, `accuracy < 0` hoặc lệch thời gian âm.
class GpsDualTriggerFilter {
  GpsDualTriggerFilter({
    int intervalSec = TrackingDefaults.gpsIntervalSec,
    double distanceFilterM = TrackingDefaults.gpsDistanceFilterM,
  })  : _intervalSec = intervalSec > 0 ? intervalSec : TrackingDefaults.gpsIntervalSec,
        _distanceFilterM =
            (distanceFilterM.isFinite && distanceFilterM >= 0.0)
                ? distanceFilterM
                : TrackingDefaults.gpsDistanceFilterM;

  int _intervalSec;
  double _distanceFilterM;
  int? _activeSegmentIndex;
  GpsSample? _lastAcceptedSample;

  int get intervalSec => _intervalSec;
  double get distanceFilterM => _distanceFilterM;
  int? get activeSegmentIndex => _activeSegmentIndex;
  GpsSample? get lastAcceptedSample => _lastAcceptedSample;

  void updateThresholds({
    int? intervalSec,
    double? distanceFilterM,
  }) {
    if (intervalSec != null && intervalSec > 0) {
      _intervalSec = intervalSec;
    }
    if (distanceFilterM != null &&
        distanceFilterM.isFinite &&
        distanceFilterM >= 0.0) {
      _distanceFilterM = distanceFilterM;
    }
  }

  void resetForNewSegment([int? nextSegmentIndex]) {
    _lastAcceptedSample = null;
    _activeSegmentIndex = nextSegmentIndex;
  }

  void seedLastAccepted(GpsSample sample, {required int segmentIndex}) {
    if (!GeoMath.isValidWgs84(sample.latitude, sample.longitude)) {
      return;
    }
    if (!sample.accuracy.isFinite || sample.accuracy < 0.0) {
      return;
    }
    _activeSegmentIndex = segmentIndex;
    _lastAcceptedSample = sample.sanitized();
  }

  DualTriggerDecision evaluate(
    GpsSample sample, {
    required int segmentIndex,
  }) {
    if (!GeoMath.isValidWgs84(sample.latitude, sample.longitude)) {
      return const DualTriggerDecision(
        accepted: false,
        rejectionReason: 'invalid_wgs84',
      );
    }
    if (!sample.accuracy.isFinite || sample.accuracy < 0.0) {
      return const DualTriggerDecision(
        accepted: false,
        rejectionReason: 'invalid_accuracy',
      );
    }

    final GpsSample cleanSample = sample.sanitized();
    final GpsSample? previous = _lastAcceptedSample;

    // Điểm đầu tiên của phiên hoặc điểm đầu tiên của một segment mới sau Tạm dừng / Crash Recovery
    if (previous == null || _activeSegmentIndex != segmentIndex) {
      _activeSegmentIndex = segmentIndex;
      _lastAcceptedSample = cleanSample;
      return const DualTriggerDecision(
        accepted: true,
        deltaDistanceM: 0.0,
        elapsedSec: 0,
        isSegmentAnchor: true,
      );
    }

    final Duration delta = cleanSample.timestamp.difference(previous.timestamp);
    if (delta.isNegative) {
      return DualTriggerDecision(
        accepted: false,
        elapsedSec: delta.inSeconds,
        rejectionReason: 'negative_time_skew',
      );
    }

    final int elapsedSec = delta.inSeconds;

    final double distanceM = GeoMath.haversineMeters(
      previous.latitude,
      previous.longitude,
      cleanSample.latitude,
      cleanSample.longitude,
    );

    if (elapsedSec >= _intervalSec || distanceM >= _distanceFilterM) {
      _lastAcceptedSample = cleanSample;
      return DualTriggerDecision(
        accepted: true,
        deltaDistanceM: distanceM,
        elapsedSec: elapsedSec,
      );
    }

    return DualTriggerDecision(
      accepted: false,
      deltaDistanceM: distanceM,
      elapsedSec: elapsedSec,
      rejectionReason: 'below_dual_trigger_threshold',
    );
  }
}
