import 'package:fiber_patrol/core/constants/tracking_defaults.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../../domain/entities/gps_point_entity.dart';
import '../../domain/services/i_patrol_tracking_gateway.dart';

/// Cổng trừu tượng hóa dịch vụ định vị OS (`geolocator`) để hỗ trợ kiểm thử không cần plugin.
abstract interface class ILocationGateway {
  Future<LocationPermissionState> ensureLocationPermissions();
  Stream<GpsSample> watchPositions();
  Future<GpsSample?> getLastKnownSample();
}

/// Triển khai mặc định dùng `geolocator` với `distanceFilter: 0` ở cấp OS
/// để `GpsDualTriggerFilter` (`10s || 15m`) xử lý chính xác cả điểm đứng yên.
class GeolocatorLocationGateway implements ILocationGateway {
  const GeolocatorLocationGateway();

  static LocationSettings buildPlatformLocationSettings({
    TargetPlatform? platformOverride,
  }) {
    final TargetPlatform platform = platformOverride ?? defaultTargetPlatform;
    if (platform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: TrackingDefaults.gpsStreamDistanceFilterM,
        intervalDuration: const Duration(
          seconds: TrackingDefaults.androidLocationIntervalSec,
        ),
        forceLocationManager: false,
        // Foreground service & notification do flutter_foreground_task đảm nhiệm.
        foregroundNotificationConfig: null,
      );
    }
    if (platform == TargetPlatform.iOS || platform == TargetPlatform.macOS) {
      return AppleSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        activityType: ActivityType.automotiveNavigation,
        distanceFilter: TrackingDefaults.gpsStreamDistanceFilterM,
        pauseLocationUpdatesAutomatically: false,
        allowBackgroundLocationUpdates: true,
        showBackgroundLocationIndicator: true,
      );
    }
    return const LocationSettings(
      accuracy: LocationAccuracy.best,
      distanceFilter: TrackingDefaults.gpsStreamDistanceFilterM,
    );
  }

  static GpsSample mapPosition(Position position, {DateTime? fallbackUtc}) {
    final DateTime ts = position.timestamp.toUtc();
    return GpsSample(
      latitude: position.latitude,
      longitude: position.longitude,
      altitude: position.altitude,
      accuracy: position.accuracy,
      speed: position.speed,
      timestamp: ts,
    );
  }

  @override
  Future<LocationPermissionState> ensureLocationPermissions() async {
    final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return LocationPermissionState.serviceDisabled;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    switch (permission) {
      case LocationPermission.always:
        return LocationPermissionState.grantedAlways;
      case LocationPermission.whileInUse:
        return LocationPermissionState.grantedWhileInUse;
      case LocationPermission.deniedForever:
        return LocationPermissionState.deniedForever;
      case LocationPermission.denied:
      case LocationPermission.unableToDetermine:
        return LocationPermissionState.denied;
    }
  }

  @override
  Stream<GpsSample> watchPositions() {
    final LocationSettings settings = buildPlatformLocationSettings();
    return Geolocator.getPositionStream(locationSettings: settings)
        .map(mapPosition);
  }

  @override
  Future<GpsSample?> getLastKnownSample() async {
    final Position? last = await Geolocator.getLastKnownPosition();
    return last == null ? null : mapPosition(last);
  }
}
