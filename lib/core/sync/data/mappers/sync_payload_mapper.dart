import '../../../database/app_database.dart';
import '../../domain/entities/sync_models.dart';

/// Ánh xạ 1-to-1 giữa các bảng SQLite Drift, Domain Entities, Supabase Staging PostgreSQL
/// và REST JSON của `DirectServerSyncAdapter` theo `03_hop_dong_json_va_luong_webhook.md`.
class SyncPayloadMapper {
  const SyncPayloadMapper();

  String toUtcIso(DateTime dt) => dt.toUtc().toIso8601String();

  DateTime parseUtcDateTime(String raw) {
    return DateTime.parse(raw).toUtc();
  }

  /// Quy tắc kẹp trạng thái ở Bước 1 (`03 §2.6 & §3.4 & §5.3`):
  /// - `'active' | 'ended_local' | 'completed'` -> `'in_progress'`
  /// - `'paused'` -> `'paused'`
  /// Chỉ Bước 4 (`submitCompletedReport`) mới được đặt remote `status = 'completed'`.
  String clampStep1Status(String localStatus) {
    return localStatus == 'paused' ? 'paused' : 'in_progress';
  }

  PatrolSessionEntity patrolSessionFromRow(PatrolSessionRow row) {
    return PatrolSessionEntity(
      id: row.id,
      technicianId: row.technicianId,
      technicianEmail: row.technicianEmail,
      technicianName: row.technicianName,
      routeCode: row.routeCode,
      patrolName: row.patrolName,
      initialNote: row.initialNote,
      referenceRouteId: row.referenceRouteId,
      referenceRouteName: row.referenceRouteName,
      status: row.status,
      gpsIntervalSec: row.gpsIntervalSec,
      gpsDistanceFilterM: row.gpsDistanceFilterM,
      startedAt: parseUtcDateTime(row.startedAt),
      pausedAt: row.pausedAt != null ? parseUtcDateTime(row.pausedAt!) : null,
      endedAt: row.endedAt != null ? parseUtcDateTime(row.endedAt!) : null,
      activeDurationSec: row.activeDurationSec,
      totalDistanceM: row.totalDistanceM,
      currentSegmentIndex: row.currentSegmentIndex,
      summaryNote: row.summaryNote,
      submittedAt:
          row.submittedAt != null ? parseUtcDateTime(row.submittedAt!) : null,
      syncStatus: row.syncStatus,
      lastSyncError: row.lastSyncError,
      createdAt: parseUtcDateTime(row.createdAt),
      updatedAt: parseUtcDateTime(row.updatedAt),
    );
  }

  GpsPointEntity gpsPointFromRow(GpsPointRow row) {
    return GpsPointEntity(
      id: row.id,
      patrolId: row.patrolId,
      sequenceNo: row.sequenceNo,
      segmentIndex: row.segmentIndex,
      latitude: row.latitude,
      longitude: row.longitude,
      altitude: row.altitude,
      accuracy: row.accuracy,
      speed: row.speed,
      timestamp: parseUtcDateTime(row.timestamp),
      syncStatus: row.syncStatus,
      syncedAt: row.syncedAt != null ? parseUtcDateTime(row.syncedAt!) : null,
      createdAt: parseUtcDateTime(row.createdAt),
    );
  }

  PatrolPhotoEntity patrolPhotoFromRow(
    PatrolPhotoRow row, {
    required String technicianId,
  }) {
    return PatrolPhotoEntity(
      id: row.id,
      patrolId: row.patrolId,
      technicianId: technicianId,
      localFilePath: row.localFilePath,
      localFileDeleted: row.localFileDeleted == 1,
      fileName: row.fileName,
      fileSizeBytes: row.fileSizeBytes,
      fileSha256: row.fileSha256,
      remoteStoragePath: row.remoteStoragePath,
      latitude: row.latitude,
      longitude: row.longitude,
      altitude: row.altitude,
      capturedAt: parseUtcDateTime(row.capturedAt),
      watermarkText: row.watermarkText,
      exifWritten: row.exifWritten == 1,
      note: row.note,
      syncStatus: row.syncStatus,
      lastSyncError: row.lastSyncError,
      syncedAt: row.syncedAt != null ? parseUtcDateTime(row.syncedAt!) : null,
      createdAt: parseUtcDateTime(row.createdAt),
    );
  }

  PatrolReportPayload patrolReportPayloadFromRows({
    required PatrolReportRow report,
    required List<PatrolPhotoRow> photos,
  }) {
    final List<PatrolReportPhotoRef> photoRefs = photos
        .where(
          (PatrolPhotoRow p) =>
              p.remoteStoragePath != null && p.remoteStoragePath!.isNotEmpty,
        )
        .map(
          (PatrolPhotoRow p) => PatrolReportPhotoRef(
            id: p.id,
            latitude: p.latitude,
            longitude: p.longitude,
            capturedAt: parseUtcDateTime(p.capturedAt),
            note: p.note,
            remoteStoragePath: p.remoteStoragePath!,
          ),
        )
        .toList(growable: false);

    return PatrolReportPayload(
      id: report.id,
      patrolId: report.patrolId,
      technicianId: report.technicianId,
      technicianEmail: report.technicianEmail,
      technicianName: report.technicianName,
      routeCode: report.routeCode,
      patrolName: report.patrolName,
      initialNote: report.initialNote,
      referenceRouteName: report.referenceRouteName,
      startedAt: parseUtcDateTime(report.startedAt),
      endedAt: parseUtcDateTime(report.endedAt),
      activeDurationSec: report.activeDurationSec,
      totalDistanceM: report.totalDistanceM,
      gpsPointCount: report.gpsPointCount,
      photoCount: report.photoCount,
      summaryNote: report.summaryNote,
      submittedAt: parseUtcDateTime(report.submittedAt),
      photos: photoRefs,
      createdAt: parseUtcDateTime(report.createdAt),
    );
  }

  /// Bước 1 JSON (`public.patrol_sessions` & `PUT /patrols/{patrol_id}`).
  /// Loại bỏ các cột chỉ dùng cục bộ (`reference_route_id`, `sync_status`, `last_sync_error`).
  Map<String, dynamic> toStep1SessionJson(PatrolSessionEntity session) {
    return <String, dynamic>{
      'id': session.id,
      'technician_id': session.technicianId,
      'technician_email': session.technicianEmail,
      'technician_name': session.technicianName,
      'route_code': session.routeCode,
      'patrol_name': session.patrolName,
      'initial_note': session.initialNote,
      'reference_route_name': session.referenceRouteName,
      'status': clampStep1Status(session.status),
      'gps_interval_sec': session.gpsIntervalSec,
      'gps_distance_filter_m': session.gpsDistanceFilterM,
      'started_at': toUtcIso(session.startedAt),
      'paused_at':
          session.pausedAt != null ? toUtcIso(session.pausedAt!) : null,
      'ended_at': session.endedAt != null ? toUtcIso(session.endedAt!) : null,
      'active_duration_sec': session.activeDurationSec,
      'total_distance_m': session.totalDistanceM,
      'current_segment_index': session.currentSegmentIndex,
    };
  }

  Map<String, dynamic> toGpsPointJson(
    GpsPointEntity point, {
    String? patrolId,
    String? technicianId,
  }) {
    return <String, dynamic>{
      'id': point.id,
      'patrol_id': ?patrolId,
      'technician_id': ?technicianId,
      'sequence_no': point.sequenceNo,
      'segment_index': point.segmentIndex,
      'latitude': point.latitude,
      'longitude': point.longitude,
      'altitude': point.altitude,
      'accuracy': point.accuracy,
      'speed': point.speed,
      'timestamp': toUtcIso(point.timestamp),
    };
  }

  Map<String, dynamic> toDirectGpsBatchPayload({
    required String patrolId,
    required List<GpsPointEntity> points,
  }) {
    return <String, dynamic>{
      'patrol_id': patrolId,
      'points': points
          .map((GpsPointEntity p) => toGpsPointJson(p))
          .toList(growable: false),
    };
  }

  /// Đường dẫn Storage bắt buộc cho RLS `patrol-photos`: `<technician_id>/<patrol_id>/<photo_id>.jpg`.
  String supabasePhotoStoragePath(PatrolPhotoEntity photo) {
    return '${photo.technicianId}/${photo.patrolId}/${photo.id}.jpg';
  }

  Map<String, dynamic> toPhotoMetadataJson(
    PatrolPhotoEntity photo, {
    String? remoteStoragePath,
    bool includeRemoteStoragePath = false,
  }) {
    return <String, dynamic>{
      'id': photo.id,
      'patrol_id': photo.patrolId,
      'technician_id': photo.technicianId,
      'file_name': photo.fileName,
      'file_size_bytes': photo.fileSizeBytes,
      'file_sha256': photo.fileSha256.toLowerCase(),
      if (includeRemoteStoragePath)
        'remote_storage_path':
            remoteStoragePath ?? supabasePhotoStoragePath(photo),
      'latitude': photo.latitude,
      'longitude': photo.longitude,
      'altitude': photo.altitude,
      'captured_at': toUtcIso(photo.capturedAt),
      'watermark_text': photo.watermarkText,
      'exif_written': photo.exifWritten,
      'note': photo.note,
    };
  }

  Map<String, dynamic> toSupabaseReportRow(PatrolReportPayload report) {
    return <String, dynamic>{
      'id': report.id,
      'patrol_id': report.patrolId,
      'technician_id': report.technicianId,
      'technician_email': report.technicianEmail,
      'technician_name': report.technicianName,
      'route_code': report.routeCode,
      'patrol_name': report.patrolName,
      'initial_note': report.initialNote,
      'reference_route_name': report.referenceRouteName,
      'started_at': toUtcIso(report.startedAt),
      'ended_at': toUtcIso(report.endedAt),
      'active_duration_sec': report.activeDurationSec,
      'total_distance_m': report.totalDistanceM,
      'gps_point_count': report.gpsPointCount,
      'photo_count': report.photoCount,
      'summary_note': report.summaryNote,
      'submitted_at': toUtcIso(report.submittedAt),
    };
  }

  Map<String, dynamic> toSupabaseCompleteSessionPatch(
    PatrolReportPayload report,
  ) {
    return <String, dynamic>{
      'status': 'completed',
      'ended_at': toUtcIso(report.endedAt),
      'active_duration_sec': report.activeDurationSec,
      'total_distance_m': report.totalDistanceM,
      'summary_note': report.summaryNote,
      'submitted_at': toUtcIso(report.submittedAt),
      'gps_point_count': report.gpsPointCount,
      'photo_count': report.photoCount,
    };
  }

  Map<String, dynamic> toDirectSubmitPayload(PatrolReportPayload report) {
    return <String, dynamic>{
      ...toSupabaseReportRow(report),
      'photos': report.photos
          .map(
            (PatrolReportPhotoRef p) => <String, dynamic>{
              'id': p.id,
              'latitude': p.latitude,
              'longitude': p.longitude,
              'captured_at': toUtcIso(p.capturedAt),
              'note': p.note,
              'remote_storage_path': p.remoteStoragePath,
            },
          )
          .toList(growable: false),
    };
  }
}
