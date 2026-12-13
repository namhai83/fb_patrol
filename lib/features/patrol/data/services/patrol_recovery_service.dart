import 'dart:math' as math;

import 'package:fiber_patrol/core/database/app_database.dart';

import '../../domain/constants/patrol_strings_vi.dart';
import '../../domain/entities/gps_point_entity.dart';
import '../../domain/entities/patrol_session_entity.dart';
import '../../domain/repositories/i_patrol_repository.dart';
import '../../domain/services/i_patrol_tracking_gateway.dart';

/// Dịch vụ khôi phục phiên tuần tra chưa kết thúc khi ứng dụng khởi động lại
/// sau sự cố Crash hoặc bị hệ điều hành giải phóng (OS Kill).
class PatrolRecoveryService {
  PatrolRecoveryService({
    required AppDatabase database,
    required this._repository,
    required this._trackingGateway,
    DateTime Function()? clock,
  })  : _db = database,
        _clock = clock ?? (() => DateTime.now().toUtc());

  final AppDatabase _db;
  final IPatrolRepository _repository;
  final IPatrolTrackingGateway _trackingGateway;
  final DateTime Function() _clock;

  Future<PatrolRecoveryResult> recoverOnStartup() async {
    final DateTime nowUtc = _clock().toUtc();
    final String nowIso = nowUtc.toIso8601String();

    // Bước 1: Giải phóng toàn bộ bản ghi kẹt 'syncing' / 'in_progress' về 'pending'.
    await _db.resetAllStuckSyncStates(updatedAt: nowIso);

    final PatrolSessionEntity? ongoing = await _repository.getOngoingSession();
    if (ongoing != null) {
      final ({int lastSeq, int lastSeg}) lastMeta =
          await _repository.getLastSequenceAndSegment(ongoing.id);
      final int nextSequenceNo = lastMeta.lastSeq + 1;

      if (ongoing.isActive) {
        final bool isRunning = await _trackingGateway.isServiceRunning();
        if (isRunning) {
          // Trường hợp 1a: UI Isolate bị giải phóng nhưng Foreground Service vẫn sống.
          return PatrolRecoveryResult(
            outcome: PatrolRecoveryOutcome.attachedRunningActive,
            session: ongoing,
            nextSequenceNo: nextSequenceNo,
            bannerMessageVi: PatrolStringsVi.recoveredActivePatrolNotice,
          );
        }

        // Trường hợp 1b: Foreground Service cũng bị OS kill / crash.
        // Tăng segment_index để không nối thẳng điểm cuối trước khi sập với điểm sau phục hồi.
        final int nextSegmentIndex =
            math.max(ongoing.currentSegmentIndex, lastMeta.lastSeg) + 1;

        int recoveredActiveDurationSec = ongoing.activeDurationSec;
        if (recoveredActiveDurationSec == 0) {
          final List<GpsPointEntity> existingPoints =
              await _repository.getPointsForPatrol(ongoing.id);
          if (existingPoints.isNotEmpty) {
            final int spanFromStart = existingPoints.last.timestamp
                .toUtc()
                .difference(ongoing.startedAt.toUtc())
                .inSeconds;
            recoveredActiveDurationSec = math.max(0, spanFromStart);
          }
        }

        final PatrolSessionEntity updated =
            await _repository.incrementSegmentForCrashRecovery(
          patrolId: ongoing.id,
          nextSegmentIndex: nextSegmentIndex,
          activeDurationSec: recoveredActiveDurationSec,
          nowUtc: nowUtc,
        );

        await _trackingGateway.saveTrackingRunAnchor(
          runStartedAtUtc: nowUtc,
          baseActiveDurationSec: recoveredActiveDurationSec,
        );
        await _trackingGateway.startTracking(updated);

        return PatrolRecoveryResult(
          outcome: PatrolRecoveryOutcome.restartedDeadActive,
          session: updated,
          nextSequenceNo: nextSequenceNo,
          bannerMessageVi: PatrolStringsVi.recoveredActivePatrolNotice,
        );
      }

      if (ongoing.isPaused) {
        // Trường hợp 2: Đang tạm dừng — khôi phục UI, tuyệt đối không ghi GPS sớm.
        final bool isRunning = await _trackingGateway.isServiceRunning();
        if (isRunning) {
          await _trackingGateway.stopTracking();
        }
        return PatrolRecoveryResult(
          outcome: PatrolRecoveryOutcome.restoredPaused,
          session: ongoing,
          nextSequenceNo: nextSequenceNo,
          bannerMessageVi: PatrolStringsVi.recoveredActivePatrolNotice,
        );
      }
    }

    // Trường hợp 3: Đã kết thúc ghi GPS cục bộ nhưng chưa gửi báo cáo tổng hợp.
    final List<PatrolSessionEntity> endedLocal =
        await _repository.getEndedLocalSessions();
    if (endedLocal.isNotEmpty) {
      return PatrolRecoveryResult(
        outcome: PatrolRecoveryOutcome.pendingEndedLocalSummary,
        session: endedLocal.first,
      );
    }

    return const PatrolRecoveryResult.none();
  }
}
