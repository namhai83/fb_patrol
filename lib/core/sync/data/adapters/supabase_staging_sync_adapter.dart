import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../constants/app_strings_vi.dart';
import '../../domain/entities/sync_models.dart';
import '../../domain/repositories/i_sync_repository.dart';
import '../mappers/sync_payload_mapper.dart';

/// Adapter đồng bộ mặc định sử dụng Supabase Staging (PostgreSQL + Storage `patrol-photos`).
class SupabaseStagingSyncAdapter
    implements ISyncRepository, ISyncRemoteStatusProbe {
  SupabaseStagingSyncAdapter({
    required this._client,
    this._mapper = const SyncPayloadMapper(),
  });

  static const String photoBucketName = 'patrol-photos';

  final SupabaseClient? _client;
  final SyncPayloadMapper _mapper;

  SupabaseClient _requireClient() {
    final SupabaseClient? client = _client;
    if (client == null) {
      throw const SyncException(
        statusCode: 503,
        errorCode: 'SUPABASE_NOT_INITIALIZED',
        messageVi: AppStringsVi.syncError503,
        isNetworkError: true,
      );
    }
    return client;
  }

  @override
  Future<bool> pingServer() async {
    final SupabaseClient? client = _client;
    if (client == null || client.auth.currentSession == null) {
      return false;
    }
    try {
      await client
          .from('patrol_sessions')
          .select('id')
          .limit(1)
          .timeout(const Duration(seconds: 5));
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> upsertPatrolSession(PatrolSessionEntity session) async {
    final SupabaseClient client = _requireClient();
    try {
      await client
          .from('patrol_sessions')
          .upsert(_mapper.toStep1SessionJson(session), onConflict: 'id');
    } catch (e) {
      throw _mapError(e);
    }
  }

  @override
  Future<SyncBatchResult> pushGpsPointsBatch({
    required String patrolId,
    required List<GpsPointEntity> points,
  }) async {
    if (points.isEmpty) {
      return SyncBatchResult(
        patrolId: patrolId,
        acceptedIds: const <String>[],
        duplicateIds: const <String>[],
        serverReceivedAt: DateTime.now().toUtc(),
      );
    }

    final SupabaseClient client = _requireClient();
    final String? techId = client.auth.currentUser?.id;
    if (techId == null || techId.isEmpty) {
      throw const SyncException(
        statusCode: 401,
        errorCode: 'UNAUTHORIZED',
        messageVi: AppStringsVi.syncError401,
      );
    }

    try {
      final List<Map<String, dynamic>> rows = points
          .map(
            (GpsPointEntity p) => _mapper.toGpsPointJson(
              p,
              patrolId: patrolId,
              technicianId: techId,
            ),
          )
          .toList(growable: false);

      await client
          .from('gps_points')
          .upsert(rows, onConflict: 'id', ignoreDuplicates: true);

      return SyncBatchResult(
        patrolId: patrolId,
        acceptedIds: points.map((GpsPointEntity p) => p.id).toList(),
        duplicateIds: const <String>[],
        serverReceivedAt: DateTime.now().toUtc(),
      );
    } catch (e) {
      throw _mapError(e);
    }
  }

  @override
  Future<String> uploadPhoto({
    required PatrolPhotoEntity photo,
    void Function(int sentBytes, int totalBytes)? onProgress,
  }) async {
    final SupabaseClient client = _requireClient();
    final File localFile = File(photo.localFilePath);
    if (!await localFile.exists()) {
      throw const SyncException(
        statusCode: 400,
        errorCode: 'MISSING_LOCAL_FILE',
        messageVi: AppStringsVi.syncErrorMissingPhotoFile,
      );
    }

    try {
      final Uint8List bytes = await localFile.readAsBytes();
      onProgress?.call(0, bytes.length);

      final String storagePath = _mapper.supabasePhotoStoragePath(photo);
      await client.storage.from(photoBucketName).uploadBinary(
            storagePath,
            bytes,
            fileOptions: const FileOptions(
              contentType: 'image/jpeg',
              upsert: true,
            ),
          );
      onProgress?.call(bytes.length, bytes.length);

      await client.from('patrol_photos').upsert(
            _mapper.toPhotoMetadataJson(
              photo,
              remoteStoragePath: storagePath,
              includeRemoteStoragePath: true,
            ),
            onConflict: 'id',
          );

      return storagePath;
    } catch (e) {
      throw _mapError(e);
    }
  }

  @override
  Future<ReportSubmitResult> submitCompletedReport({
    required PatrolReportPayload payload,
  }) async {
    final SupabaseClient client = _requireClient();
    try {
      await client
          .from('patrol_reports')
          .upsert(_mapper.toSupabaseReportRow(payload), onConflict: 'patrol_id');

      await client
          .from('patrol_sessions')
          .update(_mapper.toSupabaseCompleteSessionPatch(payload))
          .eq('id', payload.patrolId);

      return ReportSubmitResult(
        patrolId: payload.patrolId,
        reportId: payload.id,
        status: 'completed',
        serverReportCode: null,
        ingestedAt: DateTime.now().toUtc(),
      );
    } catch (e) {
      throw _mapError(e);
    }
  }

  @override
  Future<RemotePatrolState?> fetchRemotePatrolState(String patrolId) async {
    final SupabaseClient client = _requireClient();
    try {
      final Map<String, dynamic>? sessionRow = await client
          .from('patrol_sessions')
          .select('status')
          .eq('id', patrolId)
          .maybeSingle();
      if (sessionRow == null) return null;
      final String? status = sessionRow['status'] as String?;
      if (status == null || status.isEmpty) return null;

      final Map<String, dynamic>? reportRow = await client
          .from('patrol_reports')
          .select('id, server_report_code')
          .eq('patrol_id', patrolId)
          .maybeSingle();

      return RemotePatrolState(
        status: status,
        reportId: reportRow?['id'] as String?,
        serverReportCode: reportRow?['server_report_code'] as String?,
      );
    } catch (e) {
      throw _mapError(e);
    }
  }

  SyncException _mapError(Object error) {
    if (error is SyncException) return error;

    if (error is PostgrestException) {
      final String code = error.code ?? '';
      final String msgLower = error.message.toLowerCase();
      if (code == 'PGRST301' ||
          msgLower.contains('jwt') ||
          msgLower.contains('unauthorized')) {
        return SyncException(
          statusCode: 401,
          errorCode: code.isEmpty ? 'UNAUTHORIZED' : code,
          messageVi: AppStringsVi.syncError401,
          technicalDetail: error.message,
        );
      }
      if (code == '42501') {
        return SyncException(
          statusCode: 409,
          errorCode: 'RLS_CONFLICT',
          messageVi: AppStringsVi.syncError409,
          technicalDetail: error.message,
        );
      }
      if (code == '23505' || code == '22P02' || code == '23514') {
        return SyncException(
          statusCode: 422,
          errorCode: code,
          messageVi: AppStringsVi.syncError422,
          technicalDetail: error.message,
        );
      }
      return SyncException(
        statusCode: 500,
        errorCode: code.isEmpty ? 'POSTGREST_ERROR' : code,
        messageVi: AppStringsVi.syncError500,
        technicalDetail: error.message,
      );
    }

    if (error is StorageException) {
      final int? status = int.tryParse(error.statusCode ?? '');
      if (status == 401 || status == 403) {
        return SyncException(
          statusCode: 401,
          errorCode: error.error ?? 'STORAGE_UNAUTHORIZED',
          messageVi: AppStringsVi.syncError401,
          technicalDetail: error.message,
        );
      }
      if (status == 413) {
        return SyncException(
          statusCode: 413,
          errorCode: 'PHOTO_TOO_LARGE',
          messageVi: AppStringsVi.syncError413Photo,
          technicalDetail: error.message,
        );
      }
      return SyncException(
        statusCode: status ?? 500,
        errorCode: error.error ?? 'STORAGE_ERROR',
        messageVi: status == 400
            ? AppStringsVi.syncError400
            : AppStringsVi.syncError500,
        technicalDetail: error.message,
      );
    }

    if (error is AuthException) {
      return SyncException(
        statusCode: int.tryParse(error.statusCode ?? '') ?? 401,
        errorCode: error.code ?? 'AUTH_ERROR',
        messageVi: AppStringsVi.syncError401,
        technicalDetail: error.message,
      );
    }

    if (error is SocketException ||
        error is TimeoutException ||
        error is HttpException) {
      return SyncException(
        statusCode: 503,
        errorCode: 'NETWORK_ERROR',
        messageVi: AppStringsVi.syncErrorNetwork,
        technicalDetail: error.toString(),
        isNetworkError: true,
      );
    }

    return SyncException(
      statusCode: 500,
      errorCode: 'UNKNOWN_SYNC_ERROR',
      messageVi: AppStringsVi.syncError500,
      technicalDetail: error.toString(),
    );
  }
}
