/// Tọa độ điểm địa lý WGS84 thuần Dart.
class LatLngPoint {
  const LatLngPoint({
    required this.latitude,
    required this.longitude,
    this.altitude,
  });

  final double latitude;
  final double longitude;
  final double? altitude;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is LatLngPoint &&
            other.latitude == latitude &&
            other.longitude == longitude &&
            other.altitude == altitude);
  }

  @override
  int get hashCode => Object.hash(latitude, longitude, altitude);

  @override
  String toString() =>
      'LatLngPoint(latitude: $latitude, longitude: $longitude, altitude: $altitude)';
}
