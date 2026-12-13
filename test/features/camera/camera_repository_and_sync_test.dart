import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:fiber_patrol/core/config/sync_modes.dart';
import 'package:fiber_patrol/core/database/app_database.dart';
import 'package:fiber_patrol/core/sync/application/sync_coordinator.dart';
import 'package:fiber_patrol/core/sync/domain/entities/sync_adapter_type.dart';
import 'package:fiber_patrol/core/sync/domain/entities/sync_models.dart'
    as sync_models;
import 'package:fiber_patrol/core/sync/domain/repositories/i_sync_repository.dart';
import 'package:fiber_patrol/core/utils/sha256_helper.dart';
import 'package:fiber_patrol/features/camera/data/repositories/camera_repository_impl.dart';
import 'package:fiber_patrol/features/camera/data/services/photo_gps_fix_resolver.dart';
import 'package:fiber_patrol/features/camera/data/services/photo_storage_service.dart';
import 'package:fiber_patrol/features/camera/data/services/photo_sync_trigger_impl.dart';
import 'package:fiber_patrol/features/camera/data/services/watermark_processor.dart';
import 'package:fiber_patrol/features/camera/domain/entities/patrol_photo_entity.dart';
import 'package:fiber_patrol/features/camera/domain/entities/photo_capture_models.dart';
import 'package:fiber_patrol/features/camera/domain/services/i_exif_writer_service.dart';
import 'package:fiber_patrol/features/camera/domain/usecases/capture_patrol_photo_usecase.dart';
import 'package:fiber_patrol/features/camera/domain/usecases/delete_local_synced_photos_usecase.dart';
import 'package:fiber_patrol/features/camera/domain/usecases/sync_photos_now_usecase.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;

class _AppendingExifWriter implements IExifWriterService {
  _AppendingExifWriter({this.shouldSucceed = true});

  final bool shouldSucceed;
  final List<String> writtenPaths = <String>[];
  String? preExifSha256;

  @override
  Future<bool> writeExif({
    required String jpegFilePath,
    required PhotoGpsFix gpsFix,
  }) async {
    final File f = File(jpegFilePath);
    preExifSha256 = await Sha256Helper.sha256HexFromFile(f);
    if (!shouldSucceed) {
      return false;
    }
    writtenPaths.add(jpegFilePath);
    final Uint8List current = await f.readAsBytes();
    final BytesBuilder builder = BytesBuilder(copy: false)
      ..add(current)
      ..add(const <int>[0xFF, 0xE1, 0x00, 0x06, 0x45, 0x58, 0x49, 0x46]);
    await f.writeAsBytes(builder.takeBytes(), flush: true);
    return true;
  }
}

class _FakeSyncRepository implements ISyncRepository {
  final List<String> uploadedPhotoIds = <String>[];
  final Set<String> failOncePhotoIds = <String>{};
  Duration uploadDelay = Duration.zero;

  @override
  Future<bool> pingServer() async => true;

  @override
  Future<void> upsertPatrolSession(sync_models.PatrolSessionEntity session) async {}

  @override
  Future<sync_models.SyncBatchResult> pushGpsPointsBatch({
    required String patrolId,
    required List<sync_models.GpsPointEntity> points,
  }) async {
    return sync_models.SyncBatchResult(
      patrolId: patrolId,
      acceptedIds:
          points.map((sync_models.GpsPointEntity p) => p.id).toList(),
      duplicateIds: const <String>[],
    );
  }

  @override
  Future<String> uploadPhoto({
    required sync_models.PatrolPhotoEntity photo,
    void Function(int sentBytes, int totalBytes)? onProgress,
  }) async {
    if (uploadDelay > Duration.zero) {
      await Future<void>.delayed(uploadDelay);
    }
    if (failOncePhotoIds.remove(photo.id)) {
      throw const sync_models.SyncException(
        statusCode: 503,
        errorCode: 'TEMP_FAIL',
        messageVi: 'Lỗi tạm thời khi tải ảnh',
      );
    }
    uploadedPhotoIds.add(photo.id);
    return '${photo.technicianId}/${photo.patrolId}/${photo.id}.jpg';
  }

  @override
  Future<sync_models.ReportSubmitResult> submitCompletedReport({
    required sync_models.PatrolReportPayload payload,
  }) async {
    return sync_models.ReportSubmitResult(
      patrolId: payload.patrolId,
      reportId: payload.id,
      status: 'completed',
    );
  }
}

void main() {
  late AppDatabase db;
  late Directory tempDir;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    tempDir = await Directory.systemTemp.createTemp('fp_cam_repo_test_');
    const String now = '2026-11-30T10:00:00.000Z';
    await db.patrolSessionDao.insertSession(
      PatrolSessionsCompanion.insert(
        id: 'patrol-1',
        technicianId: 'tech-1',
        technicianEmail: 'ktv@vn.vn',
        technicianName: 'Trần Văn B',
        routeCode: 'TUYEN-HCM-09',
        patrolName: 'Tuần tra tuyến HCM-09',
        startedAt: now,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await db.syncOutboxDao.enqueueTask(
      SyncOutboxCompanion.insert(
        id: 'ob_start_patrol-1',
        entityType: 'patrol_start',
        entityId: 'patrol-1',
        patrolId: 'patrol-1',
        createdAt: now,
        updatedAt: now,
      ),
    );
  });

  tearDown(() async {
    await db.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Uint8List makeJpeg({int width = 800, int height = 600}) {
    final img.Image image = img.Image(width: width, height: height);
    img.fill(image, color: img.ColorRgb8(20, 80, 140));
    return Uint8List.fromList(img.encodeJpg(image, quality: 90));
  }

  PhotoGpsFix sampleFix() => PhotoGpsFix(
        latitude: 10.776889,
        longitude: 106.700806,
        altitude: 12.5,
        capturedAt: DateTime.utc(2026, 11, 30, 10, 15, 0),
        source: PhotoGpsFixSource.live,
      );

  test('chụp & lưu ảnh tính SHA-256 + dung lượng SAU KHI ghi EXIF, lưu đúng thư mục Documents và enqueue sync_outbox', () async {
    final _AppendingExifWriter exifWriter = _AppendingExifWriter();
    final PhotoStorageService storage = PhotoStorageService(
      documentsDirectoryProvider: () async => tempDir,
    );
    int counter = 0;
    final CameraRepositoryImpl repo = CameraRepositoryImpl(
      database: db,
      gpsFixResolver: PhotoGpsFixResolver(
        gpsPointDao: db.gpsPointDao,
        lastKnownPositionProvider: () async => null,
      ),
      watermarkProcessor: const WatermarkProcessor(),
      exifWriterService: exifWriter,
      storageService: storage,
      readPhotoSyncMode: () => PhotoSyncMode.manual,
      uuidGenerator: () => 'photo-${++counter}',
      nowUtcProvider: () => DateTime.utc(2026, 11, 30, 10, 15, 0),
    );

    final PatrolPhotoEntity saved = await CapturePatrolPhotoUseCase(repo)(
      patrolId: 'patrol-1',
      sourceJpegBytes: makeJpeg(),
      liveFix: sampleFix(),
      note: 'Đứt dây tại cột 12',
    );

    expect(
      saved.localFilePath,
      p.join(tempDir.path, 'patrol_photos', 'patrol-1', 'photo-1.jpg'),
    );
    expect(saved.exifWritten, isTrue);
    expect(saved.localFileDeleted, isFalse);
    expect(saved.syncStatus, PhotoItemSyncStatus.pending);
    expect(saved.note, 'Đứt dây tại cột 12');

    // Watermark KHÔNG chứa mã tuyến, tên KTV hoặc ghi chú ảnh.
    expect(saved.watermarkText, contains('Vĩ độ: 10.776889 | Kinh độ: 106.700806'));
    expect(saved.watermarkText, isNot(contains('TUYEN-HCM-09')));
    expect(saved.watermarkText, isNot(contains('Trần Văn B')));
    expect(saved.watermarkText, isNot(contains('Đứt dây')));

    // SHA-256 & file_size_bytes phải khớp file SAU KHI ghi EXIF (khác SHA-256 trước EXIF).
    final File diskFile = File(saved.localFilePath);
    expect(await diskFile.exists(), isTrue);
    expect(saved.fileSizeBytes, await diskFile.length());
    final String actualSha = await Sha256Helper.sha256HexFromFile(diskFile);
    expect(saved.fileSha256, actualSha);
    expect(saved.fileSha256, isNot(exifWriter.preExifSha256));

    final List<SyncOutboxRow> outbox =
        await db.syncOutboxDao.getTasksForPatrol('patrol-1');
    expect(
      outbox.any(
        (SyncOutboxRow t) =>
            t.entityType == 'photo' &&
            t.entityId == 'photo-1' &&
            t.status == 'pending',
      ),
      isTrue,
    );
  });

  test('vẫn lưu ảnh an toàn với exif_written = 0 khi ghi EXIF thất bại và ném lỗi khi thiếu patrol_session', () async {
    final _AppendingExifWriter failingExifWriter =
        _AppendingExifWriter(shouldSucceed: false);
    final PhotoStorageService storage = PhotoStorageService(
      documentsDirectoryProvider: () async => tempDir,
    );
    final CameraRepositoryImpl repo = CameraRepositoryImpl(
      database: db,
      gpsFixResolver: PhotoGpsFixResolver(
        gpsPointDao: db.gpsPointDao,
        lastKnownPositionProvider: () async => null,
      ),
      watermarkProcessor: const WatermarkProcessor(),
      exifWriterService: failingExifWriter,
      storageService: storage,
      readPhotoSyncMode: () => PhotoSyncMode.manual,
      uuidGenerator: () => 'photo-no-exif',
    );

    final PatrolPhotoEntity saved = await repo.captureAndSavePhoto(
      patrolId: 'patrol-1',
      sourceJpegBytes: makeJpeg(),
      liveFix: sampleFix(),
    );
    expect(saved.exifWritten, isFalse);
    expect(await File(saved.localFilePath).exists(), isTrue);
    expect(
      saved.fileSha256,
      await Sha256Helper.sha256HexFromFile(File(saved.localFilePath)),
    );

    await expectLater(
      repo.captureAndSavePhoto(
        patrolId: 'missing-patrol',
        sourceJpegBytes: makeJpeg(),
        liveFix: sampleFix(),
      ),
      throwsA(isA<PatrolSessionMissingException>()),
    );
  });

  test('chế độ manual giữ ảnh pending, Đồng bộ ảnh ngay phát tiến trình X/Y, retry ảnh failed, chặn Switch Adapter khi còn ảnh chờ và KHÔNG tự động xóa ảnh gốc', () async {
    await db.appSettingsDao.updateSettings(
      photoSyncMode: 'manual',
      updatedAt: '2026-11-30T10:00:00.000Z',
    );

    final _FakeSyncRepository fakeSyncRepo = _FakeSyncRepository()
      ..uploadDelay = const Duration(milliseconds: 30);
    final SyncCoordinator coordinator = SyncCoordinator(
      database: db,
      syncRepositoryProvider: () => fakeSyncRepo,
      onRefreshSession: () async => false,
    );
    final PhotoSyncTriggerImpl syncTrigger = PhotoSyncTriggerImpl(
      database: db,
      syncCoordinator: coordinator,
      readPhotoSyncMode: () => PhotoSyncMode.manual,
    );

    final PhotoStorageService storage = PhotoStorageService(
      documentsDirectoryProvider: () async => tempDir,
    );
    int counter = 0;
    final CameraRepositoryImpl repo = CameraRepositoryImpl(
      database: db,
      gpsFixResolver: PhotoGpsFixResolver(
        gpsPointDao: db.gpsPointDao,
        lastKnownPositionProvider: () async => null,
      ),
      watermarkProcessor: const WatermarkProcessor(),
      exifWriterService: _AppendingExifWriter(),
      storageService: storage,
      readPhotoSyncMode: () => PhotoSyncMode.manual,
      onAutoSyncRequested: (String pid) =>
          syncTrigger.triggerAutoSyncIfEnabled(patrolId: pid),
      uuidGenerator: () => 'p-${++counter}',
    );

    final PatrolPhotoEntity p1 = await repo.captureAndSavePhoto(
      patrolId: 'patrol-1',
      sourceJpegBytes: makeJpeg(),
      liveFix: sampleFix(),
    );
    final PatrolPhotoEntity p2 = await repo.captureAndSavePhoto(
      patrolId: 'patrol-1',
      sourceJpegBytes: makeJpeg(),
      liveFix: sampleFix(),
    );

    // Đưa p2 sang trạng thái failed để kiểm tra ignoreBackoff: true khi bấm Đồng bộ ảnh ngay.
    await db.patrolPhotoDao.markFailed(id: p2.id, error: 'Lỗi cũ');

    // Sync tự động thông thường KHÔNG được tải ảnh khi đang ở chế độ manual.
    await coordinator.syncPending(checkConnectivity: false);
    expect(fakeSyncRepo.uploadedPhotoIds, isEmpty);
    expect(await repo.watchPendingPhotoCount('patrol-1').first, 2);

    // Mid-Session Adapter Switch Guard phải chặn đổi sang DirectServer khi còn ảnh/outbox chờ.
    final sync_models.AdapterSwitchCheckResult blockedSwitch =
        await coordinator.checkCanSwitchAdapter(SyncAdapterType.directServer);
    expect(blockedSwitch.allowed, isFalse);
    expect(blockedSwitch.pendingOutboxCount, greaterThan(0));

    // Đồng bộ ảnh ngay -> phát tiến trình X/Y (0/2 -> ... -> 2/2) và hoàn tất cả p1 & p2.
    final List<PhotoSyncProgress> events = <PhotoSyncProgress>[];
    final PhotoSyncProgress finalProgress = await SyncPhotosNowUseCase(
      syncTrigger,
    )(
      patrolId: 'patrol-1',
      onProgress: events.add,
    );

    expect(events, isNotEmpty);
    expect(events.first.isSyncing, isTrue);
    expect(events.first.totalPhotos, 2);
    expect(events.any((PhotoSyncProgress p) => p.syncedPhotos == 1), isTrue);
    expect(finalProgress.isSyncing, isFalse);
    expect(finalProgress.totalPhotos, 2);
    expect(finalProgress.syncedPhotos, 2);
    expect(finalProgress.failedPhotos, 0);
    expect(fakeSyncRepo.uploadedPhotoIds, containsAll(<String>[p1.id, p2.id]));

    // Sau khi đồng bộ xong: local_file_deleted VẪN PHẢI LÀ 0 và file gốc tồn tại nguyên vẹn!
    final List<PatrolPhotoEntity> afterSync =
        await repo.getPhotosForPatrol('patrol-1');
    for (final PatrolPhotoEntity item in afterSync) {
      expect(item.syncStatus, PhotoItemSyncStatus.synced);
      expect(item.localFileDeleted, isFalse);
      expect(item.isLocallyAvailable, isTrue);
      expect(item.canDeleteLocalFile, isTrue);
      expect(await File(item.localFilePath).exists(), isTrue);
    }

    // Outbox đã sạch -> Mid-Session Adapter Switch Guard cho phép chuyển đổi.
    final sync_models.AdapterSwitchCheckResult allowedSwitch =
        await coordinator.checkCanSwitchAdapter(SyncAdapterType.directServer);
    expect(allowedSwitch.allowed, isTrue);
  });

  test('chế độ auto tự động đẩy ảnh ngay sau khi chụp và xóa thủ công có xác nhận chỉ xóa ảnh synced, bảo vệ ảnh chưa đồng bộ', () async {
    await db.appSettingsDao.updateSettings(
      photoSyncMode: 'auto',
      updatedAt: '2026-11-30T10:00:00.000Z',
    );

    final _FakeSyncRepository fakeSyncRepo = _FakeSyncRepository();
    final SyncCoordinator coordinator = SyncCoordinator(
      database: db,
      syncRepositoryProvider: () => fakeSyncRepo,
      onRefreshSession: () async => false,
    );
    PhotoSyncMode currentMode = PhotoSyncMode.auto;
    final PhotoSyncTriggerImpl syncTrigger = PhotoSyncTriggerImpl(
      database: db,
      syncCoordinator: coordinator,
      readPhotoSyncMode: () => currentMode,
    );

    final PhotoStorageService storage = PhotoStorageService(
      documentsDirectoryProvider: () async => tempDir,
    );
    int counter = 0;
    final CameraRepositoryImpl repo = CameraRepositoryImpl(
      database: db,
      gpsFixResolver: PhotoGpsFixResolver(
        gpsPointDao: db.gpsPointDao,
        lastKnownPositionProvider: () async => null,
      ),
      watermarkProcessor: const WatermarkProcessor(),
      exifWriterService: _AppendingExifWriter(),
      storageService: storage,
      readPhotoSyncMode: () => currentMode,
      onAutoSyncRequested: (String pid) =>
          syncTrigger.triggerAutoSyncIfEnabled(patrolId: pid),
      uuidGenerator: () => 'auto-${++counter}',
    );

    // 1) Chụp ở chế độ auto -> tự động đồng bộ
    final PatrolPhotoEntity syncedPhoto = await repo.captureAndSavePhoto(
      patrolId: 'patrol-1',
      sourceJpegBytes: makeJpeg(),
      liveFix: sampleFix(),
    );
    await Future<void>.delayed(const Duration(milliseconds: 80));

    final PatrolPhotoRow? syncedRow =
        await db.patrolPhotoDao.getById(syncedPhoto.id);
    expect(syncedRow?.syncStatus, 'synced');
    expect(syncedRow?.localFileDeleted, 0);
    expect(await File(syncedPhoto.localFilePath).exists(), isTrue);

    // 2) Chuyển sang manual để tạo 1 ảnh pending và 1 ảnh failed
    currentMode = PhotoSyncMode.manual;
    final PatrolPhotoEntity pendingPhoto = await repo.captureAndSavePhoto(
      patrolId: 'patrol-1',
      sourceJpegBytes: makeJpeg(),
      liveFix: sampleFix(),
    );
    final PatrolPhotoEntity failedPhoto = await repo.captureAndSavePhoto(
      patrolId: 'patrol-1',
      sourceJpegBytes: makeJpeg(),
      liveFix: sampleFix(),
    );
    await db.patrolPhotoDao.markFailed(id: failedPhoto.id, error: '503');

    final DeleteLocalSyncedPhotosUseCase deleteUseCase =
        DeleteLocalSyncedPhotosUseCase(repo);

    // Không có xác nhận người dùng -> bị chặn
    await expectLater(
      deleteUseCase(
        <String>[syncedPhoto.id],
        userConfirmed: false,
      ),
      throwsA(isA<UnsyncedPhotoDeletionBlockedException>()),
    );
    expect(await File(syncedPhoto.localFilePath).exists(), isTrue);

    // Có xác nhận người dùng với danh sách trộn synced + pending + failed:
    // chỉ xóa file vật lý của synced và đặt local_file_deleted = 1; giữ nguyên dòng SQLite & bảo vệ pending/failed!
    final ManualPhotoDeleteResult deleteResult = await deleteUseCase(
      <String>[syncedPhoto.id, pendingPhoto.id, failedPhoto.id],
      userConfirmed: true,
    );

    expect(deleteResult.deletedIds, <String>[syncedPhoto.id]);
    expect(
      deleteResult.skippedUnsyncedIds,
      containsAll(<String>[pendingPhoto.id, failedPhoto.id]),
    );
    expect(deleteResult.hasSkippedUnsynced, isTrue);
    expect(deleteResult.warningMessageVi, contains('Không thể xóa 2 ảnh chưa đồng bộ'));

    expect(await File(syncedPhoto.localFilePath).exists(), isFalse);
    final PatrolPhotoRow? deletedMetadataRow =
        await db.patrolPhotoDao.getById(syncedPhoto.id);
    expect(deletedMetadataRow, isNotNull);
    expect(deletedMetadataRow!.syncStatus, 'synced');
    expect(deletedMetadataRow.localFileDeleted, 1);

    // Ảnh pending & failed vẫn còn nguyên vẹn trên đĩa và trong hàng đợi tải lên.
    expect(await File(pendingPhoto.localFilePath).exists(), isTrue);
    expect(await File(failedPhoto.localFilePath).exists(), isTrue);
    final List<PatrolPhotoRow> uploadQueue =
        await db.patrolPhotoDao.getUploadQueueForPatrol(
      'patrol-1',
      includeFailed: true,
    );
    expect(
      uploadQueue.map((PatrolPhotoRow r) => r.id),
      containsAll(<String>[pendingPhoto.id, failedPhoto.id]),
    );
    expect(
      uploadQueue.map((PatrolPhotoRow r) => r.id),
      isNot(contains(syncedPhoto.id)),
    );
  });
}
