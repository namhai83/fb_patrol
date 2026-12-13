import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';

import '../../../constants/app_strings_vi.dart';
import '../../../network/dio_client_factory.dart';
import '../../domain/entities/sync_models.dart';
import '../../domain/repositories/i_sync_repository.dart';
import '../mappers/sync_payload_mapper.dart';

/// Adapter đồng bộ trực tiếp tới REST API Server nội bộ qua [Dio].
class DirectServerSyncAdapter implements ISyncRepository {
  DirectServerSyncAdapter({
    required this._dio,
    this._mapper = const SyncPayloadMapper(),
    this._uuid = const Uuid(),
    this._ownsDio = false,
  });

  final Dio _dio;
  final SyncPayloadMapper _mapper;
  final Uuid _uuid;
  final bool _ownsDio;

  void acquireRunLease() {
    DioClientFactory.acquireDioLease(_dio);
  }

  void releaseRunLease() {
    DioClientFactory.releaseDioLease(_dio, closeIfOwned: _ownsDio);
  }

  void close({bool force = false}) {
    if (_ownsDio) {
      if (DioClientFactory.activeLeaseCount(_dio) > 0) {
        DioClientFactory.disposeManagedDio(_dio);
      } else {
        _dio.close(force: force);
      }
    }
  }

  @override
  Future<bool> pingServer() async {
    try {
      final Response<dynamic> response = await _dio.get<dynamic>(
        '/health',
        options: Options(
          sendTimeout: const Duration(seconds: 5),
          receiveTimeout: const Duration(seconds: 5),
        ),
      );
      if (response.statusCode != 200) return false;
      final Object? data = response.data;
      if (data is Map<String, dynamic>) {
        return data['status'] == 'ok';
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> upsertPatrolSession(PatrolSessionEntity session) async {
    try {
      await _dio.put<Map<String, dynamic>>(
        '/patrols/${session.id}',
        data: _mapper.toStep1SessionJson(session),
        options: Options(
          headers: <String, String>{
            'X-Idempotency-Key': _uuid.v4(),
          },
        ),
      );
    } on DioException catch (e) {
      throw _mapDioError(e);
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

    try {
      final Response<Map<String, dynamic>> response =
          await _dio.post<Map<String, dynamic>>(
        '/patrols/$patrolId/gps-batch',
        data: _mapper.toDirectGpsBatchPayload(
          patrolId: patrolId,
          points: points,
        ),
        options: Options(
          headers: <String, String>{
            'X-Idempotency-Key': _uuid.v4(),
          },
        ),
      );
      final Map<String, dynamic> body =
          response.data ?? const <String, dynamic>{};
      final List<String> acceptedIds = _readStringList(body['accepted_ids']);
      final List<String> duplicateIds = _readStringList(body['duplicate_ids']);
      final String? receivedAtRaw = body['server_received_at'] as String?;

      return SyncBatchResult(
        patrolId: (body['patrol_id'] as String?) ?? patrolId,
        acceptedIds: acceptedIds,
        duplicateIds: duplicateIds,
        serverReceivedAt:
            receivedAtRaw != null ? DateTime.tryParse(receivedAtRaw)?.toUtc() : null,
      );
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  @override
  Future<String> uploadPhoto({
    required PatrolPhotoEntity photo,
    void Function(int sentBytes, int totalBytes)? onProgress,
  }) async {
    final File localFile = File(photo.localFilePath);
    if (!await localFile.exists()) {
      throw const SyncException(
        statusCode: 400,
        errorCode: 'MISSING_LOCAL_FILE',
        messageVi: AppStringsVi.syncErrorMissingPhotoFile,
      );
    }

    try {
      // Tạo FormData mới hoàn toàn cho mỗi lần gọi để retry 401/422 không lỗi
      // finalized MultipartFile.
      final FormData formData = FormData.fromMap(<String, dynamic>{
        'file': await MultipartFile.fromFile(
          photo.localFilePath,
          filename: photo.fileName,
          contentType: DioMediaType('image', 'jpeg'),
        ),
        'metadata': MultipartFile.fromString(
          jsonEncode(_mapper.toPhotoMetadataJson(photo)),
          contentType: DioMediaType('application', 'json'),
        ),
      });

      final Response<Map<String, dynamic>> response =
          await _dio.post<Map<String, dynamic>>(
        '/patrols/${photo.patrolId}/photos',
        data: formData,
        options: Options(
          sendTimeout: DioClientFactory.photoUploadTimeout,
          receiveTimeout: DioClientFactory.photoUploadTimeout,
          headers: <String, String>{
            'X-Idempotency-Key': _uuid.v4(),
          },
        ),
        onSendProgress: onProgress,
      );

      final Map<String, dynamic> body =
          response.data ?? const <String, dynamic>{};
      final String? remotePath = body['remote_storage_path'] as String?;
      if (remotePath == null || remotePath.trim().isEmpty) {
        throw const SyncException(
          statusCode: 500,
          errorCode: 'MISSING_REMOTE_STORAGE_PATH',
          messageVi: AppStringsVi.syncError500,
        );
      }
      return remotePath;
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  @override
  Future<ReportSubmitResult> submitCompletedReport({
    required PatrolReportPayload payload,
  }) async {
    try {
      final Response<Map<String, dynamic>> response =
          await _dio.post<Map<String, dynamic>>(
        '/patrols/${payload.patrolId}/submit',
        data: _mapper.toDirectSubmitPayload(payload),
        options: Options(
          headers: <String, String>{
            'X-Idempotency-Key': _uuid.v4(),
          },
        ),
      );
      final Map<String, dynamic> body =
          response.data ?? const <String, dynamic>{};
      final String? ingestedAtRaw = body['ingested_at'] as String?;
      return ReportSubmitResult(
        patrolId: (body['patrol_id'] as String?) ?? payload.patrolId,
        reportId: (body['report_id'] as String?) ?? payload.id,
        status: (body['status'] as String?) ?? 'completed',
        serverReportCode: body['server_report_code'] as String?,
        ingestedAt:
            ingestedAtRaw != null ? DateTime.tryParse(ingestedAtRaw)?.toUtc() : null,
      );
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  List<String> _readStringList(Object? raw) {
    if (raw is! List<dynamic>) return const <String>[];
    return raw.whereType<String>().toList(growable: false);
  }

  SyncException _mapDioError(DioException e) {
    final int? statusCode = e.response?.statusCode;
    final Object? data = e.response?.data;
    String? errorCode;
    String? serverMessage;

    if (data is Map<String, dynamic>) {
      final Object? errObj = data['error'];
      if (errObj is Map<String, dynamic>) {
        errorCode = errObj['code'] as String?;
        serverMessage = errObj['message'] as String?;
      }
    }

    final bool isNetwork = e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.sendTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.connectionError ||
        e.error is SocketException;

    final String fallbackMessage = switch (statusCode) {
      400 => AppStringsVi.syncError400,
      401 => AppStringsVi.syncError401,
      409 => AppStringsVi.syncError409,
      413 => AppStringsVi.syncError413Photo,
      422 => AppStringsVi.syncError422,
      500 => AppStringsVi.syncError500,
      503 => AppStringsVi.syncError503,
      _ => isNetwork ? AppStringsVi.syncErrorNetwork : AppStringsVi.syncError500,
    };

    return SyncException(
      statusCode: statusCode,
      errorCode: errorCode ?? (isNetwork ? 'NETWORK_ERROR' : 'HTTP_ERROR'),
      messageVi: (serverMessage != null && serverMessage.trim().isNotEmpty)
          ? serverMessage.trim()
          : fallbackMessage,
      technicalDetail: e.message ?? e.toString(),
      isNetworkError: isNetwork,
    );
  }
}
