/// Phân loại điểm mốc trên tuyến cáp quang tham chiếu.
enum WaypointType {
  pole('pole'),
  spliceClosure('splice_closure'),
  station('station'),
  waypoint('waypoint');

  const WaypointType(this.storageValue);

  final String storageValue;

  static WaypointType fromStorageValue(String value) {
    switch (value) {
      case 'pole':
        return WaypointType.pole;
      case 'splice_closure':
        return WaypointType.spliceClosure;
      case 'station':
        return WaypointType.station;
      case 'waypoint':
      default:
        return WaypointType.waypoint;
    }
  }
}

/// Dữ liệu điểm mốc đã phân tích từ tệp tuyến cáp trước khi lưu SQLite.
class ParsedWaypointData {
  const ParsedWaypointData({
    required this.sequenceNo,
    required this.waypointType,
    required this.latitude,
    required this.longitude,
    this.name,
    this.note,
    this.altitude,
  });

  final int sequenceNo;
  final String? name;
  final WaypointType waypointType;
  final String? note;
  final double latitude;
  final double longitude;
  final double? altitude;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ParsedWaypointData &&
            other.sequenceNo == sequenceNo &&
            other.name == name &&
            other.waypointType == waypointType &&
            other.note == note &&
            other.latitude == latitude &&
            other.longitude == longitude &&
            other.altitude == altitude);
  }

  @override
  int get hashCode => Object.hash(
        sequenceNo,
        name,
        waypointType,
        note,
        latitude,
        longitude,
        altitude,
      );
}

/// Thực thể điểm mốc tuyến cáp tham chiếu đã lưu trong SQLite.
class ReferenceWaypointEntity {
  const ReferenceWaypointEntity({
    required this.id,
    required this.routeId,
    required this.sequenceNo,
    required this.waypointType,
    required this.latitude,
    required this.longitude,
    this.name,
    this.note,
    this.altitude,
  });

  final String id;
  final String routeId;
  final int sequenceNo;
  final String? name;
  final WaypointType waypointType;
  final String? note;
  final double latitude;
  final double longitude;
  final double? altitude;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ReferenceWaypointEntity &&
            other.id == id &&
            other.routeId == routeId &&
            other.sequenceNo == sequenceNo &&
            other.name == name &&
            other.waypointType == waypointType &&
            other.note == note &&
            other.latitude == latitude &&
            other.longitude == longitude &&
            other.altitude == altitude);
  }

  @override
  int get hashCode => Object.hash(
        id,
        routeId,
        sequenceNo,
        name,
        waypointType,
        note,
        latitude,
        longitude,
        altitude,
      );
}
