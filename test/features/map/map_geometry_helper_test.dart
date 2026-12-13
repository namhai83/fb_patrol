import 'package:fiber_patrol/features/map/domain/entities/map_overlay_models.dart';
import 'package:fiber_patrol/features/map/domain/services/map_geometry_helper.dart';
import 'package:fiber_patrol/features/route_reference/domain/entities/lat_lng_point.dart';
import 'package:fiber_patrol/features/route_reference/domain/entities/reference_route_entity.dart';
import 'package:fiber_patrol/features/route_reference/domain/entities/reference_waypoint_entity.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MapGeometryHelper', () {
    test('splitTrackBySegment nhóm theo segmentIndex, sắp xếp sequenceNo và bỏ tọa độ lỗi', () {
      final List<MapTrackPoint> points = <MapTrackPoint>[
        const MapTrackPoint(
          latitude: 21.020,
          longitude: 105.820,
          segmentIndex: 1,
          sequenceNo: 4,
        ),
        const MapTrackPoint(
          latitude: 21.001,
          longitude: 105.801,
          segmentIndex: 0,
          sequenceNo: 2,
        ),
        const MapTrackPoint(
          latitude: double.nan,
          longitude: 105.805,
          segmentIndex: 0,
          sequenceNo: 3,
        ),
        const MapTrackPoint(
          latitude: 21.000,
          longitude: 105.800,
          segmentIndex: 0,
          sequenceNo: 1,
        ),
        const MapTrackPoint(
          latitude: 95.0,
          longitude: 105.810,
          segmentIndex: 1,
          sequenceNo: 5,
        ),
        const MapTrackPoint(
          latitude: 21.025,
          longitude: 105.825,
          segmentIndex: 1,
          sequenceNo: 6,
        ),
      ];

      final List<List<MapTrackPoint>> segments =
          MapGeometryHelper.splitTrackBySegment(points);

      expect(segments.length, 2);
      expect(segments[0].map((MapTrackPoint p) => p.sequenceNo).toList(), <int>[1, 2]);
      expect(segments[1].map((MapTrackPoint p) => p.sequenceNo).toList(), <int>[4, 6]);
    });

    test('computeInitialCameraTarget xử lý 0 điểm, 1 điểm, điểm trùng nhau và điểm thẳng hàng', () {
      // 0 điểm -> tâm Việt Nam mặc định với zoom hữu hạn
      final MapCameraTarget emptyTarget =
          MapGeometryHelper.computeInitialCameraTarget();
      expect(emptyTarget, isA<MapCameraCenterTarget>());
      final MapCameraCenterTarget emptyCenter =
          emptyTarget as MapCameraCenterTarget;
      expect(emptyCenter.latitude, MapGeometryHelper.defaultCenterLat);
      expect(emptyCenter.longitude, MapGeometryHelper.defaultCenterLng);
      expect(emptyCenter.zoom.isFinite, isTrue);

      // 1 điểm -> center bypass (không dùng CameraFit.bounds)
      final MapCameraTarget singleTarget =
          MapGeometryHelper.computeInitialCameraTarget(
        waypoints: const <ReferenceWaypointEntity>[
          ReferenceWaypointEntity(
            id: 'w1',
            routeId: 'r1',
            sequenceNo: 0,
            waypointType: WaypointType.pole,
            latitude: 16.0544,
            longitude: 108.2022,
          ),
        ],
      );
      expect(singleTarget, isA<MapCameraCenterTarget>());
      final MapCameraCenterTarget singleCenter =
          singleTarget as MapCameraCenterTarget;
      expect(singleCenter.latitude, 16.0544);
      expect(singleCenter.longitude, 108.2022);
      expect(singleCenter.zoom, MapGeometryHelper.singlePointZoom);

      // 2 điểm trùng hệt tọa độ -> cũng phải về center bypass
      final MapCameraTarget identicalTarget =
          MapGeometryHelper.computeInitialCameraTarget(
        photoPins: const <MapPhotoPin>[
          MapPhotoPin(id: 'p1', latitude: 10.77, longitude: 106.70),
          MapPhotoPin(id: 'p2', latitude: 10.77, longitude: 106.70),
        ],
      );
      expect(identicalTarget, isA<MapCameraCenterTarget>());

      // 2 điểm thẳng hàng (minLat == maxLat, minLng < maxLng) -> đệm trục lat
      final MapCameraTarget collinearTarget =
          MapGeometryHelper.computeInitialCameraTarget(
        trackPoints: const <MapTrackPoint>[
          MapTrackPoint(
            latitude: 21.0285,
            longitude: 105.8000,
            segmentIndex: 0,
            sequenceNo: 1,
          ),
          MapTrackPoint(
            latitude: 21.0285,
            longitude: 105.8500,
            segmentIndex: 0,
            sequenceNo: 2,
          ),
        ],
      );
      expect(collinearTarget, isA<MapCameraBoundsTarget>());
      final MapCameraBoundsTarget boundsTarget =
          collinearTarget as MapCameraBoundsTarget;
      expect(boundsTarget.bounds.maxLat, greaterThan(boundsTarget.bounds.minLat));
      expect(boundsTarget.bounds.maxLng, greaterThan(boundsTarget.bounds.minLng));
    });

    test('computeInitialCameraTarget bao phủ đầy đủ tuyến tham chiếu, track và ghim ảnh', () {
      final ReferenceRouteEntity route = ReferenceRouteEntity(
        id: 'r1',
        name: 'Tuyến 1',
        sourceFormat: RouteSourceFormat.kml,
        originalFileName: 'r1.kml',
        polylines: const <List<LatLngPoint>>[
          <LatLngPoint>[
            LatLngPoint(latitude: 21.01, longitude: 105.81),
            LatLngPoint(latitude: 21.03, longitude: 105.83),
          ],
        ],
        waypointCount: 0,
        minLat: 21.01,
        maxLat: 21.03,
        minLng: 105.81,
        maxLng: 105.83,
        importedAt: DateTime.utc(2026, 12, 1),
      );

      final MapCameraTarget target = MapGeometryHelper.computeInitialCameraTarget(
        referenceRoute: route,
        photoPins: const <MapPhotoPin>[
          MapPhotoPin(id: 'ph1', latitude: 21.05, longitude: 105.86),
        ],
      );

      expect(target, isA<MapCameraBoundsTarget>());
      final MapCameraBoundsTarget b = target as MapCameraBoundsTarget;
      expect(b.bounds.minLat, 21.01);
      expect(b.bounds.maxLat, 21.05);
      expect(b.bounds.minLng, 105.81);
      expect(b.bounds.maxLng, 105.86);
    });

    test('computeRecenterTarget ưu tiên currentLocation hợp lệ và fallback an toàn khi thiếu GPS', () {
      final MapCameraTarget withGps = MapGeometryHelper.computeRecenterTarget(
        currentLocation: const LatLngPoint(latitude: 21.04, longitude: 105.84),
      );
      expect(withGps, isA<MapCameraCenterTarget>());
      final MapCameraCenterTarget gpsCenter = withGps as MapCameraCenterTarget;
      expect(gpsCenter.latitude, 21.04);
      expect(gpsCenter.longitude, 105.84);

      final MapCameraTarget withoutGps = MapGeometryHelper.computeRecenterTarget(
        waypoints: const <ReferenceWaypointEntity>[
          ReferenceWaypointEntity(
            id: 'w1',
            routeId: 'r1',
            sequenceNo: 0,
            waypointType: WaypointType.station,
            latitude: 16.05,
            longitude: 108.20,
          ),
        ],
      );
      expect(withoutGps, isA<MapCameraCenterTarget>());
      final MapCameraCenterTarget fallbackCenter =
          withoutGps as MapCameraCenterTarget;
      expect(fallbackCenter.latitude, 16.05);
      expect(fallbackCenter.longitude, 108.20);
    });
  });
}
