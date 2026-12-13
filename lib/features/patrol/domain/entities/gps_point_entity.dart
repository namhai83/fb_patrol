export 'package:fiber_patrol/core/sync/domain/entities/sync_models.dart'
    show GpsPointEntity;

/// Mẫu tọa độ GPS thô từ thiết bị trước khi qua bộ lọc Dual-Trigger (Pure Dart).
class GpsSample {
  const GpsSample({
    required this.latitude,
    required this.longitude,
    this.altitude = 0.0,
    this.accuracy = 0.0,
    this.speed = 0.0,
    required this.timestamp,
  });

  final double latitude;
  final double longitude;
  final double altitude;
  final double accuracy;
  final double speed;
  final DateTime timestamp;

  /// Chuẩn hóa các giá trị số không hợp lệ cho `altitude` và `speed` theo ràng buộc SQLite.
  GpsSample sanitized() {
    final double safeAltitude = altitude.isFinite ? altitude : 0.0;
    final double safeSpeed = (!speed.isFinite || speed < 0.0) ? 0.0 : speed;
    return GpsSample(
      latitude: latitude,
      longitude: longitude,
      altitude: safeAltitude,
      accuracy: accuracy,
      speed: safeSpeed,
      timestamp: timestamp.toUtc(),
    );
  }
}

/// Kết quả đánh giá mẫu GPS của `GpsDualTriggerFilter` (Pure Dart).
class DualTriggerDecision {
  const DualTriggerDecision({
    required this.accepted,
    this.deltaDistanceM = 0.0,
    this.elapsedSec = 0,
    this.isSegmentAnchor = false,
    this.rejectionReason,
  });

  final bool accepted;
  final double deltaDistanceM;
  final int elapsedSec;
  final bool isSegmentAnchor;
  final String? rejectionReason;
}

/// Dữ liệu telemetry thời gian thực phát từ Background Isolate về UI Isolate (Pure Dart).
class LivePatrolTelemetry {
  const LivePatrolTelemetry({
    required this.patrolId,
    required this.status,
    required this.segmentIndex,
    required this.sequenceNo,
    required this.totalDistanceM,
    required this.activeDurationSec,
    required this.latitude,
    required this.longitude,
    required this.accuracy,
    required this.speed,
    required this.timestamp,
  });

  final String patrolId;
  final String status;
  final int segmentIndex;
  final int sequenceNo;
  final double totalDistanceM;
  final int activeDurationSec;
  final double latitude;
  final double longitude;
  final double accuracy;
  final double speed;
  final DateTime timestamp;

  Map<String, Object?> toJsonMap() {
    return <String, Object?>{
      'type': 'telemetry',
      'patrolId': patrolId,
      'status': status,
      'segmentIndex': segmentIndex,
      'sequenceNo': sequenceNo,
      'totalDistanceM': totalDistanceM,
      'activeDurationSec': activeDurationSec,
      'latitude': latitude,
      'longitude': longitude,
      'accuracy': accuracy,
      'speed': speed,
      'timestamp': timestamp.toUtc().toIso8601String(),
    };
  }

  static LivePatrolTelemetry? tryFromJsonMap(Object? raw) {
    if (raw is! Map<Object?, Object?>) return null;
    if (raw['type'] != 'telemetry') return null;
    final String? patrolId = raw['patrolId'] as String?;
    final String? status = raw['status'] as String?;
    final num? segmentIndex = raw['segmentIndex'] as num?;
    final num? sequenceNo = raw['sequenceNo'] as num?;
    final num? totalDistanceM = raw['totalDistanceM'] as num?;
    final num? activeDurationSec = raw['activeDurationSec'] as num?;
    final num? latitude = raw['latitude'] as num?;
    final num? longitude = raw['longitude'] as num?;
    final num? accuracy = raw['accuracy'] as num?;
    final num? speed = raw['speed'] as num?;
    final String? timestampRaw = raw['timestamp'] as String?;
    if (patrolId == null ||
        status == null ||
        segmentIndex == null ||
        sequenceNo == null ||
        totalDistanceM == null ||
        activeDurationSec == null ||
        latitude == null ||
        longitude == null ||
        accuracy == null ||
        speed == null ||
        timestampRaw == null) {
      return null;
    }
    final DateTime? parsedTs = DateTime.tryParse(timestampRaw);
    if (parsedTs == null) return null;
    return LivePatrolTelemetry(
      patrolId: patrolId,
      status: status,
      segmentIndex: segmentIndex.toInt(),
      sequenceNo: sequenceNo.toInt(),
      totalDistanceM: totalDistanceM.toDouble(),
      activeDurationSec: activeDurationSec.toInt(),
      latitude: latitude.toDouble(),
      longitude: longitude.toDouble(),
      accuracy: accuracy.toDouble(),
      speed: speed.toDouble(),
      timestamp: parsedTs.toUtc(),
    );
  }
}
