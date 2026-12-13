import '../entities/gps_point_entity.dart';
import '../entities/patrol_session_entity.dart';

/// Giao diện kho lưu trữ phiên tuần tra & tọa độ GPS trên SQLite SSOT (Pure Dart).
abstract interface class IPatrolRepository {
  Future<PatrolSessionEntity?> getSessionById(String patrolId);
  Stream<PatrolSessionEntity?> watchSessionById(String patrolId);
  Future<PatrolSessionEntity?> getOngoingSession();
  Stream<PatrolSessionEntity?> watchOngoingSession();
  Future<List<PatrolSessionEntity>> getEndedLocalSessions();
  Stream<List<PatrolSessionEntity>> watchHistoryForTechnician(
    String technicianId,
  );
  Stream<List<PatrolSessionEntity>> watchAllHistory();

  Future<List<GpsPointEntity>> getPointsForPatrol(String patrolId);
  Stream<List<GpsPointEntity>> watchPointsForPatrol(String patrolId);
  Stream<int> watchPendingGpsCount(String patrolId);
  Future<({int lastSeq, int lastSeg})> getLastSequenceAndSegment(
    String patrolId,
  );

  Future<PatrolSessionEntity> createAndStartSession(StartPatrolInput input);

  Future<void> abortUnstartedSession(String patrolId);

  Future<PatrolSessionEntity> pauseSession({
    required String patrolId,
    required int activeDurationSec,
    required DateTime nowUtc,
  });

  Future<PatrolSessionEntity> resumeSession({
    required String patrolId,
    required DateTime nowUtc,
  });

  Future<PatrolSessionEntity> endSession({
    required String patrolId,
    required int activeDurationSec,
    required double totalDistanceM,
    required DateTime nowUtc,
  });

  Future<void> recordGpsPoint({
    required String patrolId,
    required GpsSample sample,
    required int sequenceNo,
    required int segmentIndex,
    required double deltaDistanceM,
    required int activeDurationSec,
    DateTime? nowUtc,
  });

  Future<PatrolSessionEntity> incrementSegmentForCrashRecovery({
    required String patrolId,
    required int nextSegmentIndex,
    required int activeDurationSec,
    DateTime? nowUtc,
  });

  Future<void> restoreSessionLifecycleSnapshot(PatrolSessionEntity snapshot);

  void triggerBackgroundSync();
}
