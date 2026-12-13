import 'dart:async';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/config/sync_modes.dart';
import '../../../../core/database/app_database.dart';
import '../../domain/constants/camera_strings_vi.dart';
import '../../domain/entities/patrol_photo_entity.dart';
import '../../domain/entities/photo_capture_models.dart';
import '../../domain/repositories/i_camera_repository.dart';
import '../../domain/services/i_exif_writer_service.dart';
import '../../domain/services/i_photo_gps_fix_resolver.dart';
import '../../domain/services/i_photo_storage_service.dart';
import '../../domain/services/i_watermark_processor.dart';

/// Triển khai lưu trữ ảnh hiện trường Offline-First:
/// Chặn Null Island -> Watermark (Isolate.run) -> Lưu Documents -> Ghi EXIF -> Tính SHA-256 sau EXIF ->
/// Ghi SQLite `patrol_photos` + enqueue `sync_outbox` trong 1 transaction -> Tự động đồng bộ nếu `auto`.
class CameraRepositoryImpl implements ICameraRepository {
  CameraRepositoryImpl({
    required AppDatabase database,
    required this._gpsFixResolver,
    required this._watermarkProcessor,
    required this._exifWriterService,
    required this._storageService,
    required this._readPhotoSyncMode,
    this._onAutoSyncRequested,
    String Function()? uuidGenerator,
    DateTime Function()? nowUtcProvider,
  })  : _db = database,
        _uuidGenerator = uuidGenerator ?? _defaultUuid,
        _nowUtcProvider = nowUtcProvider ?? _defaultNowUtc;

  final AppDatabase _db;
  final IPhotoGpsFixResolver _gpsFixResolver;
  final IWatermarkProcessor _watermarkProcessor;
  final IExifWriterService _exifWriterService;
  final IPhotoStorageService _storageService;
  final PhotoSyncMode Function() _readPhotoSyncMode;
  final Future<void> Function(String patrolId)? _onAutoSyncRequested;
  final String Function() _uuidGenerator;
  final DateTime Function() _nowUtcProvider;

  @override
  Stream<List<PatrolPhotoEntity>> watchPhotosForPatrol(String patrolId) {
    return _db.patrolPhotoDao
        .watchPhotosForPatrol(patrolId)
        .map((List<PatrolPhotoRow> rows) => rows.map(_mapRow).toList());
  }

  @override
  Future<List<PatrolPhotoEntity>> getPhotosForPatrol(String patrolId) async {
    final List<PatrolPhotoRow> rows =
        await _db.patrolPhotoDao.getPhotosForPatrol(patrolId);
    return rows.map(_mapRow).toList(growable: false);
  }

  @override
  Stream<int> watchPendingPhotoCount(String patrolId) {
    return _db.patrolPhotoDao.watchPendingPhotoCount(patrolId);
  }

  @override
  Future<int> countPendingPhotosForPatrol(
    String patrolId, {
    bool includeFailed = true,
  }) {
    return _db.patrolPhotoDao.countPendingPhotosForPatrol(
      patrolId,
      includeFailed: includeFailed,
    );
  }

  @override
  Future<PatrolPhotoEntity> captureAndSavePhoto({
    required String patrolId,
    required Uint8List sourceJpegBytes,
    PhotoGpsFix? liveFix,
    String? note,
  }) async {
    final PatrolSessionRow? session =
        await _db.patrolSessionDao.getById(patrolId);
    if (session == null) {
      throw const PatrolSessionMissingException();
    }

    final PhotoGpsFix? resolvedFix = await _gpsFixResolver.resolveFix(
      patrolId: patrolId,
      liveFix: liveFix,
    );
    if (resolvedFix == null || !resolvedFix.isValid) {
      throw const MissingValidGpsFixException(
        CameraStringsVi.zeroGpsFixWarning,
      );
    }

    final DateTime capturedAtUtc = _nowUtcProvider().toUtc();
    final DateTime createdAtUtc = capturedAtUtc;
    final PhotoGpsFix captureExifFix = PhotoGpsFix(
      latitude: resolvedFix.latitude,
      longitude: resolvedFix.longitude,
      altitude: resolvedFix.altitude,
      accuracy: resolvedFix.accuracy,
      capturedAt: capturedAtUtc,
      source: resolvedFix.source,
    );

    final ({Uint8List jpegBytes, String watermarkText}) watermarked =
        await _watermarkProcessor.applyWatermark(
      sourceJpegBytes: sourceJpegBytes,
      payload: WatermarkPayload(
        latitude: captureExifFix.latitude,
        longitude: captureExifFix.longitude,
        capturedAt: capturedAtUtc,
      ),
    );

    final String photoId = _uuidGenerator();
    final String fileName = '$photoId.jpg';
    final String filePath = await _storageService.resolvePhotoFilePath(
      patrolId: patrolId,
      photoId: photoId,
    );

    await _storageService.writePhotoBytes(
      filePath: filePath,
      bytes: watermarked.jpegBytes,
    );

    try {
      final bool exifOk = await _exifWriterService.writeExif(
        jpegFilePath: filePath,
        gpsFix: captureExifFix,
      );

      // Tính dung lượng và mã băm SHA-256 SAU KHI ghi EXIF để khớp 100% byte trên đĩa.
      final ({int fileSizeBytes, String fileSha256}) integrity =
          await _storageService.measureFileIntegrity(filePath);

      final String? normalizedNote =
          (note != null && note.trim().isNotEmpty) ? note.trim() : null;
      final String capturedAtIso = capturedAtUtc.toIso8601String();
      final String createdAtIso = createdAtUtc.toIso8601String();

      await _db.transaction(() async {
        await _db.patrolPhotoDao.insertPhoto(
          PatrolPhotosCompanion.insert(
            id: photoId,
            patrolId: patrolId,
            localFilePath: filePath,
            localFileDeleted: const Value<int>(0),
            fileName: fileName,
            fileSizeBytes: integrity.fileSizeBytes,
            fileSha256: integrity.fileSha256,
            latitude: captureExifFix.latitude,
            longitude: captureExifFix.longitude,
            altitude: Value<double?>(captureExifFix.altitude),
            capturedAt: capturedAtIso,
            watermarkText: watermarked.watermarkText,
            exifWritten: Value<int>(exifOk ? 1 : 0),
            note: Value<String?>(normalizedNote),
            syncStatus: const Value<String>('pending'),
            createdAt: createdAtIso,
          ),
        );

        await _db.syncOutboxDao.enqueueTask(
          SyncOutboxCompanion.insert(
            id: 'ob_photo_$photoId',
            entityType: 'photo',
            entityId: photoId,
            patrolId: patrolId,
            createdAt: createdAtIso,
            updatedAt: createdAtIso,
          ),
        );
      });

      if (_readPhotoSyncMode() == PhotoSyncMode.auto &&
          _onAutoSyncRequested != null) {
        unawaited(
          _onAutoSyncRequested(patrolId).catchError((Object _, StackTrace _) {}),
        );
      }

      return PatrolPhotoEntity(
        id: photoId,
        patrolId: patrolId,
        localFilePath: filePath,
        localFileDeleted: false,
        fileName: fileName,
        fileSizeBytes: integrity.fileSizeBytes,
        fileSha256: integrity.fileSha256,
        remoteStoragePath: null,
        latitude: captureExifFix.latitude,
        longitude: captureExifFix.longitude,
        altitude: captureExifFix.altitude,
        capturedAt: capturedAtUtc,
        watermarkText: watermarked.watermarkText,
        exifWritten: exifOk,
        note: normalizedNote,
        syncStatus: PhotoItemSyncStatus.pending,
        lastSyncError: null,
        syncedAt: null,
        createdAt: createdAtUtc,
      );
    } catch (_) {
      // Dọn tệp mồ côi nếu ghi SQLite / đo toàn vẹn thất bại sau khi đã tạo file.
      try {
        await _storageService.deleteLocalFileIfExists(filePath);
      } catch (_) {}
      rethrow;
    }
  }

  @override
  Future<ManualPhotoDeleteResult> deleteLocalSyncedPhotos(
    List<String> photoIds, {
    required bool userConfirmed,
  }) async {
    if (!userConfirmed) {
      throw const UnsyncedPhotoDeletionBlockedException(
        CameraStringsVi.manualDeleteConfirmationRequiredError,
      );
    }

    final List<String> uniqueIds = photoIds.toSet().toList(growable: false);
    if (uniqueIds.isEmpty) {
      return const ManualPhotoDeleteResult(
        deletedIds: <String>[],
        skippedUnsyncedIds: <String>[],
        missingFileIds: <String>[],
      );
    }

    final List<String> syncedIdsToMarkDeleted = <String>[];
    final List<String> skippedUnsyncedIds = <String>[];
    final List<String> missingFileIds = <String>[];

    for (final String id in uniqueIds) {
      final PatrolPhotoRow? row = await _db.patrolPhotoDao.getById(id);
      if (row == null) {
        continue;
      }
      if (row.syncStatus != 'synced') {
        skippedUnsyncedIds.add(id);
        continue;
      }

      final bool existed =
          await _storageService.deleteLocalFileIfExists(row.localFilePath);
      if (!existed) {
        missingFileIds.add(id);
      }
      syncedIdsToMarkDeleted.add(id);
    }

    if (syncedIdsToMarkDeleted.isNotEmpty) {
      await _db.patrolPhotoDao.markLocalFilesDeleted(syncedIdsToMarkDeleted);
    }

    final String? warningMessageVi = skippedUnsyncedIds.isNotEmpty
        ? CameraStringsVi.unsyncedPhotoDeleteBlocked(skippedUnsyncedIds.length)
        : null;

    return ManualPhotoDeleteResult(
      deletedIds: List<String>.unmodifiable(syncedIdsToMarkDeleted),
      skippedUnsyncedIds: List<String>.unmodifiable(skippedUnsyncedIds),
      missingFileIds: List<String>.unmodifiable(missingFileIds),
      warningMessageVi: warningMessageVi,
    );
  }

  static PatrolPhotoEntity _mapRow(PatrolPhotoRow row) {
    return PatrolPhotoEntity(
      id: row.id,
      patrolId: row.patrolId,
      localFilePath: row.localFilePath,
      localFileDeleted: row.localFileDeleted == 1,
      fileName: row.fileName,
      fileSizeBytes: row.fileSizeBytes,
      fileSha256: row.fileSha256,
      remoteStoragePath: row.remoteStoragePath,
      latitude: row.latitude,
      longitude: row.longitude,
      altitude: row.altitude,
      capturedAt: DateTime.parse(row.capturedAt).toUtc(),
      watermarkText: row.watermarkText,
      exifWritten: row.exifWritten == 1,
      note: row.note,
      syncStatus: PhotoItemSyncStatus.fromStorageValue(row.syncStatus),
      lastSyncError: row.lastSyncError,
      syncedAt: row.syncedAt != null ? DateTime.parse(row.syncedAt!).toUtc() : null,
      createdAt: DateTime.parse(row.createdAt).toUtc(),
    );
  }

  static String _defaultUuid() => const Uuid().v4();

  static DateTime _defaultNowUtc() => DateTime.now().toUtc();
}
