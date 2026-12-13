/// Trạng thái vùng hiển thị và tương tác trên bản đồ tuần tra.
class MapViewportState {
  const MapViewportState({
    this.centerLat = 21.028511,
    this.centerLng = 105.804817,
    this.zoom = 13.0,
    this.followCurrentLocation = true,
    this.showLegend = true,
    this.selectedWaypointId,
    this.selectedPhotoPinId,
  });

  final double centerLat;
  final double centerLng;
  final double zoom;
  final bool followCurrentLocation;
  final bool showLegend;
  final String? selectedWaypointId;
  final String? selectedPhotoPinId;

  MapViewportState copyWith({
    double? centerLat,
    double? centerLng,
    double? zoom,
    bool? followCurrentLocation,
    bool? showLegend,
    String? selectedWaypointId,
    bool clearSelectedWaypoint = false,
    String? selectedPhotoPinId,
    bool clearSelectedPhotoPin = false,
  }) {
    return MapViewportState(
      centerLat: centerLat ?? this.centerLat,
      centerLng: centerLng ?? this.centerLng,
      zoom: zoom ?? this.zoom,
      followCurrentLocation:
          followCurrentLocation ?? this.followCurrentLocation,
      showLegend: showLegend ?? this.showLegend,
      selectedWaypointId: clearSelectedWaypoint
          ? null
          : (selectedWaypointId ?? this.selectedWaypointId),
      selectedPhotoPinId: clearSelectedPhotoPin
          ? null
          : (selectedPhotoPinId ?? this.selectedPhotoPinId),
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is MapViewportState &&
            other.centerLat == centerLat &&
            other.centerLng == centerLng &&
            other.zoom == zoom &&
            other.followCurrentLocation == followCurrentLocation &&
            other.showLegend == showLegend &&
            other.selectedWaypointId == selectedWaypointId &&
            other.selectedPhotoPinId == selectedPhotoPinId);
  }

  @override
  int get hashCode => Object.hash(
        centerLat,
        centerLng,
        zoom,
        followCurrentLocation,
        showLegend,
        selectedWaypointId,
        selectedPhotoPinId,
      );
}
