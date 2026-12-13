// ignore_for_file: prefer_initializing_formals
import 'package:uuid/uuid.dart';

import '../../../../core/config/sync_modes.dart';
import '../../../../core/constants/app_strings_vi.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/network/connectivity_monitor.dart';
import '../../../../core/sync/application/sync_coordinator.dart';
import '../../../../core/sync/domain/entities/sync_models.dart';
import '../../domain/entities/patrol_summary_entity.dart';
import '../../domain/repositories/i_report_repository.dart';

class ReportRepositoryImpl implements IReportRepository {
  ReportRepositoryImpl({
    required AppDatabase database,
    required ConnectivityMonitor connectivityMonitor,
    required SyncCoordinator syncCoordinator,
    Uuid uuid = const Uuid(),
  })  : _db = database,
        _connectivity = connectivityMonitor,
        _syncCoordinator = syncCoordinator,
        _uuid = uuid;

  final AppDatabase _db;
  final ConnectivityMonitor _connectivity;
  final SyncCoordinator _syncCoordinator;
  final Uuid _uuid;

  @override
  Future<PatrolSummaryEntity> buildSummaryForPatrol(String patrolId) async {
    final PatrolSessionRow? session =
        await _db.patrolSessionDao.getById(patrolId);
    if (session == null) {
      throw StateError('Không tìm thấy phiên tuần tra ($patrolId).');
    }

    final List<GpsPointRow> points =
        await _db.gpsPointDao.getPointsForPatrol(patrolId);
    final int pendingGpsCount = points
        .where(
          (GpsPointRow p) =>
              p.syncStatus == 'pending' || p.syncStatus == 'failed',
        )
        .length;

    final int photoCount = await _db.patrolPhotoDao.countForPatrol(patrolId);
    final int pendingPhotoCount =
        await _db.patrolPhotoDao.countPendingPhotosForPatrol(patrolId);
    final PatrolReportRow? existingReport =
        await _db.patrolReportDao.getByPatrolId(patrolId);

    return PatrolSummaryEntity(
      patrolId: session.id,
      technicianId: session.technicianId,
      technicianEmail: session.technicianEmail,
      technicianName: session.technicianName,
      routeCode: session.routeCode,
      patrolName: session.patrolName,
      initialNote: session.initialNote,
      referenceRouteId: session.referenceRouteId,
      referenceRouteName: session.referenceRouteName,
      status: session.status,
      startedAt: session.startedAt,
      endedAt: session.endedAt,
      totalDistanceM: session.totalDistanceM,
      activeDurationSec: session.activeDurationSec,
      gpsPointCount: points.length,
      pendingGpsCount: pendingGpsCount,
      photoCount: photoCount,
      pendingPhotoCount: pendingPhotoCount,
      existingSummaryNote: existingReport?.summaryNote ?? session.summaryNote,
      reportSyncStatus: existingReport?.syncStatus,
    );
  }

  @override
  Stream<PatrolReportEntity?> watchReportForPatrol(String patrolId) {
    return _db.patrolReportDao.watchByPatrolId(patrolId).map(
          (PatrolReportRow? row) => row == null ? null : _mapReport(row),
        );
  }

  @override
  Stream<List<PatrolReportEntity>> watchAllReports() {
    return _db.patrolReportDao.watchAllReports().map(
          (List<PatrolReportRow> rows) =>
              rows.map(_mapReport).toList(growable: false),
        );
  }

  @override
  Future<ReportSubmissionResult> submitReport({
    required String patrolId,
    required String? summaryNote,
    bool forceSyncManualPhotos = false,
  }) async {
    final AppSettingsRow settings = await _db.appSettingsDao.getSettings();
    final PhotoSyncMode photoMode =
        PhotoSyncMode.fromStorageValue(settings.photoSyncMode);
    final int pendingPhotoCount =
        await _db.patrolPhotoDao.countPendingPhotosForPatrol(patrolId);
    final bool isOnline = await _connectivity.hasNetworkTransportNow();

    // Khi đang trực tuyến ở chế độ thủ công và còn ảnh chưa đồng bộ: yêu cầu xác nhận
    // "Đồng bộ ảnh & Gửi báo cáo" trước khi chốt gửi.
    if (isOnline &&
        photoMode == PhotoSyncMode.manual &&
        pendingPhotoCount > 0 &&
        !forceSyncManualPhotos) {
      return ReportSubmissionResult(
        outcome: ReportSubmissionOutcome.requiresManualPhotoSyncConfirmation,
        pendingPhotoCount: pendingPhotoCount,
      );
    }

    final String utcNow = DateTime.now().toUtc().toIso8601String();
    final String? trimmedNote =
        (summaryNote == null || summaryNote.trim().isEmpty)
            ? null
            : summaryNote.trim();

    final PatrolReportRow savedRow = await _db.transaction(() async {
      final PatrolReportRow? existingReport =
          await _db.patrolReportDao.getByPatrolId(patrolId);
      final String reportId = existingReport?.id ?? _uuid.v4();

      await _db.patrolSessionDao.updateLifecycleStatus(
        id: patrolId,
        status: 'completed',
        summaryNote: trimmedNote,
        submittedAt: utcNow,
        updatedAt: utcNow,
      );

      final PatrolReportRow report =
          await _db.patrolReportDao.upsertReportFromPatrolSnapshot(
        reportId: reportId,
        patrolId: patrolId,
        summaryNote: trimmedNote,
        utcNow: utcNow,
      );

      await _db.syncOutboxDao.enqueueTask(
        SyncOutboxCompanion.insert(
          id: _uuid.v4(),
          patrolId: patrolId,
          entityType: 'patrol_complete',
          entityId: report.id,
          createdAt: utcNow,
          updatedAt: utcNow,
        ),
      );

      return report;
    });

    if (!isOnline) {
      return ReportSubmissionResult(
        outcome: ReportSubmissionOutcome.savedOfflinePendingSync,
        report: _mapReport(savedRow),
        pendingPhotoCount: pendingPhotoCount,
        messageVi: AppStringsVi.offlineSubmitSavedNotice,
      );
    }

    final SyncRunSummary syncSummary = await _syncCoordinator.syncPending(
      patrolId: patrolId,
      forceManualPhotos: true,
      ignoreBackoff: true,
      checkConnectivity: false,
    );

    final PatrolReportRow? refreshed =
        await _db.patrolReportDao.getByPatrolId(patrolId);
    final PatrolReportEntity entity = _mapReport(refreshed ?? savedRow);

    if (entity.syncStatus == 'synced') {
      return ReportSubmissionResult(
        outcome: ReportSubmissionOutcome.syncedOnline,
        report: entity,
        messageVi: 'Đã gửi báo cáo tuần tra thành công!',
      );
    }

    return ReportSubmissionResult(
      outcome: ReportSubmissionOutcome.syncFailedSavedLocally,
      report: entity,
      messageVi: syncSummary.errorsVi.isNotEmpty
          ? syncSummary.errorsVi.first
          : AppStringsVi.syncErrorNetwork,
    );
  }

  @override
  Future<ReportSubmissionResult> retryReportSync(String patrolId) async {
    final bool isOnline = await _connectivity.hasNetworkTransportNow();
    final PatrolReportRow? existing =
        await _db.patrolReportDao.getByPatrolId(patrolId);
    if (!isOnline) {
      return ReportSubmissionResult(
        outcome: ReportSubmissionOutcome.savedOfflinePendingSync,
        report: existing == null ? null : _mapReport(existing),
        messageVi: AppStringsVi.offlineSubmitSavedNotice,
      );
    }

    final SyncRunSummary syncSummary = await _syncCoordinator.syncPending(
      patrolId: patrolId,
      forceManualPhotos: true,
      ignoreBackoff: true,
      checkConnectivity: false,
    );
    final PatrolReportRow? refreshed =
        await _db.patrolReportDao.getByPatrolId(patrolId);
    final PatrolReportEntity? entity =
        refreshed == null ? null : _mapReport(refreshed);

    if (entity?.syncStatus == 'synced') {
      return ReportSubmissionResult(
        outcome: ReportSubmissionOutcome.syncedOnline,
        report: entity,
        messageVi: 'Đã đồng bộ và gửi báo cáo tuần tra thành công!',
      );
    }

    return ReportSubmissionResult(
      outcome: ReportSubmissionOutcome.syncFailedSavedLocally,
      report: entity,
      messageVi: syncSummary.errorsVi.isNotEmpty
          ? syncSummary.errorsVi.first
          : AppStringsVi.syncErrorNetwork,
    );
  }

  static PatrolReportEntity _mapReport(PatrolReportRow row) {
    return PatrolReportEntity(
      id: row.id,
      patrolId: row.patrolId,
      technicianId: row.technicianId,
      technicianEmail: row.technicianEmail,
      technicianName: row.technicianName,
      routeCode: row.routeCode,
      totalDistanceM: row.totalDistanceM,
      activeDurationSec: row.activeDurationSec,
      gpsPointCount: row.gpsPointCount,
      photoCount: row.photoCount,
      summaryNote: row.summaryNote,
      startedAt: row.startedAt,
      endedAt: row.endedAt,
      submittedAt: row.submittedAt,
      syncStatus: row.syncStatus,
      syncError: null,
    );
  }
}
