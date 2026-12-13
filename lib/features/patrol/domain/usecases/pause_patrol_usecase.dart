import 'dart:math' as math;

import '../constants/patrol_strings_vi.dart';
import '../entities/patrol_session_entity.dart';
import '../repositories/i_patrol_repository.dart';
import '../services/i_patrol_tracking_gateway.dart';

/// Ca sử dụng: Tạm dừng phiên tuần tra đang hoạt động (`active` -> `paused`).
class PausePatrolUseCase {
  PausePatrolUseCase({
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
    if (!session.isActive) {
      throw const PatrolDomainException(
        PatrolStringsVi.invalidLifecycleTransitionError,
        code: 'invalid_lifecycle_transition',
      );
    }

    final DateTime nowUtc = _clock().toUtc();
    final ({DateTime? runStartedAtUtc, int baseActiveDurationSec}) anchor =
        await _trackingGateway.readTrackingRunAnchor();

    int computedDurationSec = session.activeDurationSec;
    if (anchor.runStartedAtUtc != null) {
      final int elapsedSec = math.max(
        0,
        nowUtc.difference(anchor.runStartedAtUtc!).inSeconds,
      );
      computedDurationSec = math.max(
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
      computedDurationSec = baseSec + elapsedSec;
    }

    final PatrolSessionEntity updated = await _repository.pauseSession(
      patrolId: patrolId,
      activeDurationSec: computedDurationSec,
      nowUtc: nowUtc,
    );

    try {
      await _trackingGateway.saveTrackingRunAnchor(
        runStartedAtUtc: nowUtc,
        baseActiveDurationSec: computedDurationSec,
      );
      await _trackingGateway.pauseTracking(updated);
    } catch (_) {
      await _repository.restoreSessionLifecycleSnapshot(session);
      try {
        if (anchor.runStartedAtUtc != null) {
          await _trackingGateway.saveTrackingRunAnchor(
            runStartedAtUtc: anchor.runStartedAtUtc!,
            baseActiveDurationSec: anchor.baseActiveDurationSec,
          );
        } else {
          await _trackingGateway.clearTrackingRunAnchor();
        }
      } catch (_) {}
      rethrow;
    }

    _repository.triggerBackgroundSync();
    return updated;
  }
}
