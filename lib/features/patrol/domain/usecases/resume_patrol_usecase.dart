import '../constants/patrol_strings_vi.dart';
import '../entities/patrol_session_entity.dart';
import '../repositories/i_patrol_repository.dart';
import '../services/i_patrol_tracking_gateway.dart';

/// Ca sử dụng: Tiếp tục phiên tuần tra đã tạm dừng (`paused` -> `active`, tăng `segment_index + 1`).
class ResumePatrolUseCase {
  ResumePatrolUseCase({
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
    if (!session.isPaused) {
      throw const PatrolDomainException(
        PatrolStringsVi.invalidLifecycleTransitionError,
        code: 'invalid_lifecycle_transition',
      );
    }

    final DateTime nowUtc = _clock().toUtc();
    final ({DateTime? runStartedAtUtc, int baseActiveDurationSec}) previousAnchor =
        await _trackingGateway.readTrackingRunAnchor();

    final PatrolSessionEntity updated = await _repository.resumeSession(
      patrolId: patrolId,
      nowUtc: nowUtc,
    );

    try {
      await _trackingGateway.saveTrackingRunAnchor(
        runStartedAtUtc: nowUtc,
        baseActiveDurationSec: updated.activeDurationSec,
      );
      await _trackingGateway.resumeTracking(updated);
    } catch (_) {
      await _repository.restoreSessionLifecycleSnapshot(session);
      try {
        if (previousAnchor.runStartedAtUtc != null) {
          await _trackingGateway.saveTrackingRunAnchor(
            runStartedAtUtc: previousAnchor.runStartedAtUtc!,
            baseActiveDurationSec: previousAnchor.baseActiveDurationSec,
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
