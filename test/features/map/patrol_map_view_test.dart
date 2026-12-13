import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dio_cache_interceptor/dio_cache_interceptor.dart';
import 'package:fiber_patrol/core/constants/app_strings_vi.dart';
import 'package:fiber_patrol/features/map/domain/entities/map_overlay_models.dart';
import 'package:fiber_patrol/features/map/presentation/providers/map_overlay_provider.dart';
import 'package:fiber_patrol/features/map/presentation/widgets/patrol_map_view.dart';
import 'package:fiber_patrol/features/route_reference/domain/entities/lat_lng_point.dart';
import 'package:fiber_patrol/features/route_reference/domain/entities/reference_route_entity.dart';
import 'package:fiber_patrol/features/route_reference/domain/entities/reference_waypoint_entity.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

class _OfflineFailingHttpAdapter implements HttpClientAdapter {
  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    throw DioException.connectionError(
      requestOptions: options,
      reason: 'Offline test environment',
    );
  }
}

Widget _wrapWithProviders(Widget child) {
  final Dio offlineDio = Dio()..httpClientAdapter = _OfflineFailingHttpAdapter();
  return ProviderScope(
    retry: (int _, Object _) => null,
    overrides: [
      mapTileCacheStoreProvider.overrideWithValue(MemCacheStore()),
      mapTileDioProvider.overrideWithValue(offlineDio),
    ],
    child: MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 400,
          height: 600,
          child: child,
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('hiển thị ngoại tuyến với 0 điểm mốc, đủ chú giải tiếng Việt và nút Về vị trí hiện tại', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _wrapWithProviders(const PatrolMapView()),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(tester.takeException(), isNull);
    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.text(AppStringsVi.mapLegendReferenceRoute), findsOneWidget);
    expect(find.text(AppStringsVi.mapLegendPole), findsOneWidget);
    expect(find.text(AppStringsVi.mapLegendSplice), findsOneWidget);
    expect(find.text(AppStringsVi.mapLegendStation), findsOneWidget);
    expect(find.text(AppStringsVi.mapLegendActualTrack), findsOneWidget);
    expect(find.text(AppStringsVi.mapLegendPhotoPin), findsOneWidget);
    expect(find.text(AppStringsVi.recenterMapButton), findsOneWidget);
  });

  testWidgets('hiển thị polyline nét đứt tuyến tham chiếu và 4 loại marker điểm mốc', (
    WidgetTester tester,
  ) async {
    final ReferenceRouteEntity route = ReferenceRouteEntity(
      id: 'route_1',
      name: 'Tuyến HN-HP',
      sourceFormat: RouteSourceFormat.kml,
      originalFileName: 'tuyen.kml',
      polylines: const <List<LatLngPoint>>[
        <LatLngPoint>[
          LatLngPoint(latitude: 21.020, longitude: 105.800),
          LatLngPoint(latitude: 21.030, longitude: 105.820),
        ],
      ],
      waypointCount: 4,
      minLat: 21.020,
      maxLat: 21.030,
      minLng: 105.800,
      maxLng: 105.820,
      importedAt: DateTime.utc(2026, 12, 1),
    );

    const List<ReferenceWaypointEntity> waypoints = <ReferenceWaypointEntity>[
      ReferenceWaypointEntity(
        id: 'w1',
        routeId: 'route_1',
        sequenceNo: 0,
        name: 'Cột 01',
        waypointType: WaypointType.pole,
        latitude: 21.020,
        longitude: 105.800,
      ),
      ReferenceWaypointEntity(
        id: 'w2',
        routeId: 'route_1',
        sequenceNo: 1,
        name: 'Măng xông 02',
        waypointType: WaypointType.spliceClosure,
        latitude: 21.024,
        longitude: 105.808,
      ),
      ReferenceWaypointEntity(
        id: 'w3',
        routeId: 'route_1',
        sequenceNo: 2,
        name: 'Trạm C',
        waypointType: WaypointType.station,
        latitude: 21.028,
        longitude: 105.815,
      ),
      ReferenceWaypointEntity(
        id: 'w4',
        routeId: 'route_1',
        sequenceNo: 3,
        name: 'Điểm rẽ',
        waypointType: WaypointType.waypoint,
        latitude: 21.030,
        longitude: 105.820,
      ),
    ];

    ReferenceWaypointEntity? tappedWaypoint;
    await tester.pumpWidget(
      _wrapWithProviders(
        PatrolMapView(
          referenceRoute: route,
          referenceWaypoints: waypoints,
          onWaypointTap: (ReferenceWaypointEntity wp) => tappedWaypoint = wp,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(tester.takeException(), isNull);
    final PolylineLayer<Object> refLayer = tester.widget<PolylineLayer<Object>>(
      find.byKey(const Key('map_reference_polyline_layer')),
    );
    expect(refLayer.polylines.length, 1);
    expect(refLayer.polylines.first.pattern.segments, isNotNull);

    expect(find.byKey(const Key('map_waypoint_w1')), findsOneWidget);
    expect(find.byKey(const Key('map_waypoint_w2')), findsOneWidget);
    expect(find.byKey(const Key('map_waypoint_w3')), findsOneWidget);
    expect(find.byKey(const Key('map_waypoint_w4')), findsOneWidget);

    await tester.tap(find.byKey(const Key('map_waypoint_w2')));
    await tester.pump();
    expect(tappedWaypoint?.id, 'w2');
  });

  testWidgets('tách lộ trình GPS theo segmentIndex thành các polyline riêng biệt (không nối qua lúc tạm dừng)', (
    WidgetTester tester,
  ) async {
    const List<MapTrackPoint> trackPoints = <MapTrackPoint>[
      MapTrackPoint(latitude: 21.010, longitude: 105.800, segmentIndex: 0, sequenceNo: 1),
      MapTrackPoint(latitude: 21.011, longitude: 105.801, segmentIndex: 0, sequenceNo: 2),
      MapTrackPoint(latitude: 21.012, longitude: 105.802, segmentIndex: 0, sequenceNo: 3),
      MapTrackPoint(latitude: 21.020, longitude: 105.820, segmentIndex: 1, sequenceNo: 4),
      MapTrackPoint(latitude: 21.021, longitude: 105.821, segmentIndex: 1, sequenceNo: 5),
      MapTrackPoint(latitude: 21.022, longitude: 105.822, segmentIndex: 1, sequenceNo: 6),
    ];

    await tester.pumpWidget(
      _wrapWithProviders(
        const PatrolMapView(trackPoints: trackPoints),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(tester.takeException(), isNull);
    final PolylineLayer<Object> trackLayer = tester.widget<PolylineLayer<Object>>(
      find.byKey(const Key('map_track_polyline_layer')),
    );
    expect(trackLayer.polylines.length, 2);
    expect(trackLayer.polylines[0].points.length, 3);
    expect(trackLayer.polylines[1].points.length, 3);
  });

  testWidgets('hiển thị ghim vị trí ảnh và gọi callback onPhotoPinTap khi nhấn', (
    WidgetTester tester,
  ) async {
    MapPhotoPin? tappedPin;
    await tester.pumpWidget(
      _wrapWithProviders(
        PatrolMapView(
          photoPins: const <MapPhotoPin>[
            MapPhotoPin(
              id: 'ph1',
              latitude: 21.028,
              longitude: 105.804,
              note: 'Đứt dây nhánh phụ',
            ),
            MapPhotoPin(
              id: 'ph2',
              latitude: 21.031,
              longitude: 105.809,
              note: 'Cột nghiêng',
            ),
          ],
          onPhotoPinTap: (MapPhotoPin pin) => tappedPin = pin,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('map_photo_pin_ph1')), findsOneWidget);
    expect(find.byKey(const Key('map_photo_pin_ph2')), findsOneWidget);

    await tester.tap(find.byKey(const Key('map_photo_pin_ph1')));
    await tester.pump();
    expect(tappedPin?.id, 'ph1');
  });

  testWidgets('không crash với bbox suy biến 1 điểm hoặc 2 điểm trùng tọa độ', (
    WidgetTester tester,
  ) async {
    final MapController controller = MapController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _wrapWithProviders(
        PatrolMapView(
          mapController: controller,
          referenceWaypoints: const <ReferenceWaypointEntity>[
            ReferenceWaypointEntity(
              id: 'single',
              routeId: 'r1',
              sequenceNo: 0,
              waypointType: WaypointType.pole,
              latitude: 16.0544,
              longitude: 108.2022,
            ),
          ],
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(tester.takeException(), isNull);
    expect(controller.camera.zoom.isFinite, isTrue);
    expect(controller.camera.center.latitude, closeTo(16.0544, 1e-4));
    expect(controller.camera.center.longitude, closeTo(108.2022, 1e-4));
  });

  testWidgets('nhấn nút Về vị trí hiện tại đưa camera về tọa độ currentLocation', (
    WidgetTester tester,
  ) async {
    final MapController controller = MapController();
    addTearDown(controller.dispose);
    bool recenterCalled = false;

    await tester.pumpWidget(
      _wrapWithProviders(
        PatrolMapView(
          mapController: controller,
          currentLocation: const LatLngPoint(
            latitude: 21.0285,
            longitude: 105.8048,
          ),
          onRecenterPressed: () => recenterCalled = true,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    // Di chuyển camera ra xa vị trí hiện tại
    controller.move(const LatLng(10.77, 106.70), 11.0);
    await tester.pump();
    expect(controller.camera.center.latitude, closeTo(10.77, 1e-3));

    await tester.tap(find.byKey(const Key('map_recenter_button')));
    await tester.pump(const Duration(milliseconds: 100));

    expect(tester.takeException(), isNull);
    expect(recenterCalled, isTrue);
    expect(controller.camera.center.latitude, closeTo(21.0285, 1e-4));
    expect(controller.camera.center.longitude, closeTo(105.8048, 1e-4));
  });
}
