import '../entities/gps_point_entity.dart';
import '../entities/patrol_session_entity.dart';

/// Trạng thái quyền vị trí & dịch vụ GPS của thiết bị (Pure Dart).
enum LocationPermissionState {
  grantedAlways,
  grantedWhileInUse,
  denied,
  deniedForever,
  serviceDisabled,
}

/// Cổng giao tiếp tách biệt dịch vụ định vị chạy ngầm (`flutter_foreground_task` & `geolocator`)
/// khỏi tầng Domain nghiệp vụ (Pure Dart).
abstract interface class IPatrolTrackingGateway {
  Future<LocationPermissionState> ensureTrackingPermissions();
  Future<bool> isServiceRunning();

  Future<void> startTracking(PatrolSessionEntity session);
  Future<void> pauseTracking(PatrolSessionEntity session);
  Future<void> resumeTracking(PatrolSessionEntity session);
  Future<void> stopTracking();

  Future<void> updateThresholds({
    required int gpsIntervalSec,
    required double gpsDistanceFilterM,
  });

  Future<void> saveTrackingRunAnchor({
    required DateTime runStartedAtUtc,
    required int baseActiveDurationSec,
  });

  Future<({DateTime? runStartedAtUtc, int baseActiveDurationSec})>
      readTrackingRunAnchor();

  Future<void> clearTrackingRunAnchor();

  Stream<LivePatrolTelemetry> watchTelemetry();
}
