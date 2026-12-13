import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/sync_config_provider.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/database/connection/database_connection.dart';
import '../../../../core/sync/application/sync_coordinator.dart';
import '../../../../core/sync/presentation/providers/sync_providers.dart';
import '../../data/repositories/camera_repository_impl.dart';
import '../../data/services/camera_capture_service.dart';
import '../../data/services/exif_writer_service.dart';
import '../../data/services/photo_gps_fix_resolver.dart';
import '../../data/services/photo_storage_service.dart';
import '../../data/services/photo_sync_trigger_impl.dart';
import '../../data/services/watermark_processor.dart';
import '../../domain/repositories/i_camera_repository.dart';
import '../../domain/services/i_camera_capture_service.dart';
import '../../domain/services/i_exif_writer_service.dart';
import '../../domain/services/i_photo_gps_fix_resolver.dart';
import '../../domain/services/i_photo_storage_service.dart';
import '../../domain/services/i_photo_sync_trigger.dart';
import '../../domain/services/i_watermark_processor.dart';
import '../../domain/usecases/capture_patrol_photo_usecase.dart';
import '../../domain/usecases/delete_local_synced_photos_usecase.dart';
import '../../domain/usecases/resolve_photo_gps_fix_usecase.dart';
import '../../domain/usecases/sync_photos_now_usecase.dart';

final Provider<IPhotoStorageService> photoStorageServiceProvider =
    Provider<IPhotoStorageService>(
  (Ref ref) => PhotoStorageService(),
);

final Provider<IWatermarkProcessor> watermarkProcessorProvider =
    Provider<IWatermarkProcessor>(
  (Ref ref) => const WatermarkProcessor(),
);

final Provider<IExifWriterService> exifWriterServiceProvider =
    Provider<IExifWriterService>(
  (Ref ref) => ExifWriterService(),
);

final Provider<IPhotoGpsFixResolver> photoGpsFixResolverProvider =
    Provider<IPhotoGpsFixResolver>((Ref ref) {
  final AppDatabase db = ref.watch(appDatabaseProvider);
  return PhotoGpsFixResolver(gpsPointDao: db.gpsPointDao);
});

final Provider<ICameraCaptureService> cameraCaptureServiceProvider =
    Provider.autoDispose<ICameraCaptureService>((Ref ref) {
  final CameraCaptureService service = CameraCaptureService();
  ref.onDispose(() {
    unawaited(service.dispose());
  });
  return service;
});

final Provider<IPhotoSyncTrigger> photoSyncTriggerProvider =
    Provider<IPhotoSyncTrigger>((Ref ref) {
  final AppDatabase db = ref.watch(appDatabaseProvider);
  final SyncCoordinator coordinator = ref.watch(syncCoordinatorProvider);
  return PhotoSyncTriggerImpl(
    database: db,
    syncCoordinator: coordinator,
    readPhotoSyncMode: () => ref.read(syncConfigProvider).photoSyncMode,
  );
});

final Provider<ICameraRepository> cameraRepositoryProvider =
    Provider<ICameraRepository>((Ref ref) {
  final AppDatabase db = ref.watch(appDatabaseProvider);
  final IPhotoGpsFixResolver gpsFixResolver =
      ref.watch(photoGpsFixResolverProvider);
  final IWatermarkProcessor watermarkProcessor =
      ref.watch(watermarkProcessorProvider);
  final IExifWriterService exifWriterService =
      ref.watch(exifWriterServiceProvider);
  final IPhotoStorageService storageService =
      ref.watch(photoStorageServiceProvider);
  final IPhotoSyncTrigger syncTrigger = ref.watch(photoSyncTriggerProvider);

  return CameraRepositoryImpl(
    database: db,
    gpsFixResolver: gpsFixResolver,
    watermarkProcessor: watermarkProcessor,
    exifWriterService: exifWriterService,
    storageService: storageService,
    readPhotoSyncMode: () => ref.read(syncConfigProvider).photoSyncMode,
    onAutoSyncRequested: (String patrolId) =>
        syncTrigger.triggerAutoSyncIfEnabled(patrolId: patrolId),
  );
});

final Provider<ResolvePhotoGpsFixUseCase> resolvePhotoGpsFixUseCaseProvider =
    Provider<ResolvePhotoGpsFixUseCase>(
  (Ref ref) => ResolvePhotoGpsFixUseCase(ref.watch(photoGpsFixResolverProvider)),
);

final Provider<CapturePatrolPhotoUseCase> capturePatrolPhotoUseCaseProvider =
    Provider<CapturePatrolPhotoUseCase>(
  (Ref ref) => CapturePatrolPhotoUseCase(ref.watch(cameraRepositoryProvider)),
);

final Provider<SyncPhotosNowUseCase> syncPhotosNowUseCaseProvider =
    Provider<SyncPhotosNowUseCase>(
  (Ref ref) => SyncPhotosNowUseCase(ref.watch(photoSyncTriggerProvider)),
);

final Provider<DeleteLocalSyncedPhotosUseCase>
    deleteLocalSyncedPhotosUseCaseProvider =
    Provider<DeleteLocalSyncedPhotosUseCase>(
  (Ref ref) =>
      DeleteLocalSyncedPhotosUseCase(ref.watch(cameraRepositoryProvider)),
);
