import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_strings_vi.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/geo_math.dart';
import '../../../../core/utils/vi_formatters.dart';
import '../../../camera/domain/entities/patrol_photo_entity.dart';
import '../../../camera/presentation/providers/photo_queue_provider.dart';
import '../../../camera/presentation/widgets/photo_sync_bar.dart';
import '../../../map/domain/entities/map_overlay_models.dart';
import '../../../map/presentation/widgets/patrol_map_view.dart';
import '../../../route_reference/domain/entities/lat_lng_point.dart';
import '../../../route_reference/domain/entities/reference_route_entity.dart';
import '../../../route_reference/domain/entities/reference_waypoint_entity.dart';
import '../../../route_reference/presentation/providers/route_reference_provider.dart';
import '../../domain/entities/gps_point_entity.dart';
import '../../domain/entities/patrol_session_entity.dart';
import '../providers/active_patrol_telemetry_provider.dart';
import '../providers/patrol_session_provider.dart';

final FutureProvider<LatLngPoint?> initialDevicePositionProvider =
    FutureProvider.autoDispose<LatLngPoint?>((Ref ref) async {
  try {
    final Position? last = await Geolocator.getLastKnownPosition();
    if (last != null &&
        GeoMath.isValidWgs84(last.latitude, last.longitude) &&
        !GeoMath.isNullIsland(last.latitude, last.longitude)) {
      return LatLngPoint(latitude: last.latitude, longitude: last.longitude);
    }
    final Position current = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 4),
      ),
    );
    if (GeoMath.isValidWgs84(current.latitude, current.longitude) &&
        !GeoMath.isNullIsland(current.latitude, current.longitude)) {
      return LatLngPoint(
        latitude: current.latitude,
        longitude: current.longitude,
      );
    }
  } catch (_) {
    // Bỏ qua nếu thiết bị chưa cấp quyền hoặc đang chạy trong môi trường test.
  }
  return null;
});

final StreamProvider<LatLngPoint?> liveDisplayLocationStreamProvider =
    StreamProvider.autoDispose<LatLngPoint?>((Ref ref) async* {
  try {
    await for (final GpsSample sample
        in ref.watch(locationGatewayProvider).watchPositions()) {
      if (GeoMath.isValidWgs84(sample.latitude, sample.longitude) &&
          !GeoMath.isNullIsland(sample.latitude, sample.longitude)) {
        yield LatLngPoint(
          latitude: sample.latitude,
          longitude: sample.longitude,
        );
      }
    }
  } catch (_) {
    // Bỏ qua nếu thiết bị chưa cấp quyền hoặc đang chạy trong môi trường test.
  }
});

/// Màn hình 3: Đang tuần tra (`/patrol/active`).
class ActivePatrolScreen extends ConsumerWidget {
  const ActivePatrolScreen({super.key});

  Future<void> _confirmAndEndPatrol(
    BuildContext context,
    WidgetRef ref,
    String patrolId,
  ) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text(AppStringsVi.endPatrolDialogTitle),
        content: const Text(AppStringsVi.endPatrolDialogBody),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text(AppStringsVi.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.errorRed),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text(AppStringsVi.confirmEnd),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final PatrolSessionEntity? ended =
        await ref.read(patrolControllerProvider.notifier).endPatrol(patrolId);
    if (ended != null && context.mounted) {
      context.go('/patrol/summary?patrolId=${ended.id}');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<PatrolSessionEntity?> ongoingAsync =
        ref.watch(ongoingPatrolStreamProvider);
    final ActivePatrolTelemetryState? telemetry =
        ref.watch(activePatrolTelemetryProvider);
    final PatrolControllerState controllerState =
        ref.watch(patrolControllerProvider);

    final PatrolSessionEntity? session = ongoingAsync.value;
    if (ongoingAsync.isLoading && session == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (session == null) {
      return Scaffold(
        appBar: AppBar(title: const Text(AppStringsVi.screenActivePatrolTitle)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Text(
                  'Hiện không có phiên tuần tra nào đang hoạt động.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => context.go('/home'),
                  child: const Text(AppStringsVi.routeBackHomeButton),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final List<GpsPointEntity> gpsPoints =
        ref.watch(patrolGpsPointsStreamProvider(session.id)).value ??
            const <GpsPointEntity>[];
    final List<PatrolPhotoEntity> photos =
        ref.watch(patrolPhotosStreamProvider(session.id)).value ??
            const <PatrolPhotoEntity>[];
    final ReferenceRouteEntity? refRoute =
        ref.watch(activeReferenceRouteProvider);
    final List<ReferenceWaypointEntity> refWaypoints =
        ref.watch(activeReferenceWaypointsProvider);

    final bool isActive = session.status == 'active';
    final double totalDistanceM =
        telemetry?.totalDistanceM ?? session.totalDistanceM;
    final int activeDurationSec =
        telemetry?.activeDurationSec ?? session.activeDurationSec;
    final int pendingGpsCount =
        ref.watch(pendingGpsCountStreamProvider(session.id)).value ?? 0;

    final List<MapTrackPoint> trackPoints = gpsPoints
        .map(
          (GpsPointEntity p) => MapTrackPoint(
            latitude: p.latitude,
            longitude: p.longitude,
            segmentIndex: p.segmentIndex,
            sequenceNo: p.sequenceNo,
            timestamp: p.timestamp,
            accuracyMeters: p.accuracy,
          ),
        )
        .toList(growable: false);

    final List<MapPhotoPin> photoPins = photos
        .map(
          (PatrolPhotoEntity ph) => MapPhotoPin(
            id: ph.id,
            latitude: ph.latitude,
            longitude: ph.longitude,
            capturedAt: ph.capturedAt,
            note: ph.note,
            localFilePath: ph.localFilePath,
            syncStatus: ph.syncStatus.storageValue,
          ),
        )
        .toList(growable: false);

    final LatLngPoint? initialDevicePos =
        ref.watch(initialDevicePositionProvider).asData?.value;
    final LatLngPoint? liveDisplayPos = isActive
        ? ref.watch(liveDisplayLocationStreamProvider).asData?.value
        : null;

    final LatLngPoint? currentLocation = liveDisplayPos ??
        (telemetry?.latestPoint != null
            ? LatLngPoint(
                latitude: telemetry!.latestPoint!.latitude,
                longitude: telemetry.latestPoint!.longitude,
              )
            : (gpsPoints.isNotEmpty
                ? LatLngPoint(
                    latitude: gpsPoints.last.latitude,
                    longitude: gpsPoints.last.longitude,
                  )
                : initialDevicePos));

    return Scaffold(
      appBar: AppBar(
        title: Text('${AppStringsVi.screenActivePatrolTitle} • ${session.routeCode}'),
        actions: <Widget>[
          IconButton(
            tooltip: AppStringsVi.screenPhotoManagerTitle,
            icon: const Icon(Icons.photo_library_outlined),
            onPressed: () =>
                context.push('/patrol/photos?patrolId=${session.id}'),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          // Thanh thông số trực tiếp
          Container(
            width: double.infinity,
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: (isActive
                                ? AppTheme.statusSyncedGreen
                                : AppTheme.statusPausedSlate)
                            .withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        isActive
                            ? AppStringsVi.gpsRecordingStatus
                            : AppStringsVi.gpsPausedStatus,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: isActive
                              ? AppTheme.statusSyncedGreen
                              : AppTheme.statusPausedSlate,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Chờ đồng bộ: $pendingGpsCount tọa độ',
                        textAlign: TextAlign.end,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    _MetricChip(
                      label: 'Quãng đường',
                      value: ViFormatters.formatDistance(totalDistanceM),
                    ),
                    _MetricChip(
                      label: 'Thời gian',
                      value: ViFormatters.formatDuration(activeDurationSec),
                    ),
                    _MetricChip(
                      label: 'Độ chính xác GPS',
                      value: ViFormatters.formatAccuracy(
                        telemetry?.currentAccuracyM,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // Bản đồ lộ trình
          Expanded(
            child: PatrolMapView(
              referenceRoute: refRoute,
              referenceWaypoints: refWaypoints,
              trackPoints: trackPoints,
              photoPins: photoPins,
              currentLocation: currentLocation,
              centerOnCurrentLocationOnInit: true,
              followCurrentLocation: isActive,
              smoothTrackPolyline: true,
            ),
          ),
          // Điều khiển đồng bộ ảnh & Nút tác vụ
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  PhotoSyncBar(patrolId: session.id),
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: controllerState.isBusy
                              ? null
                              : () {
                                  final PatrolController ctrl = ref.read(
                                    patrolControllerProvider.notifier,
                                  );
                                  if (isActive) {
                                    ctrl.pausePatrol(session.id);
                                  } else {
                                    ctrl.resumePatrol(session.id);
                                  }
                                },
                          icon: Icon(
                            isActive
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                          ),
                          label: Text(
                            isActive
                                ? AppStringsVi.pausePatrolButton
                                : AppStringsVi.resumePatrolButton,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => context.push(
                            '/patrol/camera?patrolId=${session.id}',
                          ),
                          icon: const Icon(Icons.camera_alt_rounded),
                          label: const Text(AppStringsVi.capturePhotoButton),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.errorRed,
                      ),
                      onPressed: controllerState.isBusy
                          ? null
                          : () => _confirmAndEndPatrol(
                                context,
                                ref,
                                session.id,
                              ),
                      icon: const Icon(Icons.stop_circle_outlined),
                      label: const Text(AppStringsVi.endPatrolButton),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricChip extends StatelessWidget {
  const _MetricChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: Theme.of(context).textTheme.bodyMedium),
        Text(
          value,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}
