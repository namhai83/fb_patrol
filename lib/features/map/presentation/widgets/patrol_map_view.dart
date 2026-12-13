import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/constants/app_strings_vi.dart';
import '../../../../core/constants/tracking_defaults.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/geo_math.dart';
import '../../../route_reference/domain/entities/lat_lng_point.dart';
import '../../../route_reference/domain/entities/reference_route_entity.dart';
import '../../../route_reference/domain/entities/reference_waypoint_entity.dart';
import '../../domain/entities/map_overlay_models.dart';
import '../../domain/services/map_geometry_helper.dart';
import '../providers/map_overlay_provider.dart';

/// Loại lớp bản đồ hiển thị trên [PatrolMapView].
enum MapLayerType {
  standard('Mặc định'),
  satellite('Vệ tinh'),
  terrain('Địa hình');

  const MapLayerType(this.labelVi);
  final String labelVi;
}

/// Bản đồ tuần tra cáp quang Offline-First hiển thị tuyến tham chiếu, điểm mốc,
/// lộ trình GPS phân đoạn và vị trí ảnh hiện trường.
class PatrolMapView extends ConsumerStatefulWidget {
  const PatrolMapView({
    super.key,
    this.referenceRoute,
    this.referenceWaypoints = const <ReferenceWaypointEntity>[],
    this.trackPoints = const <MapTrackPoint>[],
    this.photoPins = const <MapPhotoPin>[],
    this.currentLocation,
    this.tileUrlTemplate,
    this.tileProvider,
    this.mapController,
    this.showLegend = true,
    this.showRecenterButton = true,
    this.showMapControls = true,
    this.followCurrentLocation = false,
    this.centerOnCurrentLocationOnInit = false,
    this.smoothTrackPolyline = false,
    this.onWaypointTap,
    this.onPhotoPinTap,
    this.onRecenterPressed,
    this.onTileError,
  });

  final ReferenceRouteEntity? referenceRoute;
  final List<ReferenceWaypointEntity> referenceWaypoints;
  final List<MapTrackPoint> trackPoints;
  final List<MapPhotoPin> photoPins;
  final LatLngPoint? currentLocation;
  final String? tileUrlTemplate;
  final TileProvider? tileProvider;
  final MapController? mapController;
  final bool showLegend;
  final bool showRecenterButton;
  final bool showMapControls;
  final bool followCurrentLocation;
  final bool centerOnCurrentLocationOnInit;
  final bool smoothTrackPolyline;
  final ValueChanged<ReferenceWaypointEntity>? onWaypointTap;
  final ValueChanged<MapPhotoPin>? onPhotoPinTap;
  final VoidCallback? onRecenterPressed;
  final ErrorTileCallBack? onTileError;

  @override
  ConsumerState<PatrolMapView> createState() => _PatrolMapViewState();
}

class _PatrolMapViewState extends ConsumerState<PatrolMapView>
    with SingleTickerProviderStateMixin {
  static const String _userAgentPackageName = 'vn.fiberpatrol.fiber_patrol';

  late final MapController _mapController;
  late final bool _ownsMapController;
  late final AnimationController _locationAnimController;
  bool _isMapReady = false;
  bool _legendExpanded = true;
  bool _isFollowingUser = false;
  double _mapRotationDeg = 0.0;
  MapLayerType _selectedLayer = MapLayerType.standard;
  LatLngPoint? _animFromLocation;
  LatLngPoint? _animToLocation;
  LatLngPoint? _displayLocation;
  String? _selectedTitle;
  String? _selectedSubtitle;

  @override
  void initState() {
    super.initState();
    _ownsMapController = widget.mapController == null;
    _mapController = widget.mapController ?? MapController();
    _isFollowingUser = widget.followCurrentLocation;
    _displayLocation = widget.currentLocation;
    _locationAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..addListener(_onLocationAnimationTick);
  }

  void _onLocationAnimationTick() {
    final LatLngPoint? from = _animFromLocation;
    final LatLngPoint? to = _animToLocation;
    if (from == null || to == null || !mounted) return;
    final double t = _locationAnimController.value;
    final LatLngPoint interpolated = LatLngPoint(
      latitude: from.latitude + (to.latitude - from.latitude) * t,
      longitude: from.longitude + (to.longitude - from.longitude) * t,
    );
    setState(() {
      _displayLocation = interpolated;
    });
    if (_isMapReady && widget.followCurrentLocation && _isFollowingUser) {
      _mapController.move(
        LatLng(interpolated.latitude, interpolated.longitude),
        _mapController.camera.zoom,
      );
    }
  }

  @override
  void didUpdateWidget(covariant PatrolMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.followCurrentLocation && !oldWidget.followCurrentLocation) {
      _isFollowingUser = true;
    } else if (!widget.followCurrentLocation && oldWidget.followCurrentLocation) {
      _isFollowingUser = false;
    }

    if (!_isMapReady) return;

    final LatLngPoint? loc = widget.currentLocation;
    final LatLngPoint? prevLoc = oldWidget.currentLocation;
    if (loc != null && GeoMath.isValidWgs84(loc.latitude, loc.longitude)) {
      final bool isFirstFix = prevLoc == null;
      final bool locationChanged = prevLoc == null ||
          loc.latitude != prevLoc.latitude ||
          loc.longitude != prevLoc.longitude;
      if (isFirstFix &&
          (widget.centerOnCurrentLocationOnInit ||
              widget.followCurrentLocation)) {
        _displayLocation = loc;
        _mapController.move(
          LatLng(loc.latitude, loc.longitude),
          MapGeometryHelper.singlePointZoom,
        );
        return;
      }
      if (locationChanged) {
        final LatLngPoint? start = _displayLocation ?? prevLoc;
        if (start != null &&
            GeoMath.isValidWgs84(start.latitude, start.longitude)) {
          final double deltaM = GeoMath.haversineMeters(
            start.latitude,
            start.longitude,
            loc.latitude,
            loc.longitude,
          );
          // Bỏ qua rung nhiễu < 2m khi đứng yên để marker không giật tại chỗ.
          if (deltaM < 2.0) {
            return;
          }
          _animFromLocation = start;
          _animToLocation = loc;
          _locationAnimController.forward(from: 0.0);
        } else {
          _displayLocation = loc;
          if (widget.followCurrentLocation && _isFollowingUser) {
            _mapController.move(
              LatLng(loc.latitude, loc.longitude),
              _mapController.camera.zoom,
            );
          }
        }
        return;
      }
    }

    if (!widget.followCurrentLocation &&
        widget.referenceRoute != null &&
        widget.referenceRoute!.id != oldWidget.referenceRoute?.id) {
      final MapCameraTarget target = MapGeometryHelper.computeInitialCameraTarget(
        referenceRoute: widget.referenceRoute,
        waypoints: widget.referenceWaypoints,
        trackPoints: widget.trackPoints,
        photoPins: widget.photoPins,
        currentLocation: widget.currentLocation,
      );
      _applyCameraTarget(target);
    }
  }

  @override
  void dispose() {
    _locationAnimController.dispose();
    if (_ownsMapController) {
      _mapController.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final String providerTileUrl = ref.watch(effectiveMapTileUrlTemplateProvider);
    final String baseDefaultTileUrl =
        (widget.tileUrlTemplate != null && widget.tileUrlTemplate!.trim().isNotEmpty)
            ? widget.tileUrlTemplate!.trim()
            : (providerTileUrl.trim().isNotEmpty
                ? providerTileUrl.trim()
                : TrackingDefaults.defaultMapTileUrl);
    final String effectiveTileUrl = _resolveLayerTileUrl(baseDefaultTileUrl);

    final TileProvider effectiveTileProvider =
        widget.tileProvider ?? ref.watch(offlineTileProviderProvider);

    final MapCameraTarget initialTarget =
        MapGeometryHelper.computeInitialCameraTarget(
      referenceRoute: widget.referenceRoute,
      waypoints: widget.referenceWaypoints,
      trackPoints: widget.trackPoints,
      photoPins: widget.photoPins,
      currentLocation: widget.currentLocation,
    );

    final List<Polyline<Object>> referencePolylines = _buildReferencePolylines();
    final List<List<MapTrackPoint>> trackSegments =
        MapGeometryHelper.splitTrackBySegment(widget.trackPoints);
    final List<Polyline<Object>> trackPolylines =
        _buildTrackPolylines(trackSegments);
    final List<Marker> markers = _buildMarkers(trackSegments);

    return Stack(
      children: <Widget>[
        FlutterMap(
          mapController: _mapController,
          options: _buildMapOptions(initialTarget),
          children: <Widget>[
            TileLayer(
              key: ValueKey<MapLayerType>(_selectedLayer),
              urlTemplate: effectiveTileUrl,
              userAgentPackageName: _userAgentPackageName,
              tileProvider: effectiveTileProvider,
              errorImage: MemoryImage(TileProvider.transparentImage),
              evictErrorTileStrategy:
                  EvictErrorTileStrategy.notVisibleRespectMargin,
              errorTileCallback: widget.onTileError,
              tileBuilder: _buildTileWithOfflineGrid,
            ),
            PolylineLayer<Object>(
              key: const Key('map_reference_polyline_layer'),
              polylines: referencePolylines,
            ),
            PolylineLayer<Object>(
              key: const Key('map_track_polyline_layer'),
              polylines: trackPolylines,
            ),
            MarkerLayer(
              key: const Key('map_markers_layer'),
              markers: markers,
            ),
          ],
        ),
        if (widget.showLegend)
          Positioned(
            top: 12,
            left: 12,
            child: _MapLegendCard(
              expanded: _legendExpanded,
              onToggle: () {
                setState(() {
                  _legendExpanded = !_legendExpanded;
                });
              },
            ),
          ),
        if (_selectedTitle != null)
          Positioned(
            left: 12,
            right: widget.showRecenterButton ? 180 : 12,
            bottom: 16,
            child: _SelectionInfoCard(
              title: _selectedTitle!,
              subtitle: _selectedSubtitle,
              onClose: () {
                setState(() {
                  _selectedTitle = null;
                  _selectedSubtitle = null;
                });
              },
            ),
          ),
        if (widget.showMapControls)
          Positioned(
            top: 12,
            right: 12,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                _MapCircleControlButton(
                  buttonKey: const Key('map_compass_button'),
                  tooltip: 'La bàn (đưa về hướng Bắc)',
                  onPressed: _resetRotation,
                  child: Transform.rotate(
                    angle: _mapRotationDeg * math.pi / 180.0,
                    child: const Icon(
                      Icons.explore_outlined,
                      size: 22,
                      color: AppTheme.primaryBlue,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Material(
                  color: Colors.white.withValues(alpha: 0.94),
                  elevation: 3,
                  shape: const CircleBorder(),
                  child: PopupMenuButton<MapLayerType>(
                    key: const Key('map_layer_switcher_button'),
                    tooltip: 'Chọn lớp bản đồ',
                    initialValue: _selectedLayer,
                    onSelected: (MapLayerType layer) {
                      setState(() {
                        _selectedLayer = layer;
                      });
                    },
                    itemBuilder: (BuildContext context) => MapLayerType.values
                        .map(
                          (MapLayerType layer) => PopupMenuItem<MapLayerType>(
                            value: layer,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Icon(
                                  layer == _selectedLayer
                                      ? Icons.radio_button_checked
                                      : Icons.radio_button_off,
                                  size: 18,
                                  color: AppTheme.primaryBlue,
                                ),
                                const SizedBox(width: 8),
                                Text(layer.labelVi),
                              ],
                            ),
                          ),
                        )
                        .toList(growable: false),
                    child: const SizedBox(
                      width: 40,
                      height: 40,
                      child: Icon(
                        Icons.layers_outlined,
                        size: 22,
                        color: AppTheme.primaryBlue,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (widget.showMapControls)
          Positioned(
            right: 12,
            bottom: widget.showRecenterButton ? 70 : 16,
            child: Material(
              color: Colors.white.withValues(alpha: 0.94),
              elevation: 3,
              borderRadius: BorderRadius.circular(10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  SizedBox(
                    width: 40,
                    height: 40,
                    child: IconButton(
                      key: const Key('map_zoom_in_button'),
                      padding: EdgeInsets.zero,
                      tooltip: 'Phóng to',
                      onPressed: () => _zoomBy(1.0),
                      icon: const Icon(Icons.add, size: 20),
                    ),
                  ),
                  const Divider(height: 1, thickness: 1),
                  SizedBox(
                    width: 40,
                    height: 40,
                    child: IconButton(
                      key: const Key('map_zoom_out_button'),
                      padding: EdgeInsets.zero,
                      tooltip: 'Thu nhỏ',
                      onPressed: () => _zoomBy(-1.0),
                      icon: const Icon(Icons.remove, size: 20),
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (widget.showRecenterButton)
          Positioned(
            right: 12,
            bottom: 16,
            child: FilledButton.icon(
              key: const Key('map_recenter_button'),
              onPressed: _handleRecenter,
              icon: const Icon(Icons.my_location, size: 18),
              label: const Text(AppStringsVi.recenterMapButton),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.primaryBlue,
                foregroundColor: Colors.white,
                minimumSize: const Size(48, 44),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
              ),
            ),
          ),
      ],
    );
  }

  MapOptions _buildMapOptions(MapCameraTarget target) {
    const InteractionOptions interactionOpts = InteractionOptions(
      flags: InteractiveFlag.all,
    );
    switch (target) {
      case MapCameraCenterTarget():
        return MapOptions(
          initialCenter: LatLng(target.latitude, target.longitude),
          initialZoom: target.zoom,
          minZoom: 3.0,
          maxZoom: 19.0,
          interactionOptions: interactionOpts,
          backgroundColor: const Color(0xFFF1F5F9),
          onMapReady: _onMapReady,
          onPositionChanged: _onPositionChanged,
        );
      case MapCameraBoundsTarget():
        return MapOptions(
          initialCameraFit: CameraFit.bounds(
            bounds: LatLngBounds(
              LatLng(target.bounds.minLat, target.bounds.minLng),
              LatLng(target.bounds.maxLat, target.bounds.maxLng),
            ),
            padding: const EdgeInsets.all(36),
            minZoom: target.minZoom,
            maxZoom: target.maxZoom,
          ),
          minZoom: 3.0,
          maxZoom: 19.0,
          interactionOptions: interactionOpts,
          backgroundColor: const Color(0xFFF1F5F9),
          onMapReady: _onMapReady,
          onPositionChanged: _onPositionChanged,
        );
    }
  }

  String _resolveLayerTileUrl(String defaultUrl) {
    switch (_selectedLayer) {
      case MapLayerType.standard:
        return defaultUrl;
      case MapLayerType.satellite:
        return 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}';
      case MapLayerType.terrain:
        return 'https://tile.opentopomap.org/{z}/{x}/{y}.png';
    }
  }

  void _zoomBy(double delta) {
    if (!_isMapReady) return;
    final double nextZoom = (_mapController.camera.zoom + delta).clamp(3.0, 19.0);
    _mapController.move(_mapController.camera.center, nextZoom);
  }

  void _resetRotation() {
    if (!_isMapReady) return;
    _mapController.rotate(0.0);
    if (_mapRotationDeg != 0.0) {
      setState(() {
        _mapRotationDeg = 0.0;
      });
    }
  }

  void _onPositionChanged(MapCamera camera, bool hasGesture) {
    if (mounted && (camera.rotation - _mapRotationDeg).abs() > 0.5) {
      setState(() {
        _mapRotationDeg = camera.rotation;
      });
    }
    if (!hasGesture || !widget.followCurrentLocation || !_isFollowingUser) {
      return;
    }
    final LatLngPoint? loc = widget.currentLocation;
    if (loc == null || !GeoMath.isValidWgs84(loc.latitude, loc.longitude)) {
      return;
    }
    final double movedMeters = GeoMath.haversineMeters(
      camera.center.latitude,
      camera.center.longitude,
      loc.latitude,
      loc.longitude,
    );
    if (movedMeters > 20.0) {
      _isFollowingUser = false;
    }
  }

  void _onMapReady() {
    if (!mounted) return;
    _isMapReady = true;
    final LatLngPoint? loc = widget.currentLocation;
    if ((widget.centerOnCurrentLocationOnInit || widget.followCurrentLocation) &&
        loc != null &&
        GeoMath.isValidWgs84(loc.latitude, loc.longitude)) {
      _mapController.move(
        LatLng(loc.latitude, loc.longitude),
        MapGeometryHelper.singlePointZoom,
      );
    }
  }

  Widget _buildTileWithOfflineGrid(
    BuildContext context,
    Widget tileWidget,
    TileImage tile,
  ) {
    if (!tile.loadError) {
      return tileWidget;
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        border: Border.all(
          color: const Color(0xFFCBD5E1),
          width: 0.5,
        ),
      ),
      child: tileWidget,
    );
  }

  List<Polyline<Object>> _buildReferencePolylines() {
    final ReferenceRouteEntity? route = widget.referenceRoute;
    if (route == null) return const <Polyline<Object>>[];

    final List<Polyline<Object>> result = <Polyline<Object>>[];
    for (final List<LatLngPoint> branch in route.polylines) {
      final List<LatLng> validPoints = <LatLng>[];
      for (final LatLngPoint pt in branch) {
        if (GeoMath.isValidWgs84(pt.latitude, pt.longitude)) {
          validPoints.add(LatLng(pt.latitude, pt.longitude));
        }
      }
      if (validPoints.length >= 2) {
        result.add(
          Polyline<Object>(
            points: validPoints,
            color: AppTheme.primaryBlue,
            strokeWidth: 4.0,
            pattern: StrokePattern.dashed(
              segments: const <double>[12, 8],
            ),
          ),
        );
      }
    }
    return result;
  }

  List<Polyline<Object>> _buildTrackPolylines(
    List<List<MapTrackPoint>> segments,
  ) {
    final List<Polyline<Object>> result = <Polyline<Object>>[];
    final LatLngPoint? liveCursor =
        widget.followCurrentLocation ? _displayLocation : null;
    final bool hasValidCursor = liveCursor != null &&
        GeoMath.isValidWgs84(liveCursor.latitude, liveCursor.longitude);

    for (int i = 0; i < segments.length; i++) {
      List<MapTrackPoint> segment = segments[i];
      if (i == segments.length - 1 && hasValidCursor && segment.isNotEmpty) {
        final MapTrackPoint lastPt = segment.last;
        final LatLngPoint? animTo = _animToLocation;
        final bool trackAlreadyIncludesTarget =
            _locationAnimController.isAnimating &&
                animTo != null &&
                GeoMath.haversineMeters(
                      lastPt.latitude,
                      lastPt.longitude,
                      animTo.latitude,
                      animTo.longitude,
                    ) <
                    2.0;

        final MapTrackPoint cursorPoint = MapTrackPoint(
          latitude: liveCursor.latitude,
          longitude: liveCursor.longitude,
          segmentIndex: lastPt.segmentIndex,
          sequenceNo: lastPt.sequenceNo + (trackAlreadyIncludesTarget ? 0 : 1),
          timestamp: lastPt.timestamp,
          accuracyMeters: lastPt.accuracyMeters,
        );

        if (trackAlreadyIncludesTarget) {
          segment = <MapTrackPoint>[
            ...segment.sublist(0, segment.length - 1),
            cursorPoint,
          ];
        } else if (GeoMath.haversineMeters(
              lastPt.latitude,
              lastPt.longitude,
              liveCursor.latitude,
              liveCursor.longitude,
            ) >=
            1.0) {
          segment = <MapTrackPoint>[...segment, cursorPoint];
        }
      }

      if (segment.length < 2) continue;
      final List<LatLng> pts = (widget.smoothTrackPolyline
              ? MapGeometryHelper.smoothSegmentForDisplay(segment)
                  .map((LatLngPoint p) => LatLng(p.latitude, p.longitude))
                  .toList(growable: false)
              : segment
                  .map((MapTrackPoint p) => LatLng(p.latitude, p.longitude))
                  .toList(growable: false));
      result.add(
        Polyline<Object>(
          points: pts,
          color: AppTheme.secondaryOrange,
          strokeWidth: 5.0,
          pattern: const StrokePattern.solid(),
        ),
      );
    }
    return result;
  }

  List<Marker> _buildMarkers(List<List<MapTrackPoint>> trackSegments) {
    final List<Marker> markers = <Marker>[];

    // 1. Điểm GPS đơn lẻ (segment chỉ có 1 điểm)
    for (final List<MapTrackPoint> segment in trackSegments) {
      if (segment.length == 1) {
        final MapTrackPoint pt = segment.first;
        markers.add(
          Marker(
            point: LatLng(pt.latitude, pt.longitude),
            width: 14,
            height: 14,
            child: Container(
              decoration: BoxDecoration(
                color: AppTheme.secondaryOrange,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
            ),
          ),
        );
      }
    }

    // 2. Điểm mốc tuyến cáp tham chiếu (Cột, Măng xông, Trạm, Điểm mốc)
    for (final ReferenceWaypointEntity wp in widget.referenceWaypoints) {
      if (!GeoMath.isValidWgs84(wp.latitude, wp.longitude)) continue;
      markers.add(
        Marker(
          key: Key('map_waypoint_${wp.id}'),
          point: LatLng(wp.latitude, wp.longitude),
          width: 32,
          height: 32,
          child: Tooltip(
            message: wp.name ?? _defaultWaypointLabel(wp.waypointType),
            child: GestureDetector(
              onTap: () {
                widget.onWaypointTap?.call(wp);
                setState(() {
                  _selectedTitle =
                      wp.name ?? _defaultWaypointLabel(wp.waypointType);
                  _selectedSubtitle = wp.note;
                });
              },
              child: _buildWaypointIcon(wp.waypointType),
            ),
          ),
        ),
      );
    }

    // 3. Điểm ghim ảnh chụp hiện trường (dấu hiệu nhỏ vị trí đã lưu ảnh trên tuyến đường)
    for (final MapPhotoPin pin in widget.photoPins) {
      if (!GeoMath.isValidWgs84(pin.latitude, pin.longitude)) continue;
      markers.add(
        Marker(
          key: Key('map_photo_pin_${pin.id}'),
          point: LatLng(pin.latitude, pin.longitude),
          width: 26,
          height: 26,
          child: Tooltip(
            message: pin.note ?? AppStringsVi.mapLegendPhotoPin,
            child: GestureDetector(
              onTap: () {
                widget.onPhotoPinTap?.call(pin);
                setState(() {
                  _selectedTitle = AppStringsVi.mapLegendPhotoPin;
                  _selectedSubtitle = pin.note ??
                      '${pin.latitude.toStringAsFixed(5)}, ${pin.longitude.toStringAsFixed(5)}';
                });
              },
              child: Container(
                decoration: BoxDecoration(
                  color: AppTheme.statusSyncedGreen,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.camera_alt,
                  color: Colors.white,
                  size: 13,
                ),
              ),
            ),
          ),
        ),
      );
    }

    // 4. Vị trí hiện tại của kỹ thuật viên
    final LatLngPoint? loc = _displayLocation ?? widget.currentLocation;
    if (loc != null && GeoMath.isValidWgs84(loc.latitude, loc.longitude)) {
      markers.add(
        Marker(
          key: const Key('map_current_location_marker'),
          point: LatLng(loc.latitude, loc.longitude),
          width: 24,
          height: 24,
          child: Container(
            decoration: BoxDecoration(
              color: AppTheme.primaryBlue.withValues(alpha: 0.22),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                color: AppTheme.primaryBlue,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2.5),
              ),
            ),
          ),
        ),
      );
    }

    return markers;
  }

  Widget _buildWaypointIcon(WaypointType type) {
    switch (type) {
      case WaypointType.pole:
        return Image.asset(
          'assets/icons/marker_pole.png',
          width: 28,
          height: 28,
          errorBuilder: (
            BuildContext context,
            Object error,
            StackTrace? stackTrace,
          ) =>
              const Icon(
            Icons.cell_tower,
            color: AppTheme.primaryBlue,
            size: 26,
          ),
        );
      case WaypointType.spliceClosure:
        return Image.asset(
          'assets/icons/marker_splice.png',
          width: 28,
          height: 28,
          errorBuilder: (
            BuildContext context,
            Object error,
            StackTrace? stackTrace,
          ) =>
              const Icon(
            Icons.cable,
            color: AppTheme.secondaryOrange,
            size: 26,
          ),
        );
      case WaypointType.station:
        return Image.asset(
          'assets/icons/marker_station.png',
          width: 28,
          height: 28,
          errorBuilder: (
            BuildContext context,
            Object error,
            StackTrace? stackTrace,
          ) =>
              const Icon(
            Icons.apartment,
            color: AppTheme.errorRed,
            size: 26,
          ),
        );
      case WaypointType.waypoint:
        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: AppTheme.primaryBlue, width: 2),
          ),
          alignment: Alignment.center,
          child: const Icon(
            Icons.location_on,
            color: AppTheme.primaryBlue,
            size: 18,
          ),
        );
    }
  }

  String _defaultWaypointLabel(WaypointType type) {
    switch (type) {
      case WaypointType.pole:
        return AppStringsVi.mapLegendPole;
      case WaypointType.spliceClosure:
        return AppStringsVi.mapLegendSplice;
      case WaypointType.station:
        return AppStringsVi.mapLegendStation;
      case WaypointType.waypoint:
        return 'Điểm mốc';
    }
  }

  void _handleRecenter() {
    final LatLngPoint? loc = widget.currentLocation;
    if (widget.followCurrentLocation &&
        loc != null &&
        GeoMath.isValidWgs84(loc.latitude, loc.longitude)) {
      _isFollowingUser = true;
      if (_isMapReady) {
        _mapController.move(
          LatLng(loc.latitude, loc.longitude),
          MapGeometryHelper.singlePointZoom,
        );
      }
      widget.onRecenterPressed?.call();
      return;
    }
    final MapCameraTarget target = MapGeometryHelper.computeRecenterTarget(
      referenceRoute: widget.referenceRoute,
      waypoints: widget.referenceWaypoints,
      trackPoints: widget.trackPoints,
      photoPins: widget.photoPins,
      currentLocation: widget.currentLocation,
    );
    _applyCameraTarget(target);
    widget.onRecenterPressed?.call();
  }

  void _applyCameraTarget(MapCameraTarget target) {
    if (!_isMapReady) return;
    switch (target) {
      case MapCameraCenterTarget():
        _mapController.move(
          LatLng(target.latitude, target.longitude),
          target.zoom,
        );
      case MapCameraBoundsTarget():
        final Size size = _mapController.camera.nonRotatedSize;
        if (size.width <= 0 || size.height <= 0) {
          _mapController.move(
            LatLng(target.bounds.centerLat, target.bounds.centerLng),
            MapGeometryHelper.defaultZoom,
          );
          return;
        }
        _mapController.fitCamera(
          CameraFit.bounds(
            bounds: LatLngBounds(
              LatLng(target.bounds.minLat, target.bounds.minLng),
              LatLng(target.bounds.maxLat, target.bounds.maxLng),
            ),
            padding: const EdgeInsets.all(36),
            minZoom: target.minZoom,
            maxZoom: target.maxZoom,
          ),
        );
    }
  }
}

class _MapLegendCard extends StatelessWidget {
  const _MapLegendCard({
    required this.expanded,
    required this.onToggle,
  });

  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.94),
      elevation: 3,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            InkWell(
              key: const Key('map_legend_toggle'),
              onTap: onToggle,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Icon(
                    Icons.layers_outlined,
                    size: 16,
                    color: AppTheme.primaryBlue,
                  ),
                  const SizedBox(width: 6),
                  const Text(
                    'Chú giải',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.onSurfaceInk,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    expanded ? Icons.expand_less : Icons.expand_more,
                    size: 16,
                    color: AppTheme.outlineSlate,
                  ),
                ],
              ),
            ),
            if (expanded) ...<Widget>[
              const SizedBox(height: 6),
              const _LegendLineItem(
                color: AppTheme.primaryBlue,
                dashed: true,
                label: AppStringsVi.mapLegendReferenceRoute,
              ),
              const SizedBox(height: 4),
              const _LegendIconItem(
                assetPath: 'assets/icons/marker_pole.png',
                fallbackIcon: Icons.cell_tower,
                fallbackColor: AppTheme.primaryBlue,
                label: AppStringsVi.mapLegendPole,
              ),
              const SizedBox(height: 4),
              const _LegendIconItem(
                assetPath: 'assets/icons/marker_splice.png',
                fallbackIcon: Icons.cable,
                fallbackColor: AppTheme.secondaryOrange,
                label: AppStringsVi.mapLegendSplice,
              ),
              const SizedBox(height: 4),
              const _LegendIconItem(
                assetPath: 'assets/icons/marker_station.png',
                fallbackIcon: Icons.apartment,
                fallbackColor: AppTheme.errorRed,
                label: AppStringsVi.mapLegendStation,
              ),
              const SizedBox(height: 4),
              const _LegendLineItem(
                color: AppTheme.secondaryOrange,
                dashed: false,
                label: AppStringsVi.mapLegendActualTrack,
              ),
              const SizedBox(height: 4),
              const _LegendIconItem(
                assetPath: 'assets/icons/marker_photo.png',
                fallbackIcon: Icons.camera_alt,
                fallbackColor: AppTheme.statusSyncedGreen,
                label: AppStringsVi.mapLegendPhotoPin,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _LegendLineItem extends StatelessWidget {
  const _LegendLineItem({
    required this.color,
    required this.dashed,
    required this.label,
  });

  final Color color;
  final bool dashed;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SizedBox(
          width: 20,
          height: 12,
          child: Center(
            child: dashed
                ? Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Container(width: 8, height: 3, color: color),
                      Container(width: 8, height: 3, color: color),
                    ],
                  )
                : Container(width: 20, height: 3.5, color: color),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: AppTheme.onSurfaceInk,
          ),
        ),
      ],
    );
  }
}

class _LegendIconItem extends StatelessWidget {
  const _LegendIconItem({
    required this.assetPath,
    required this.fallbackIcon,
    required this.fallbackColor,
    required this.label,
  });

  final String assetPath;
  final IconData fallbackIcon;
  final Color fallbackColor;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SizedBox(
          width: 20,
          height: 16,
          child: Center(
            child: Image.asset(
              assetPath,
              width: 15,
              height: 15,
              errorBuilder: (
                BuildContext context,
                Object error,
                StackTrace? stackTrace,
              ) =>
                  Icon(fallbackIcon, size: 14, color: fallbackColor),
            ),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: AppTheme.onSurfaceInk,
          ),
        ),
      ],
    );
  }
}

class _SelectionInfoCard extends StatelessWidget {
  const _SelectionInfoCard({
    required this.title,
    required this.onClose,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.96),
      elevation: 4,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.onSurfaceInk,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty)
                    Text(
                      subtitle!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.outlineSlate,
                      ),
                    ),
                ],
              ),
            ),
            IconButton(
              onPressed: onClose,
              icon: const Icon(Icons.close, size: 18),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
      ),
    );
  }
}

class _MapCircleControlButton extends StatelessWidget {
  const _MapCircleControlButton({
    required this.buttonKey,
    required this.tooltip,
    required this.onPressed,
    required this.child,
  });

  final Key buttonKey;
  final String tooltip;
  final VoidCallback onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.94),
      elevation: 3,
      shape: const CircleBorder(),
      child: SizedBox(
        width: 40,
        height: 40,
        child: IconButton(
          key: buttonKey,
          padding: EdgeInsets.zero,
          tooltip: tooltip,
          onPressed: onPressed,
          icon: child,
        ),
      ),
    );
  }
}
