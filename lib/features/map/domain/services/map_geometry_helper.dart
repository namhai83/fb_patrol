import 'dart:math' as math;

import '../../../../core/utils/geo_math.dart';
import '../../../route_reference/domain/entities/lat_lng_point.dart';
import '../../../route_reference/domain/entities/reference_route_entity.dart';
import '../../../route_reference/domain/entities/reference_waypoint_entity.dart';
import '../entities/map_overlay_models.dart';

/// Tính toán hình học thuần Dart cho bản đồ: tách đoạn lộ trình GPS và căn khung camera an toàn.
abstract final class MapGeometryHelper {
  static const double defaultCenterLat = 21.028511;
  static const double defaultCenterLng = 105.804817;
  static const double defaultZoom = 13.0;
  static const double singlePointZoom = 16.0;
  static const double minFitZoom = 3.0;
  static const double maxFitZoom = 17.5;
  static const double minAxisSpanDeg = 0.001;

  /// Nhóm các điểm GPS hợp lệ theo `segmentIndex` (tăng dần `sequenceNo`),
  /// không nối thẳng qua khoảng tạm dừng khi `segmentIndex` thay đổi.
  static List<List<MapTrackPoint>> splitTrackBySegment(
    List<MapTrackPoint> points,
  ) {
    final List<MapTrackPoint> validSorted = points
        .where((MapTrackPoint p) => GeoMath.isValidWgs84(p.latitude, p.longitude))
        .toList()
      ..sort(
        (MapTrackPoint a, MapTrackPoint b) =>
            a.sequenceNo.compareTo(b.sequenceNo),
      );

    if (validSorted.isEmpty) {
      return const <List<MapTrackPoint>>[];
    }

    final List<List<MapTrackPoint>> segments = <List<MapTrackPoint>>[];
    List<MapTrackPoint> currentSegment = <MapTrackPoint>[validSorted.first];
    int currentSegmentIndex = validSorted.first.segmentIndex;

    for (int i = 1; i < validSorted.length; i++) {
      final MapTrackPoint pt = validSorted[i];
      if (pt.segmentIndex != currentSegmentIndex) {
        segments.add(currentSegment);
        currentSegment = <MapTrackPoint>[pt];
        currentSegmentIndex = pt.segmentIndex;
      } else {
        currentSegment.add(pt);
      }
    }
    segments.add(currentSegment);

    return segments;
  }

  /// Làm mượt nhẹ đoạn lộ trình bằng 2 bước Chaikin chỉ phục vụ hiển thị Polyline
  /// (giữ nguyên điểm đầu/cuối và không làm thay đổi dữ liệu gốc trong SQLite).
  static List<LatLngPoint> smoothSegmentForDisplay(
    List<MapTrackPoint> segment,
  ) {
    if (segment.isEmpty) return const <LatLngPoint>[];
    final List<LatLngPoint> base = segment
        .map(
          (MapTrackPoint p) =>
              LatLngPoint(latitude: p.latitude, longitude: p.longitude),
        )
        .toList(growable: false);
    if (base.length < 3) {
      return base;
    }

    List<LatLngPoint> current = base;
    for (int pass = 0; pass < 2; pass++) {
      final List<LatLngPoint> next = <LatLngPoint>[current.first];
      for (int i = 0; i < current.length - 1; i++) {
        final LatLngPoint p0 = current[i];
        final LatLngPoint p1 = current[i + 1];
        next.add(
          LatLngPoint(
            latitude: 0.75 * p0.latitude + 0.25 * p1.latitude,
            longitude: 0.75 * p0.longitude + 0.25 * p1.longitude,
          ),
        );
        next.add(
          LatLngPoint(
            latitude: 0.25 * p0.latitude + 0.75 * p1.latitude,
            longitude: 0.25 * p0.longitude + 0.75 * p1.longitude,
          ),
        );
      }
      next.add(current.last);
      current = next;
    }
    return current;
  }

  /// Tính đích camera khởi tạo an toàn cho 0 điểm, 1 điểm, điểm trùng nhau hoặc đa điểm thẳng hàng.
  static MapCameraTarget computeInitialCameraTarget({
    ReferenceRouteEntity? referenceRoute,
    List<ReferenceWaypointEntity> waypoints =
        const <ReferenceWaypointEntity>[],
    List<MapTrackPoint> trackPoints = const <MapTrackPoint>[],
    List<MapPhotoPin> photoPins = const <MapPhotoPin>[],
    LatLngPoint? currentLocation,
  }) {
    final List<({double lat, double lng})> points =
        <({double lat, double lng})>[];

    if (referenceRoute != null) {
      for (final List<LatLngPoint> branch in referenceRoute.polylines) {
        for (final LatLngPoint pt in branch) {
          if (GeoMath.isValidWgs84(pt.latitude, pt.longitude)) {
            points.add((lat: pt.latitude, lng: pt.longitude));
          }
        }
      }
      if (referenceRoute.polylines.isEmpty &&
          GeoMath.isValidWgs84(
            referenceRoute.minLat,
            referenceRoute.minLng,
          ) &&
          GeoMath.isValidWgs84(
            referenceRoute.maxLat,
            referenceRoute.maxLng,
          )) {
        points.add((lat: referenceRoute.minLat, lng: referenceRoute.minLng));
        points.add((lat: referenceRoute.maxLat, lng: referenceRoute.maxLng));
      }
    }

    for (final ReferenceWaypointEntity wp in waypoints) {
      if (GeoMath.isValidWgs84(wp.latitude, wp.longitude)) {
        points.add((lat: wp.latitude, lng: wp.longitude));
      }
    }

    for (final MapTrackPoint tp in trackPoints) {
      if (GeoMath.isValidWgs84(tp.latitude, tp.longitude)) {
        points.add((lat: tp.latitude, lng: tp.longitude));
      }
    }

    for (final MapPhotoPin pin in photoPins) {
      if (GeoMath.isValidWgs84(pin.latitude, pin.longitude)) {
        points.add((lat: pin.latitude, lng: pin.longitude));
      }
    }

    if (currentLocation != null &&
        GeoMath.isValidWgs84(
          currentLocation.latitude,
          currentLocation.longitude,
        )) {
      points.add((
        lat: currentLocation.latitude,
        lng: currentLocation.longitude,
      ));
    }

    if (points.isEmpty) {
      return const MapCameraTarget.center(
        latitude: defaultCenterLat,
        longitude: defaultCenterLng,
        zoom: defaultZoom,
      );
    }

    double minLat = double.infinity;
    double maxLat = -double.infinity;
    double minLng = double.infinity;
    double maxLng = -double.infinity;

    for (final ({double lat, double lng}) pt in points) {
      minLat = math.min(minLat, pt.lat);
      maxLat = math.max(maxLat, pt.lat);
      minLng = math.min(minLng, pt.lng);
      maxLng = math.max(maxLng, pt.lng);
    }

    final MapBounds rawBounds = MapBounds(
      minLat: minLat,
      maxLat: maxLat,
      minLng: minLng,
      maxLng: maxLng,
    );

    if (rawBounds.isSinglePoint) {
      return MapCameraTarget.center(
        latitude: rawBounds.centerLat,
        longitude: rawBounds.centerLng,
        zoom: singlePointZoom,
      );
    }

    final double latSpan = maxLat - minLat;
    final double lngSpan = maxLng - minLng;
    final double halfPad = minAxisSpanDeg / 2.0;

    double paddedMinLat = minLat;
    double paddedMaxLat = maxLat;
    if (latSpan < minAxisSpanDeg) {
      paddedMinLat = math.max(-85.0, rawBounds.centerLat - halfPad);
      paddedMaxLat = math.min(85.0, rawBounds.centerLat + halfPad);
    }

    double paddedMinLng = minLng;
    double paddedMaxLng = maxLng;
    if (lngSpan < minAxisSpanDeg) {
      paddedMinLng = math.max(-180.0, rawBounds.centerLng - halfPad);
      paddedMaxLng = math.min(180.0, rawBounds.centerLng + halfPad);
    }

    return MapCameraTarget.bounds(
      bounds: MapBounds(
        minLat: paddedMinLat,
        maxLat: paddedMaxLat,
        minLng: paddedMinLng,
        maxLng: paddedMaxLng,
      ),
      minZoom: minFitZoom,
      maxZoom: maxFitZoom,
    );
  }

  /// Tính đích camera khi bấm nút "Về vị trí hiện tại".
  static MapCameraTarget computeRecenterTarget({
    ReferenceRouteEntity? referenceRoute,
    List<ReferenceWaypointEntity> waypoints =
        const <ReferenceWaypointEntity>[],
    List<MapTrackPoint> trackPoints = const <MapTrackPoint>[],
    List<MapPhotoPin> photoPins = const <MapPhotoPin>[],
    LatLngPoint? currentLocation,
  }) {
    if (currentLocation != null &&
        GeoMath.isValidWgs84(
          currentLocation.latitude,
          currentLocation.longitude,
        )) {
      return MapCameraTarget.center(
        latitude: currentLocation.latitude,
        longitude: currentLocation.longitude,
        zoom: singlePointZoom,
      );
    }

    return computeInitialCameraTarget(
      referenceRoute: referenceRoute,
      waypoints: waypoints,
      trackPoints: trackPoints,
      photoPins: photoPins,
      currentLocation: currentLocation,
    );
  }
}
