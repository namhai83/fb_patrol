import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:fiber_patrol/core/config/app_env.dart';
import 'package:fiber_patrol/core/config/sync_config_provider.dart';
import 'package:fiber_patrol/core/constants/app_strings_vi.dart';
import 'package:fiber_patrol/core/database/app_database.dart';
import 'package:fiber_patrol/core/database/connection/database_connection.dart';
import 'package:fiber_patrol/core/network/connectivity_monitor.dart';
import 'package:fiber_patrol/core/sync/application/sync_coordinator.dart';
import 'package:fiber_patrol/core/sync/domain/entities/sync_models.dart'
    as sync_models;
import 'package:fiber_patrol/core/sync/domain/repositories/i_sync_repository.dart';
import 'package:fiber_patrol/core/sync/presentation/providers/sync_providers.dart';
import 'package:fiber_patrol/features/camera/data/services/camera_capture_service.dart';
import 'package:fiber_patrol/features/camera/data/services/photo_gps_fix_resolver.dart';
import 'package:fiber_patrol/features/camera/data/services/photo_storage_service.dart';
import 'package:fiber_patrol/features/camera/data/services/photo_sync_trigger_impl.dart';
import 'package:fiber_patrol/features/camera/domain/constants/camera_strings_vi.dart';
import 'package:fiber_patrol/features/camera/domain/entities/patrol_photo_entity.dart';
import 'package:fiber_patrol/features/camera/domain/entities/photo_capture_models.dart';
import 'package:fiber_patrol/features/camera/domain/services/i_camera_capture_service.dart';
import 'package:fiber_patrol/features/camera/domain/services/i_exif_writer_service.dart';
import 'package:fiber_patrol/features/camera/domain/services/i_photo_sync_trigger.dart';
import 'package:fiber_patrol/features/camera/presentation/providers/photo_dependencies_provider.dart';
import 'package:fiber_patrol/features/camera/presentation/providers/photo_queue_provider.dart';
import 'package:fiber_patrol/features/camera/presentation/providers/photo_sync_progress_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

class _NoopExifWriter implements IExifWriterService {
  @override
  Future<bool> writeExif({
    required String jpegFilePath,
    required PhotoGpsFix gpsFix,
  }) async =>
      true;
}

class _FakeCameraCaptureService implements ICameraCaptureService {
  _FakeCameraCaptureService(this._bytes);

  final Uint8List _bytes;
  bool _initialized = false;
  CameraFlashOption flashOption = CameraFlashOption.auto;

  @override
  bool get isInitialized => _initialized;

  @override
  Future<void> initialize() async {
    _initialized = true;
  }

  @override
  Future<void> setFlashMode(CameraFlashOption option) async {
    flashOption = option;
  }

  @override
  Future<Uint8List> takePictureBytes() async => _bytes;

  @override
  Future<void> dispose() async {
    _initialized = false;
  }
}

class _StubSyncRepo implements ISyncRepository {
  final List<String> uploadedIds = <String>[];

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
    await Future<void>.delayed(const Duration(milliseconds: 20));
    uploadedIds.add(photo.id);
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

class _AlwaysOnlineMonitor extends ConnectivityMonitor {
  @override
  Future<bool> hasNetworkTransportNow() async => true;
}

class _ThrowingDeleteStorageService extends PhotoStorageService {
  _ThrowingDeleteStorageService({required super.documentsDirectoryProvider});

  @override
  Future<bool> deleteLocalFileIfExists(String filePath) async {
    throw FileSystemException('Permission denied', filePath);
  }
}

class _DelayedDeleteStorageService extends PhotoStorageService {
  _DelayedDeleteStorageService({
    required super.documentsDirectoryProvider,
    required this.gate,
  });

  final Completer<void> gate;
  int deleteCalls = 0;

  @override
  Future<bool> deleteLocalFileIfExists(String filePath) async {
    deleteCalls++;
    await gate.future;
    return super.deleteLocalFileIfExists(filePath);
  }
}

class _GateCameraCaptureService implements ICameraCaptureService {
  _GateCameraCaptureService({
    required this.bytes,
    this.takeGate,
    this.throwOnTake,
    this.throwOnFlash = false,
  });

  final Uint8List bytes;
  final Completer<void>? takeGate;
  final Object? throwOnTake;
  final bool throwOnFlash;

  bool _initialized = true;
  int takeCalls = 0;
  CameraFlashOption flashOption = CameraFlashOption.auto;

  @override
  bool get isInitialized => _initialized;

  @override
  Future<void> initialize() async {
    _initialized = true;
  }

  @override
  Future<void> setFlashMode(CameraFlashOption option) async {
    if (throwOnFlash) {
      throw const CameraCaptureException(CameraStringsVi.cameraFlashError);
    }
    flashOption = option;
  }

  @override
  Future<Uint8List> takePictureBytes() async {
    takeCalls++;
    if (takeGate != null) {
      await takeGate!.future;
    }
    if (throwOnTake != null) {
      throw throwOnTake!;
    }
    return bytes;
  }

  @override
  Future<void> dispose() async {
    _initialized = false;
  }
}

class _ThrowingSyncTrigger implements IPhotoSyncTrigger {
  @override
  Future<PhotoSyncProgress> syncPhotosNow({
    required String patrolId,
    void Function(PhotoSyncProgress progress)? onProgress,
  }) async {
    onProgress?.call(
      const PhotoSyncProgress(
        isSyncing: true,
        totalPhotos: 1,
        syncedPhotos: 0,
        failedPhotos: 0,
        pendingPhotos: 1,
        currentIndex: 1,
        currentFileName: 'broken.jpg',
        pausedDueToAuth: false,
        errorsVi: <String>[],
      ),
    );
    throw StateError('Unexpected database/coordinator crash');
  }

  @override
  Future<void> triggerAutoSyncIfEnabled({required String patrolId}) async {}
}

class _FlashlessFakeCameraController extends Fake implements CameraController {
  bool _initialized = false;
  bool disposed = false;

  @override
  CameraValue get value => CameraValue(
        isInitialized: _initialized,
        errorDescription: null,
        previewSize: const Size(1280, 720),
        isRecordingVideo: false,
        isTakingPicture: false,
        isStreamingImages: false,
        isRecordingPaused: false,
        flashMode: FlashMode.off,
        exposureMode: ExposureMode.auto,
        focusMode: FocusMode.auto,
        exposurePointSupported: false,
        focusPointSupported: false,
        deviceOrientation: DeviceOrientation.portraitUp,
        description: const CameraDescription(
          name: 'front_0',
          lensDirection: CameraLensDirection.front,
          sensorOrientation: 90,
        ),
      );

  @override
  Future<void> initialize() async {
    _initialized = true;
  }

  @override
  Future<void> setFlashMode(FlashMode mode) async {
    throw CameraException('flash_unsupported', 'No flash hardware');
  }

  @override
  Future<void> dispose() async {
    disposed = true;
    _initialized = false;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late Directory tempDir;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
    db = AppDatabase.forTesting(NativeDatabase.memory());
    tempDir = await Directory.systemTemp.createTemp('fp_cam_provider_test_');
    const String now = '2026-11-30T10:00:00.000Z';
    await db.patrolSessionDao.insertSession(
      PatrolSessionsCompanion.insert(
        id: 'patrol-1',
        technicianId: 'tech-1',
        technicianEmail: 'ktv@vn.vn',
        technicianName: 'Lê Văn C',
        routeCode: 'TUYEN-DN-03',
        patrolName: 'Tuần tra ĐN-03',
        startedAt: now,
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

  Uint8List makeJpeg() {
    final img.Image image = img.Image(width: 640, height: 480);
    img.fill(image, color: img.ColorRgb8(30, 120, 60));
    return Uint8List.fromList(img.encodeJpg(image, quality: 88));
  }

  test('Riverpod providers: trạng thái GPS, chụp ảnh, đổi chế độ auto/manual, Đồng bộ ảnh ngay X/Y và xóa ảnh thủ công', () async {
    await db.appSettingsDao.updateSettings(
      photoSyncMode: 'manual',
      updatedAt: '2026-11-30T10:00:00.000Z',
    );

    final _StubSyncRepo syncRepo = _StubSyncRepo();
    final _FakeCameraCaptureService fakeCamera =
        _FakeCameraCaptureService(makeJpeg());

    final ProviderContainer container = ProviderContainer(
      overrides: [
        appEnvProvider.overrideWithValue(AppEnv.defaults()),
        appDatabaseProvider.overrideWithValue(db),
        connectivityMonitorProvider.overrideWithValue(_AlwaysOnlineMonitor()),
        photoStorageServiceProvider.overrideWithValue(
          PhotoStorageService(documentsDirectoryProvider: () async => tempDir),
        ),
        exifWriterServiceProvider.overrideWithValue(_NoopExifWriter()),
        photoGpsFixResolverProvider.overrideWithValue(
          PhotoGpsFixResolver(
            gpsPointDao: db.gpsPointDao,
            lastKnownPositionProvider: () async => null,
          ),
        ),
        cameraCaptureServiceProvider.overrideWithValue(fakeCamera),
        syncCoordinatorProvider.overrideWith(
          (Ref ref) => SyncCoordinator(
            database: db,
            syncRepositoryProvider: () => syncRepo,
            onRefreshSession: () async => false,
            connectivityMonitor: _AlwaysOnlineMonitor(),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    // Giữ autoDispose providers hoạt động suốt bài test.
    final ProviderSubscription<PhotoCaptureState> controllerSub = container.listen(
      photoCaptureControllerProvider,
      (PhotoCaptureState? prev, PhotoCaptureState next) {},
      fireImmediately: true,
    );
    final ProviderSubscription<PhotoSyncProgress> progressSub = container.listen(
      photoSyncProgressProvider,
      (PhotoSyncProgress? prev, PhotoSyncProgress next) {},
      fireImmediately: true,
    );
    final ProviderSubscription<AsyncValue<int>> pendingSub = container.listen(
      pendingPhotoCountProvider('patrol-1'),
      (AsyncValue<int>? prev, AsyncValue<int> next) {},
      fireImmediately: true,
    );
    final ProviderSubscription<PhotoSyncMode> syncModeSub = container.listen(
      photoSyncModeProvider,
      (PhotoSyncMode? prev, PhotoSyncMode next) {},
      fireImmediately: true,
    );
    addTearDown(controllerSub.close);
    addTearDown(progressSub.close);
    addTearDown(pendingSub.close);
    addTearDown(syncModeSub.close);

    // Đợi SyncConfig nhận bản ghi `app_settings` ban đầu từ Drift stream.
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(container.read(photoSyncModeProvider), PhotoSyncMode.manual);

    final PhotoCaptureController controller =
        container.read(photoCaptureControllerProvider.notifier);

    // 1. Khi chưa có GPS -> canCapture == false & cảnh báo Zero-GPS-Fix
    await controller.refreshGpsFix(patrolId: 'patrol-1', liveFix: null);
    expect(container.read(photoCaptureControllerProvider).canCapture, isFalse);
    expect(
      container.read(photoCaptureControllerProvider).gpsStatusMessageVi,
      AppStringsVi.zeroGpsFixWarning,
    );

    // 2. Có GPS live -> canCapture == true & "GPS sẵn sàng: ..."
    final PhotoGpsFix liveFix = PhotoGpsFix(
      latitude: 16.054407,
      longitude: 108.202167,
      capturedAt: DateTime.utc(2026, 11, 30, 10, 10, 0),
      source: PhotoGpsFixSource.live,
    );
    await controller.initializeCamera();
    await controller.setFlashOption(CameraFlashOption.torch);
    expect(fakeCamera.flashOption, CameraFlashOption.torch);

    final PatrolPhotoEntity? captured = await controller.captureFromCamera(
      patrolId: 'patrol-1',
      liveFix: liveFix,
      note: 'Kiểm tra măng xông',
    );
    expect(captured, isNotNull);
    expect(
      container.read(photoCaptureControllerProvider).gpsStatusMessageVi,
      startsWith('GPS sẵn sàng:'),
    );
    expect(container.read(photoSyncModeProvider), PhotoSyncMode.manual);

    // Đợi Drift stream phát pending count == 1.
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(
      container.read(pendingPhotoCountProvider('patrol-1')).value,
      1,
    );

    // 3. Kích hoạt "Đồng bộ ảnh ngay" qua photoSyncProgressProvider
    final List<PhotoSyncProgress> observedStates = <PhotoSyncProgress>[];
    final ProviderSubscription<PhotoSyncProgress> watchProgress = container.listen(
      photoSyncProgressProvider,
      (PhotoSyncProgress? _, PhotoSyncProgress next) {
        observedStates.add(next);
      },
    );
    addTearDown(watchProgress.close);

    final PhotoSyncProgress finalProgress = await container
        .read(photoSyncProgressProvider.notifier)
        .syncPhotosNow('patrol-1');
    expect(finalProgress.isSyncing, isFalse);
    expect(finalProgress.totalPhotos, 1);
    expect(finalProgress.syncedPhotos, 1);
    expect(syncRepo.uploadedIds, <String>[captured!.id]);
    expect(
      observedStates.any((PhotoSyncProgress p) => p.isSyncing),
      isTrue,
    );

    // 4. Ảnh gốc vẫn còn trên máy -> xóa thủ công có xác nhận
    expect(await File(captured.localFilePath).exists(), isTrue);
    final ManualPhotoDeleteResult delResult =
        await controller.deleteLocalSyncedPhotos(
      <String>[captured.id],
      userConfirmed: true,
    );
    expect(delResult.deletedIds, <String>[captured.id]);
    expect(await File(captured.localFilePath).exists(), isFalse);

    // 5. Đổi chế độ sang auto
    await controller.setPhotoSyncMode(
      PhotoSyncMode.auto,
      activePatrolId: 'patrol-1',
    );
    expect(container.read(photoSyncModeProvider), PhotoSyncMode.auto);
  });

  test('BUG-1 regression: deleteLocalSyncedPhotos resets isDeleting=false on FileSystemException and guards re-entrancy', () async {
    await db.appSettingsDao.updateSettings(
      photoSyncMode: 'manual',
      updatedAt: '2026-11-30T10:00:00.000Z',
    );
    final PhotoStorageService normalStorage =
        PhotoStorageService(documentsDirectoryProvider: () async => tempDir);
    final String filePath = await normalStorage.resolvePhotoFilePath(
      patrolId: 'patrol-1',
      photoId: 'synced-err-1',
    );
    await normalStorage.writePhotoBytes(
      filePath: filePath,
      bytes: makeJpeg(),
    );
    await db.patrolPhotoDao.insertPhoto(
      PatrolPhotosCompanion.insert(
        id: 'synced-err-1',
        patrolId: 'patrol-1',
        localFilePath: filePath,
        fileName: 'synced-err-1.jpg',
        fileSizeBytes: 100,
        fileSha256: 'a' * 64,
        latitude: 16.0,
        longitude: 108.0,
        capturedAt: '2026-11-30T10:05:00.000Z',
        watermarkText: 'Vĩ độ: 16.000000 | Kinh độ: 108.000000',
        createdAt: '2026-11-30T10:05:00.000Z',
      ),
    );
    await db.patrolPhotoDao.markSynced(
      id: 'synced-err-1',
      remoteStoragePath: 'tech-1/patrol-1/synced-err-1.jpg',
      syncedAt: '2026-11-30T10:06:00.000Z',
    );

    final ProviderContainer throwingContainer = ProviderContainer(
      overrides: [
        appEnvProvider.overrideWithValue(AppEnv.defaults()),
        appDatabaseProvider.overrideWithValue(db),
        connectivityMonitorProvider.overrideWithValue(_AlwaysOnlineMonitor()),
        photoStorageServiceProvider.overrideWithValue(
          _ThrowingDeleteStorageService(
            documentsDirectoryProvider: () async => tempDir,
          ),
        ),
        exifWriterServiceProvider.overrideWithValue(_NoopExifWriter()),
      ],
    );
    addTearDown(throwingContainer.dispose);
    final ProviderSubscription<PhotoCaptureState> sub = throwingContainer.listen(
      photoCaptureControllerProvider,
      (PhotoCaptureState? prev, PhotoCaptureState next) {},
      fireImmediately: true,
    );
    addTearDown(sub.close);

    final PhotoCaptureController ctrl =
        throwingContainer.read(photoCaptureControllerProvider.notifier);

    await expectLater(
      () => ctrl.deleteLocalSyncedPhotos(
        <String>['synced-err-1'],
        userConfirmed: true,
      ),
      throwsA(isA<FileSystemException>()),
    );
    final PhotoCaptureState afterThrow =
        throwingContainer.read(photoCaptureControllerProvider);
    expect(afterThrow.isDeleting, isFalse);
    expect(afterThrow.errorMessageVi, CameraStringsVi.photoDeleteError);

    // Kiểm tra re-entrancy guard khi isDeleting đang true.
    final Completer<void> deleteGate = Completer<void>();
    final _DelayedDeleteStorageService delayedStorage =
        _DelayedDeleteStorageService(
      documentsDirectoryProvider: () async => tempDir,
      gate: deleteGate,
    );
    final ProviderContainer reentrancyContainer = ProviderContainer(
      overrides: [
        appEnvProvider.overrideWithValue(AppEnv.defaults()),
        appDatabaseProvider.overrideWithValue(db),
        connectivityMonitorProvider.overrideWithValue(_AlwaysOnlineMonitor()),
        photoStorageServiceProvider.overrideWithValue(delayedStorage),
        exifWriterServiceProvider.overrideWithValue(_NoopExifWriter()),
      ],
    );
    addTearDown(reentrancyContainer.dispose);
    final ProviderSubscription<PhotoCaptureState> sub2 =
        reentrancyContainer.listen(
      photoCaptureControllerProvider,
      (PhotoCaptureState? prev, PhotoCaptureState next) {},
      fireImmediately: true,
    );
    addTearDown(sub2.close);

    final PhotoCaptureController ctrl2 =
        reentrancyContainer.read(photoCaptureControllerProvider.notifier);
    final Future<ManualPhotoDeleteResult> firstDelete =
        ctrl2.deleteLocalSyncedPhotos(
      <String>['synced-err-1'],
      userConfirmed: true,
    );
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(
      reentrancyContainer.read(photoCaptureControllerProvider).isDeleting,
      isTrue,
    );
    final ManualPhotoDeleteResult secondDelete =
        await ctrl2.deleteLocalSyncedPhotos(
      <String>['synced-err-1'],
      userConfirmed: true,
    );
    expect(secondDelete.deletedIds, isEmpty);
    expect(delayedStorage.deleteCalls, 1);

    deleteGate.complete();
    final ManualPhotoDeleteResult completedFirst = await firstDelete;
    expect(completedFirst.deletedIds, <String>['synced-err-1']);
    expect(
      reentrancyContainer.read(photoCaptureControllerProvider).isDeleting,
      isFalse,
    );
  });

  test('BUG-2 regression: concurrent syncPhotosNow calls coalesce without totalPhotos regression or duplicate uploads, excludes stuck syncing rows, and resets isSyncing on StateError', () async {
    await db.appSettingsDao.updateSettings(
      photoSyncMode: 'manual',
      updatedAt: '2026-11-30T10:00:00.000Z',
    );

    final _StubSyncRepo syncRepo = _StubSyncRepo();
    final _FakeCameraCaptureService fakeCamera =
        _FakeCameraCaptureService(makeJpeg());

    final ProviderContainer container = ProviderContainer(
      overrides: [
        appEnvProvider.overrideWithValue(AppEnv.defaults()),
        appDatabaseProvider.overrideWithValue(db),
        connectivityMonitorProvider.overrideWithValue(_AlwaysOnlineMonitor()),
        photoStorageServiceProvider.overrideWithValue(
          PhotoStorageService(documentsDirectoryProvider: () async => tempDir),
        ),
        exifWriterServiceProvider.overrideWithValue(_NoopExifWriter()),
        photoGpsFixResolverProvider.overrideWithValue(
          PhotoGpsFixResolver(
            gpsPointDao: db.gpsPointDao,
            lastKnownPositionProvider: () async => null,
          ),
        ),
        cameraCaptureServiceProvider.overrideWithValue(fakeCamera),
        syncCoordinatorProvider.overrideWith(
          (Ref ref) => SyncCoordinator(
            database: db,
            syncRepositoryProvider: () => syncRepo,
            onRefreshSession: () async => false,
            connectivityMonitor: _AlwaysOnlineMonitor(),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    final ProviderSubscription<PhotoCaptureState> ctrlSub = container.listen(
      photoCaptureControllerProvider,
      (PhotoCaptureState? prev, PhotoCaptureState next) {},
      fireImmediately: true,
    );
    final ProviderSubscription<PhotoSyncProgress> progressSub = container.listen(
      photoSyncProgressProvider,
      (PhotoSyncProgress? prev, PhotoSyncProgress next) {},
      fireImmediately: true,
    );
    addTearDown(ctrlSub.close);
    addTearDown(progressSub.close);

    final PhotoCaptureController ctrl =
        container.read(photoCaptureControllerProvider.notifier);
    final PhotoGpsFix fix = PhotoGpsFix(
      latitude: 16.054407,
      longitude: 108.202167,
      capturedAt: DateTime.utc(2026, 11, 30, 10, 10, 0),
      source: PhotoGpsFixSource.live,
    );

    await ctrl.saveCapturedBytes(
      patrolId: 'patrol-1',
      sourceJpegBytes: makeJpeg(),
      liveFix: fix,
    );
    await ctrl.saveCapturedBytes(
      patrolId: 'patrol-1',
      sourceJpegBytes: makeJpeg(),
      liveFix: fix,
    );

    // Chèn 1 bản ghi bị kẹt 'syncing' từ lần crash trước -> targetRows chỉ đếm 2 ảnh pending/failed.
    await db.patrolPhotoDao.insertPhoto(
      PatrolPhotosCompanion.insert(
        id: 'stuck-syncing-row',
        patrolId: 'patrol-1',
        localFilePath: '${tempDir.path}/stuck.jpg',
        fileName: 'stuck.jpg',
        fileSizeBytes: 123,
        fileSha256: 'deadbeef' * 8,
        latitude: 16.0,
        longitude: 108.0,
        capturedAt: '2026-11-30T10:09:00.000Z',
        watermarkText: 'Vĩ độ: 16.000000 | Kinh độ: 108.000000',
        syncStatus: const Value<String>('syncing'),
        createdAt: '2026-11-30T10:09:00.000Z',
      ),
    );

    final List<PhotoSyncProgress> emitted = <PhotoSyncProgress>[];
    final ProviderSubscription<PhotoSyncProgress> observer = container.listen(
      photoSyncProgressProvider,
      (PhotoSyncProgress? _, PhotoSyncProgress next) {
        emitted.add(next);
      },
    );
    addTearDown(observer.close);

    final PhotoSyncProgressNotifier notifier =
        container.read(photoSyncProgressProvider.notifier);
    final Future<PhotoSyncProgress> tap1 = notifier.syncPhotosNow('patrol-1');
    // Chờ giữa lúc ảnh 1/2 đang tải lên rồi double-tap lần 2.
    await Future<void>.delayed(const Duration(milliseconds: 15));
    final Future<PhotoSyncProgress> tap2 = notifier.syncPhotosNow('patrol-1');

    final List<PhotoSyncProgress> results =
        await Future.wait(<Future<PhotoSyncProgress>>[tap1, tap2]);

    expect(results[0].isSyncing, isFalse);
    expect(results[0].totalPhotos, 2);
    expect(results[0].syncedPhotos, 2);
    expect(results[1].isSyncing, isFalse);
    expect(results[1].totalPhotos, 2);
    expect(results[1].syncedPhotos, 2);
    expect(syncRepo.uploadedIds.length, 2);
    expect(syncRepo.uploadedIds.toSet().length, 2);
    expect(
      emitted.where((PhotoSyncProgress p) => p.totalPhotos > 0).every(
            (PhotoSyncProgress p) => p.totalPhotos == 2,
          ),
      isTrue,
    );

    // Kiểm tra PhotoSyncTriggerImpl trực tiếp cũng gộp các lời gọi song song.
    final PhotoSyncTriggerImpl directTrigger = PhotoSyncTriggerImpl(
      database: db,
      syncCoordinator: SyncCoordinator(
        database: db,
        syncRepositoryProvider: () => syncRepo,
        onRefreshSession: () async => false,
        connectivityMonitor: _AlwaysOnlineMonitor(),
      ),
      readPhotoSyncMode: () => PhotoSyncMode.manual,
    );
    final List<PhotoSyncProgress> directResults = await Future.wait(
      <Future<PhotoSyncProgress>>[
        directTrigger.syncPhotosNow(patrolId: 'patrol-1'),
        directTrigger.syncPhotosNow(patrolId: 'patrol-1'),
      ],
    );
    expect(directResults[0].totalPhotos, 0);
    expect(directResults[1].totalPhotos, 0);

    // Kiểm tra khi syncPhotosNow ném StateError bất ngờ -> state.isSyncing phải về false + có lỗi tiếng Việt.
    final ProviderContainer crashContainer = ProviderContainer(
      overrides: [
        photoSyncTriggerProvider.overrideWithValue(_ThrowingSyncTrigger()),
      ],
    );
    addTearDown(crashContainer.dispose);
    final ProviderSubscription<PhotoSyncProgress> crashSub =
        crashContainer.listen(
      photoSyncProgressProvider,
      (PhotoSyncProgress? prev, PhotoSyncProgress next) {},
      fireImmediately: true,
    );
    addTearDown(crashSub.close);

    final PhotoSyncProgress crashed = await crashContainer
        .read(photoSyncProgressProvider.notifier)
        .syncPhotosNow('patrol-1');
    expect(crashed.isSyncing, isFalse);
    expect(crashed.errorsVi, contains(CameraStringsVi.photoSyncUnexpectedError));
    expect(
      crashContainer.read(photoSyncProgressProvider).isSyncing,
      isFalse,
    );
    expect(
      crashContainer.read(photoSyncProgressProvider).errorsVi,
      contains(CameraStringsVi.photoSyncUnexpectedError),
    );
  });

  test('BUG-3 & flash-less regression: concurrent captureFromCamera/saveCapturedBytes ignore second tap, unexpected errors reset isCapturing=false, and flash errors are caught cleanly', () async {
    await db.appSettingsDao.updateSettings(
      photoSyncMode: 'manual',
      updatedAt: '2026-11-30T10:00:00.000Z',
    );
    final PhotoGpsFix liveFix = PhotoGpsFix(
      latitude: 16.054407,
      longitude: 108.202167,
      capturedAt: DateTime.utc(2026, 11, 30, 10, 10, 0),
      source: PhotoGpsFixSource.live,
    );

    // 1. Concurrent captureFromCamera
    final Completer<void> takeGate = Completer<void>();
    final _GateCameraCaptureService gatedCamera = _GateCameraCaptureService(
      bytes: makeJpeg(),
      takeGate: takeGate,
      throwOnFlash: true,
    );
    final ProviderContainer container = ProviderContainer(
      overrides: [
        appEnvProvider.overrideWithValue(AppEnv.defaults()),
        appDatabaseProvider.overrideWithValue(db),
        connectivityMonitorProvider.overrideWithValue(_AlwaysOnlineMonitor()),
        photoStorageServiceProvider.overrideWithValue(
          PhotoStorageService(documentsDirectoryProvider: () async => tempDir),
        ),
        exifWriterServiceProvider.overrideWithValue(_NoopExifWriter()),
        photoGpsFixResolverProvider.overrideWithValue(
          PhotoGpsFixResolver(
            gpsPointDao: db.gpsPointDao,
            lastKnownPositionProvider: () async => null,
          ),
        ),
        cameraCaptureServiceProvider.overrideWithValue(gatedCamera),
      ],
    );
    addTearDown(container.dispose);
    final ProviderSubscription<PhotoCaptureState> sub = container.listen(
      photoCaptureControllerProvider,
      (PhotoCaptureState? prev, PhotoCaptureState next) {},
      fireImmediately: true,
    );
    addTearDown(sub.close);

    final PhotoCaptureController ctrl =
        container.read(photoCaptureControllerProvider.notifier);

    // Flash-less error handling in PhotoCaptureController.setFlashOption
    await ctrl.setFlashOption(CameraFlashOption.torch);
    expect(
      container.read(photoCaptureControllerProvider).flashOption,
      CameraFlashOption.auto,
    );
    expect(
      container.read(photoCaptureControllerProvider).errorMessageVi,
      CameraStringsVi.cameraFlashError,
    );

    final Future<PatrolPhotoEntity?> tap1 = ctrl.captureFromCamera(
      patrolId: 'patrol-1',
      liveFix: liveFix,
    );
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(
      container.read(photoCaptureControllerProvider).isCapturing,
      isTrue,
    );
    final PatrolPhotoEntity? tap2Result = await ctrl.captureFromCamera(
      patrolId: 'patrol-1',
      liveFix: liveFix,
    );
    expect(tap2Result, isNull);

    // Concurrent saveCapturedBytes while captureFromCamera is in-flight is also ignored.
    final PatrolPhotoEntity? concurrentSaveResult =
        await ctrl.saveCapturedBytes(
      patrolId: 'patrol-1',
      sourceJpegBytes: makeJpeg(),
      liveFix: liveFix,
    );
    expect(concurrentSaveResult, isNull);

    takeGate.complete();
    final PatrolPhotoEntity? tap1Result = await tap1;
    expect(tap1Result, isNotNull);
    expect(gatedCamera.takeCalls, 1);
    expect(await db.patrolPhotoDao.countForPatrol('patrol-1'), 1);
    expect(
      container.read(photoCaptureControllerProvider).isCapturing,
      isFalse,
    );

    // 2. Concurrent saveCapturedBytes when first saveCapturedBytes is in flight
    final Completer<void> saveGate = Completer<void>();
    final ProviderContainer saveGateContainer = ProviderContainer(
      overrides: [
        appEnvProvider.overrideWithValue(AppEnv.defaults()),
        appDatabaseProvider.overrideWithValue(db),
        connectivityMonitorProvider.overrideWithValue(_AlwaysOnlineMonitor()),
        photoStorageServiceProvider.overrideWithValue(
          _DelayedDeleteStorageService(
            documentsDirectoryProvider: () async => tempDir,
            gate: saveGate,
          ),
        ),
        exifWriterServiceProvider.overrideWithValue(_NoopExifWriter()),
        photoGpsFixResolverProvider.overrideWithValue(
          PhotoGpsFixResolver(
            gpsPointDao: db.gpsPointDao,
            lastKnownPositionProvider: () async {
              await saveGate.future;
              return null;
            },
          ),
        ),
      ],
    );
    addTearDown(saveGateContainer.dispose);
    final ProviderSubscription<PhotoCaptureState> saveSub =
        saveGateContainer.listen(
      photoCaptureControllerProvider,
      (PhotoCaptureState? prev, PhotoCaptureState next) {},
      fireImmediately: true,
    );
    addTearDown(saveSub.close);
    final PhotoCaptureController saveCtrl =
        saveGateContainer.read(photoCaptureControllerProvider.notifier);
    final Future<PatrolPhotoEntity?> saveTap1 = saveCtrl.saveCapturedBytes(
      patrolId: 'patrol-1',
      sourceJpegBytes: makeJpeg(),
    );
    expect(
      saveGateContainer.read(photoCaptureControllerProvider).isCapturing,
      isTrue,
    );
    final PatrolPhotoEntity? saveTap2 = await saveCtrl.saveCapturedBytes(
      patrolId: 'patrol-1',
      sourceJpegBytes: makeJpeg(),
    );
    expect(saveTap2, isNull);
    saveGate.complete();
    await saveTap1;
    expect(
      saveGateContainer.read(photoCaptureControllerProvider).isCapturing,
      isFalse,
    );

    // 3. Unexpected StateError during captureFromCamera resets isCapturing=false
    final _GateCameraCaptureService crashCamera = _GateCameraCaptureService(
      bytes: makeJpeg(),
      throwOnTake: StateError('Native camera failure'),
    );
    final ProviderContainer crashCamContainer = ProviderContainer(
      overrides: [
        appEnvProvider.overrideWithValue(AppEnv.defaults()),
        appDatabaseProvider.overrideWithValue(db),
        connectivityMonitorProvider.overrideWithValue(_AlwaysOnlineMonitor()),
        photoStorageServiceProvider.overrideWithValue(
          PhotoStorageService(documentsDirectoryProvider: () async => tempDir),
        ),
        exifWriterServiceProvider.overrideWithValue(_NoopExifWriter()),
        photoGpsFixResolverProvider.overrideWithValue(
          PhotoGpsFixResolver(
            gpsPointDao: db.gpsPointDao,
            lastKnownPositionProvider: () async => null,
          ),
        ),
        cameraCaptureServiceProvider.overrideWithValue(crashCamera),
      ],
    );
    addTearDown(crashCamContainer.dispose);
    final ProviderSubscription<PhotoCaptureState> crashCamSub =
        crashCamContainer.listen(
      photoCaptureControllerProvider,
      (PhotoCaptureState? prev, PhotoCaptureState next) {},
      fireImmediately: true,
    );
    addTearDown(crashCamSub.close);

    final PatrolPhotoEntity? failedCapture = await crashCamContainer
        .read(photoCaptureControllerProvider.notifier)
        .captureFromCamera(patrolId: 'patrol-1', liveFix: liveFix);
    expect(failedCapture, isNull);
    final PhotoCaptureState crashState =
        crashCamContainer.read(photoCaptureControllerProvider);
    expect(crashState.isCapturing, isFalse);
    expect(crashState.errorMessageVi, CameraStringsVi.cameraCaptureError);

    // 4. CameraCaptureService flash-less hardware initialization & setFlashMode
    final _FlashlessFakeCameraController flashlessCtrl =
        _FlashlessFakeCameraController();
    final CameraCaptureService service = CameraCaptureService(
      availableCamerasProvider: () async => <CameraDescription>[
        const CameraDescription(
          name: 'front_0',
          lensDirection: CameraLensDirection.front,
          sensorOrientation: 90,
        ),
      ],
      controllerFactory: (_) => flashlessCtrl,
    );
    await service.initialize();
    expect(service.isInitialized, isTrue);
    await expectLater(
      () => service.setFlashMode(CameraFlashOption.torch),
      throwsA(isA<CameraCaptureException>()),
    );
    await service.dispose();
    expect(flashlessCtrl.disposed, isTrue);
  });
}
