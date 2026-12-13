import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/gps_point_entity.dart';
import '../../domain/entities/patrol_session_entity.dart';
import 'patrol_session_provider.dart';

/// Trạng thái telemetry trực tiếp cho màn hình Tuần tra đang hoạt động (`ActivePatrolScreen`).
class ActivePatrolTelemetryState {
  const ActivePatrolTelemetryState({
    required this.patrolId,
    required this.routeCode,
    required this.patrolName,
    required this.status,
    required this.currentSegmentIndex,
    required this.totalDistanceM,
    required this.activeDurationSec,
    required this.pointCount,
    required this.pendingGpsCount,
    this.latestPoint,
    this.currentAccuracyM,
    this.currentSpeedMps,
    this.recoveryBannerMessageVi,
  });

  final String patrolId;
  final String routeCode;
  final String patrolName;
  final String status;
  final int currentSegmentIndex;
  final double totalDistanceM;
  final int activeDurationSec;
  final int pointCount;
  final int pendingGpsCount;
  final GpsPointEntity? latestPoint;
  final double? currentAccuracyM;
  final double? currentSpeedMps;
  final String? recoveryBannerMessageVi;

  bool get isActive => status == PatrolSessionStatus.active.storageValue;
  bool get isPaused => status == PatrolSessionStatus.paused.storageValue;

  ActivePatrolTelemetryState copyWith({
    String? status,
    int? currentSegmentIndex,
    double? totalDistanceM,
    int? activeDurationSec,
    int? pointCount,
    int? pendingGpsCount,
    GpsPointEntity? latestPoint,
    double? currentAccuracyM,
    double? currentSpeedMps,
    String? recoveryBannerMessageVi,
  }) {
    return ActivePatrolTelemetryState(
      patrolId: patrolId,
      routeCode: routeCode,
      patrolName: patrolName,
      status: status ?? this.status,
      currentSegmentIndex: currentSegmentIndex ?? this.currentSegmentIndex,
      totalDistanceM: totalDistanceM ?? this.totalDistanceM,
      activeDurationSec: activeDurationSec ?? this.activeDurationSec,
      pointCount: pointCount ?? this.pointCount,
      pendingGpsCount: pendingGpsCount ?? this.pendingGpsCount,
      latestPoint: latestPoint ?? this.latestPoint,
      currentAccuracyM: currentAccuracyM ?? this.currentAccuracyM,
      currentSpeedMps: currentSpeedMps ?? this.currentSpeedMps,
      recoveryBannerMessageVi:
          recoveryBannerMessageVi ?? this.recoveryBannerMessageVi,
    );
  }
}

/// Notifier tổng hợp dữ liệu từ Drift SSOT + luồng telemetry nền + bộ đếm giây khi `active`.
class ActivePatrolTelemetryNotifier
    extends Notifier<ActivePatrolTelemetryState?> {
  StreamSubscription<LivePatrolTelemetry>? _telemetrySub;
  Timer? _activeTimer;
  LivePatrolTelemetry? _latestLiveEvent;
  DateTime? _activeTickAnchorUtc;
  int _activeTickBaseSec = 0;
  String? _trackedPatrolId;
  String? _trackedStatus;

  @override
  ActivePatrolTelemetryState? build() {
    _telemetrySub ??=
        ref.read(patrolTrackingGatewayProvider).watchTelemetry().listen(
      (LivePatrolTelemetry event) {
        if (!ref.mounted) return;
        if (_trackedPatrolId != event.patrolId) return;
        _latestLiveEvent = event;
        final ActivePatrolTelemetryState? current = state;
        if (current != null) {
          final int nextDuration = math.max(
            current.activeDurationSec,
            event.activeDurationSec,
          );
          final double nextDistance = math.max(
            current.totalDistanceM,
            event.totalDistanceM,
          );
          state = current.copyWith(
            totalDistanceM: nextDistance,
            activeDurationSec: nextDuration,
            currentAccuracyM: event.accuracy,
            currentSpeedMps: event.speed,
          );
        }
      },
      onError: (Object _, StackTrace _) {},
    );

    ref.onDispose(() {
      _stopTimer();
      unawaited(_telemetrySub?.cancel());
      _telemetrySub = null;
    });

    final AsyncValue<PatrolSessionEntity?> ongoingAsync =
        ref.watch(ongoingPatrolStreamProvider);
    final PatrolSessionEntity? session = ongoingAsync.value;
    if (session == null) {
      _trackedPatrolId = null;
      _trackedStatus = null;
      _latestLiveEvent = null;
      _activeTickAnchorUtc = null;
      _activeTickBaseSec = 0;
      _stopTimer();
      return null;
    }

    final List<GpsPointEntity> points =
        ref.watch(patrolGpsPointsStreamProvider(session.id)).value ??
            const <GpsPointEntity>[];
    final int pendingCount =
        ref.watch(pendingGpsCountStreamProvider(session.id)).value ?? 0;
    final String? recoveryBanner = ref.watch(
      patrolControllerProvider.select(
        (PatrolControllerState s) => s.recoveryBannerMessageVi,
      ),
    );

    final GpsPointEntity? latestPoint = points.isNotEmpty ? points.last : null;
    final LivePatrolTelemetry? liveEvent =
        (_latestLiveEvent != null && _latestLiveEvent!.patrolId == session.id)
            ? _latestLiveEvent
            : null;

    if (_trackedPatrolId != session.id || _trackedStatus != session.status) {
      _trackedPatrolId = session.id;
      _trackedStatus = session.status;
      if (session.isActive) {
        _activeTickBaseSec = session.activeDurationSec;
        _activeTickAnchorUtc = DateTime.now().toUtc();
      } else {
        _activeTickAnchorUtc = null;
        _activeTickBaseSec = session.activeDurationSec;
      }
    } else if (session.isActive) {
      if (_activeTickAnchorUtc == null ||
          session.activeDurationSec > _activeTickBaseSec) {
        _activeTickBaseSec = session.activeDurationSec;
        _activeTickAnchorUtc = DateTime.now().toUtc();
      }
    }

    if (session.isActive) {
      _ensureTimerRunning();
    } else {
      _stopTimer();
    }

    final int effectiveDurationSec = _computeDisplayDurationSec(session);

    return ActivePatrolTelemetryState(
      patrolId: session.id,
      routeCode: session.routeCode,
      patrolName: session.patrolName,
      status: session.status,
      currentSegmentIndex: session.currentSegmentIndex,
      totalDistanceM: liveEvent != null
          ? math.max(session.totalDistanceM, liveEvent.totalDistanceM)
          : session.totalDistanceM,
      activeDurationSec: effectiveDurationSec,
      pointCount: points.length,
      pendingGpsCount: pendingCount,
      latestPoint: latestPoint,
      currentAccuracyM: liveEvent?.accuracy ?? latestPoint?.accuracy,
      currentSpeedMps: liveEvent?.speed ?? latestPoint?.speed,
      recoveryBannerMessageVi: recoveryBanner,
    );
  }

  int _computeDisplayDurationSec(PatrolSessionEntity session) {
    final int liveDuration =
        (_latestLiveEvent != null && _latestLiveEvent!.patrolId == session.id)
            ? _latestLiveEvent!.activeDurationSec
            : 0;
    final int floor = math.max(session.activeDurationSec, liveDuration);
    if (!session.isActive || _activeTickAnchorUtc == null) {
      return floor;
    }
    final int elapsed =
        math.max(0, DateTime.now().toUtc().difference(_activeTickAnchorUtc!).inSeconds);
    return math.max(floor, _activeTickBaseSec + elapsed);
  }

  void _ensureTimerRunning() {
    if (_activeTimer != null) return;
    _activeTimer = Timer.periodic(const Duration(seconds: 1), (Timer _) {
      if (!ref.mounted) {
        _stopTimer();
        return;
      }
      final ActivePatrolTelemetryState? current = state;
      if (current == null || !current.isActive || _activeTickAnchorUtc == null) {
        _stopTimer();
        return;
      }
      final int elapsed = math.max(
        0,
        DateTime.now().toUtc().difference(_activeTickAnchorUtc!).inSeconds,
      );
      final int nextSec = math.max(
        current.activeDurationSec,
        _activeTickBaseSec + elapsed,
      );
      if (nextSec != current.activeDurationSec) {
        state = current.copyWith(activeDurationSec: nextSec);
      }
    });
  }

  void _stopTimer() {
    _activeTimer?.cancel();
    _activeTimer = null;
  }
}

/// Provider telemetry trực tiếp cho màn hình Tuần tra (autoDispose, explicit Riverpod 3).
final activePatrolTelemetryProvider = NotifierProvider.autoDispose<
    ActivePatrolTelemetryNotifier, ActivePatrolTelemetryState?>(
  ActivePatrolTelemetryNotifier.new,
);
