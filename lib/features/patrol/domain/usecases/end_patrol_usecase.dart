import 'dart:math' as math;

import 'package:fiber_patrol/core/utils/geo_math.dart';

import '../constants/patrol_strings_vi.dart';
import '../entities/gps_point_entity.dart';
import '../entities/patrol_session_entity.dart';
import '../repositories/i_patrol_repository.dart';
import '../services/i_patrol_tracking_gateway.dart';

/// Ca sử dụng: Kết thúc ghi nhận GPS của phiên tuần tra (`active|paused` -> `ended_local`).
class EndPatrolUseCase {
  EndPatrolUseCase({
    required this._repository,
    required this._trackingGateway,
    DateTime Function()? clock,
  }) : _clock = clock ?? (() => DateTime.now().toUtc());

  final IPatrolRepository _repository;
  final IPatrolTrackingGateway _trackingGateway;
  final DateTime Function() _clock;

  Future<PatrolSessionEntity> call(String patrolId) async {
    final PatrolSessionEntity? session =
        await _repository.getSessionById(patrolId);
    if (session == null) {
      throw const PatrolDomainException(
        PatrolStringsVi.patrolNotFoundError,
        code: 'patrol_not_found',
      );
    }
    if (!session.isOngoing) {
      throw const PatrolDomainException(
        PatrolStringsVi.invalidLifecycleTransitionError,
        code: 'invalid_lifecycle_transition',
      );
    }

    // Dừng dịch vụ ghi nhận chạy ngầm trước để tránh ghi thêm điểm GPS sau ended_local.
    await _trackingGateway.stopTracking();

    final DateTime nowUtc = _clock().toUtc();
    final ({DateTime? runStartedAtUtc, int baseActiveDurationSec}) anchor =
        await _trackingGateway.readTrackingRunAnchor();

    int finalActiveDurationSec = session.activeDurationSec;
    if (session.isActive) {
      if (anchor.runStartedAtUtc != null) {
        final int elapsedSec = math.max(
          0,
          nowUtc.difference(anchor.runStartedAtUtc!).inSeconds,
        );
        finalActiveDurationSec = math.max(
          session.activeDurationSec,
          anchor.baseActiveDurationSec + elapsedSec,
        );
      } else {
        final int baseSec = math.max(
          anchor.baseActiveDurationSec,
          session.activeDurationSec,
        );
        final int elapsedSec = math.max(
          0,
          nowUtc.difference(session.updatedAt.toUtc()).inSeconds,
        );
        finalActiveDurationSec = baseSec + elapsedSec;
      }
    }

    await _trackingGateway.clearTrackingRunAnchor();

    final List<GpsPointEntity> points =
        await _repository.getPointsForPatrol(patrolId);
    final double segmentedDistanceM = GeoMath.segmentedTrackLengthMeters(
      points
          .map(
            (GpsPointEntity p) => (
              segmentIndex: p.segmentIndex,
              latitude: p.latitude,
              longitude: p.longitude,
            ),
          )
          .toList(growable: false),
    );
    final double finalDistanceM =
        points.length >= 2 ? segmentedDistanceM : session.totalDistanceM;

    return _repository.endSession(
      patrolId: patrolId,
      activeDurationSec: finalActiveDurationSec,
      totalDistanceM: finalDistanceM,
      nowUtc: nowUtc,
    );
  }
}
