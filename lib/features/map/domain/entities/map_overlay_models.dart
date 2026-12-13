/// Điểm tọa độ lộ trình GPS thực tế hiển thị trên bản đồ.
class MapTrackPoint {
  const MapTrackPoint({
    required this.latitude,
    required this.longitude,
    required this.segmentIndex,
    required this.sequenceNo,
    this.timestamp,
    this.accuracyMeters,
  });

  final double latitude;
  final double longitude;
  final int segmentIndex;
  final int sequenceNo;
  final DateTime? timestamp;
  final double? accuracyMeters;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is MapTrackPoint &&
            other.latitude == latitude &&
            other.longitude == longitude &&
            other.segmentIndex == segmentIndex &&
            other.sequenceNo == sequenceNo &&
            other.timestamp == timestamp &&
            other.accuracyMeters == accuracyMeters);
  }

  @override
  int get hashCode => Object.hash(
        latitude,
        longitude,
        segmentIndex,
        sequenceNo,
        timestamp,
        accuracyMeters,
      );
}

/// Điểm ghim vị trí ảnh chụp hiện trường trên bản đồ.
class MapPhotoPin {
  const MapPhotoPin({
    required this.id,
    required this.latitude,
    required this.longitude,
    this.capturedAt,
    this.note,
    this.localFilePath,
    this.syncStatus,
  });

  final String id;
  final double latitude;
  final double longitude;
  final DateTime? capturedAt;
  final String? note;
  final String? localFilePath;
  final String? syncStatus;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is MapPhotoPin &&
            other.id == id &&
            other.latitude == latitude &&
            other.longitude == longitude &&
            other.capturedAt == capturedAt &&
            other.note == note &&
            other.localFilePath == localFilePath &&
            other.syncStatus == syncStatus);
  }

  @override
  int get hashCode => Object.hash(
        id,
        latitude,
        longitude,
        capturedAt,
        note,
        localFilePath,
        syncStatus,
      );
}

/// Khung giới hạn tọa độ địa lý WGS84.
class MapBounds {
  const MapBounds({
    required this.minLat,
    required this.maxLat,
    required this.minLng,
    required this.maxLng,
  });

  final double minLat;
  final double maxLat;
  final double minLng;
  final double maxLng;

  bool get isSinglePoint =>
      (maxLat - minLat).abs() < 1e-6 && (maxLng - minLng).abs() < 1e-6;

  double get centerLat => (minLat + maxLat) / 2.0;

  double get centerLng => (minLng + maxLng) / 2.0;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is MapBounds &&
            other.minLat == minLat &&
            other.maxLat == maxLat &&
            other.minLng == minLng &&
            other.maxLng == maxLng);
  }

  @override
  int get hashCode => Object.hash(minLat, maxLat, minLng, maxLng);
}

/// Đích camera an toàn cho bản đồ (tránh crash khi bbox suy biến 0-diện-tích).
sealed class MapCameraTarget {
  const MapCameraTarget();

  const factory MapCameraTarget.center({
    required double latitude,
    required double longitude,
    required double zoom,
  }) = MapCameraCenterTarget;

  const factory MapCameraTarget.bounds({
    required MapBounds bounds,
    required double minZoom,
    required double maxZoom,
  }) = MapCameraBoundsTarget;
}

class MapCameraCenterTarget extends MapCameraTarget {
  const MapCameraCenterTarget({
    required this.latitude,
    required this.longitude,
    required this.zoom,
  });

  final double latitude;
  final double longitude;
  final double zoom;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is MapCameraCenterTarget &&
            other.latitude == latitude &&
            other.longitude == longitude &&
            other.zoom == zoom);
  }

  @override
  int get hashCode => Object.hash(latitude, longitude, zoom);
}

class MapCameraBoundsTarget extends MapCameraTarget {
  const MapCameraBoundsTarget({
    required this.bounds,
    required this.minZoom,
    required this.maxZoom,
  });

  final MapBounds bounds;
  final double minZoom;
  final double maxZoom;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is MapCameraBoundsTarget &&
            other.bounds == bounds &&
            other.minZoom == minZoom &&
            other.maxZoom == maxZoom);
  }

  @override
  int get hashCode => Object.hash(bounds, minZoom, maxZoom);
}
