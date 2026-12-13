import '../entities/sync_models.dart';

/// Trạng thái phiên tuần tra đang lưu trên máy chủ dùng để đối soát khi gặp `409 Conflict`.
class RemotePatrolState {
  const RemotePatrolState({
    required this.status,
    this.reportId,
    this.serverReportCode,
  });

  final String status;
  final String? reportId;
  final String? serverReportCode;
}

/// Giao diện tùy chọn cho các Adapter hỗ trợ truy vấn lại trạng thái phiên từ máy chủ
/// (vd `SupabaseStagingSyncAdapter` qua PostgREST) để đối chiếu `409 Conflict` theo tài liệu 03 §5.4.
abstract interface class ISyncRemoteStatusProbe {
  Future<RemotePatrolState?> fetchRemotePatrolState(String patrolId);
}

/// Giao diện trừu tượng cho mọi Adapter đồng bộ (`SupabaseStagingSyncAdapter` & `DirectServerSyncAdapter`).
///
/// Thuộc tầng Domain Pure Dart: không phụ thuộc Flutter, Drift, Dio hay Supabase SDK.
abstract interface class ISyncRepository {
  Future<bool> pingServer();

  Future<void> upsertPatrolSession(PatrolSessionEntity session);

  Future<SyncBatchResult> pushGpsPointsBatch({
    required String patrolId,
    required List<GpsPointEntity> points,
  });

  Future<String> uploadPhoto({
    required PatrolPhotoEntity photo,
    void Function(int sentBytes, int totalBytes)? onProgress,
  });

  Future<ReportSubmitResult> submitCompletedReport({
    required PatrolReportPayload payload,
  });
}
