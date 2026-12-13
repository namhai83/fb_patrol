import 'package:fiber_patrol/core/sync/domain/entities/sync_models.dart';

export 'package:fiber_patrol/core/sync/domain/entities/sync_models.dart'
    show PatrolSessionEntity;

/// Trạng thái vòng đời của phiên tuần tra trong SQLite SSOT.
enum PatrolSessionStatus {
  active('active'),
  paused('paused'),
  endedLocal('ended_local'),
  completed('completed');

  const PatrolSessionStatus(this.storageValue);

  final String storageValue;

  bool get isOngoing =>
      this == PatrolSessionStatus.active || this == PatrolSessionStatus.paused;

  static PatrolSessionStatus fromStorageValue(String value) {
    for (final PatrolSessionStatus status in PatrolSessionStatus.values) {
      if (status.storageValue == value) {
        return status;
      }
    }
    return PatrolSessionStatus.active;
  }
}

/// Trạng thái đồng bộ dữ liệu cục bộ của phiên tuần tra / điểm GPS.
enum PatrolSyncStatus {
  pending('pending'),
  syncing('syncing'),
  synced('synced'),
  failed('failed');

  const PatrolSyncStatus(this.storageValue);

  final String storageValue;

  static PatrolSyncStatus fromStorageValue(String value) {
    for (final PatrolSyncStatus status in PatrolSyncStatus.values) {
      if (status.storageValue == value) {
        return status;
      }
    }
    return PatrolSyncStatus.pending;
  }
}

/// Dữ liệu đầu vào khi kỹ thuật viên bắt đầu một đợt tuần tra mới.
class StartPatrolInput {
  const StartPatrolInput({
    required this.routeCode,
    this.patrolName,
    this.initialNote,
    this.referenceRouteId,
    this.referenceRouteName,
    this.startedAtUtc,
  });

  final String routeCode;
  final String? patrolName;
  final String? initialNote;
  final String? referenceRouteId;
  final String? referenceRouteName;
  final DateTime? startedAtUtc;
}

/// Kết quả phân nhánh khi khôi phục phiên tuần tra chưa kết thúc lúc mở app.
enum PatrolRecoveryOutcome {
  none,
  attachedRunningActive,
  restartedDeadActive,
  restoredPaused,
  pendingEndedLocalSummary,
}

/// Kết quả trả về của quy trình khôi phục phiên tuần tra sau Crash / OS Kill.
class PatrolRecoveryResult {
  const PatrolRecoveryResult({
    required this.outcome,
    this.session,
    this.nextSequenceNo = 1,
    this.bannerMessageVi,
  });

  const PatrolRecoveryResult.none()
      : outcome = PatrolRecoveryOutcome.none,
        session = null,
        nextSequenceNo = 1,
        bannerMessageVi = null;

  final PatrolRecoveryOutcome outcome;
  final PatrolSessionEntity? session;
  final int nextSequenceNo;
  final String? bannerMessageVi;

  bool get hasRecoveredSession => outcome != PatrolRecoveryOutcome.none;
}

/// Ngoại lệ miền nghiệp vụ Tuần tra (Pure Dart, kèm thông báo tiếng Việt).
class PatrolDomainException implements Exception {
  const PatrolDomainException(this.messageVi, {this.code});

  final String messageVi;
  final String? code;

  @override
  String toString() => 'PatrolDomainException(code: $code, messageVi: $messageVi)';
}

/// Tiện ích mở rộng trên thực thể [PatrolSessionEntity] từ `core/sync`.
extension PatrolSessionEntityX on PatrolSessionEntity {
  PatrolSessionStatus get lifecycleStatus =>
      PatrolSessionStatus.fromStorageValue(status);

  PatrolSyncStatus get patrolSyncStatus =>
      PatrolSyncStatus.fromStorageValue(syncStatus);

  bool get isOngoing => lifecycleStatus.isOngoing;
  bool get isActive => lifecycleStatus == PatrolSessionStatus.active;
  bool get isPaused => lifecycleStatus == PatrolSessionStatus.paused;
  bool get isEndedLocal => lifecycleStatus == PatrolSessionStatus.endedLocal;
  bool get isCompleted => lifecycleStatus == PatrolSessionStatus.completed;

  PatrolSessionEntity copyWith({
    String? id,
    String? technicianId,
    String? technicianEmail,
    String? technicianName,
    String? routeCode,
    String? patrolName,
    String? initialNote,
    bool clearInitialNote = false,
    String? referenceRouteId,
    bool clearReferenceRouteId = false,
    String? referenceRouteName,
    bool clearReferenceRouteName = false,
    String? status,
    int? gpsIntervalSec,
    double? gpsDistanceFilterM,
    DateTime? startedAt,
    DateTime? pausedAt,
    bool clearPausedAt = false,
    DateTime? endedAt,
    bool clearEndedAt = false,
    int? activeDurationSec,
    double? totalDistanceM,
    int? currentSegmentIndex,
    String? summaryNote,
    bool clearSummaryNote = false,
    DateTime? submittedAt,
    bool clearSubmittedAt = false,
    String? syncStatus,
    String? lastSyncError,
    bool clearLastSyncError = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return PatrolSessionEntity(
      id: id ?? this.id,
      technicianId: technicianId ?? this.technicianId,
      technicianEmail: technicianEmail ?? this.technicianEmail,
      technicianName: technicianName ?? this.technicianName,
      routeCode: routeCode ?? this.routeCode,
      patrolName: patrolName ?? this.patrolName,
      initialNote: clearInitialNote ? null : (initialNote ?? this.initialNote),
      referenceRouteId: clearReferenceRouteId
          ? null
          : (referenceRouteId ?? this.referenceRouteId),
      referenceRouteName: clearReferenceRouteName
          ? null
          : (referenceRouteName ?? this.referenceRouteName),
      status: status ?? this.status,
      gpsIntervalSec: gpsIntervalSec ?? this.gpsIntervalSec,
      gpsDistanceFilterM: gpsDistanceFilterM ?? this.gpsDistanceFilterM,
      startedAt: startedAt ?? this.startedAt,
      pausedAt: clearPausedAt ? null : (pausedAt ?? this.pausedAt),
      endedAt: clearEndedAt ? null : (endedAt ?? this.endedAt),
      activeDurationSec: activeDurationSec ?? this.activeDurationSec,
      totalDistanceM: totalDistanceM ?? this.totalDistanceM,
      currentSegmentIndex: currentSegmentIndex ?? this.currentSegmentIndex,
      summaryNote: clearSummaryNote ? null : (summaryNote ?? this.summaryNote),
      submittedAt: clearSubmittedAt ? null : (submittedAt ?? this.submittedAt),
      syncStatus: syncStatus ?? this.syncStatus,
      lastSyncError:
          clearLastSyncError ? null : (lastSyncError ?? this.lastSyncError),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
