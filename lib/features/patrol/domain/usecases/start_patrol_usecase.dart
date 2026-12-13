import '../constants/patrol_strings_vi.dart';
import '../entities/patrol_session_entity.dart';
import '../repositories/i_patrol_repository.dart';
import '../services/i_patrol_tracking_gateway.dart';

/// Ca sử dụng: Bắt đầu một phiên tuần tra cáp quang mới.
class StartPatrolUseCase {
  StartPatrolUseCase({
    required this._repository,
    required this._trackingGateway,
  });

  final IPatrolRepository _repository;
  final IPatrolTrackingGateway _trackingGateway;

  Future<PatrolSessionEntity> call(StartPatrolInput input) async {
    final String routeCode = input.routeCode.trim();
    if (routeCode.isEmpty) {
      throw const PatrolDomainException(
        PatrolStringsVi.routeCodeRequiredError,
        code: 'route_code_required',
      );
    }

    final PatrolSessionEntity? existing = await _repository.getOngoingSession();
    if (existing != null) {
      throw const PatrolDomainException(
        PatrolStringsVi.activePatrolAlreadyExistsError,
        code: 'ongoing_patrol_exists',
      );
    }

    final LocationPermissionState permission =
        await _trackingGateway.ensureTrackingPermissions();
    switch (permission) {
      case LocationPermissionState.serviceDisabled:
        throw const PatrolDomainException(
          PatrolStringsVi.locationServiceDisabledError,
          code: 'location_service_disabled',
        );
      case LocationPermissionState.denied:
        throw const PatrolDomainException(
          PatrolStringsVi.locationPermissionDeniedError,
          code: 'location_permission_denied',
        );
      case LocationPermissionState.deniedForever:
        throw const PatrolDomainException(
          PatrolStringsVi.locationPermissionDeniedForeverError,
          code: 'location_permission_denied_forever',
        );
      case LocationPermissionState.grantedAlways:
      case LocationPermissionState.grantedWhileInUse:
        break;
    }

    final PatrolSessionEntity session = await _repository.createAndStartSession(
      StartPatrolInput(
        routeCode: routeCode,
        patrolName: input.patrolName,
        initialNote: input.initialNote,
        referenceRouteId: input.referenceRouteId,
        referenceRouteName: input.referenceRouteName,
        startedAtUtc: input.startedAtUtc,
      ),
    );

    try {
      await _trackingGateway.saveTrackingRunAnchor(
        runStartedAtUtc: session.startedAt.toUtc(),
        baseActiveDurationSec: 0,
      );
      await _trackingGateway.startTracking(session);
    } catch (_) {
      await _trackingGateway.clearTrackingRunAnchor();
      await _repository.abortUnstartedSession(session.id);
      throw const PatrolDomainException(
        PatrolStringsVi.foregroundServiceStartFailedError,
        code: 'foreground_service_start_failed',
      );
    }

    _repository.triggerBackgroundSync();
    return session;
  }
}
