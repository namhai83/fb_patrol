import 'dart:io';

import 'package:camera/camera.dart';
import 'package:drift/native.dart';
import 'package:fiber_patrol/core/constants/app_strings_vi.dart';
import 'package:fiber_patrol/core/database/app_database.dart';
import 'package:fiber_patrol/core/database/connection/database_connection.dart';
import 'package:fiber_patrol/features/camera/data/services/camera_capture_service.dart';
import 'package:fiber_patrol/features/camera/data/services/photo_storage_service.dart';
import 'package:fiber_patrol/features/camera/domain/constants/camera_strings_vi.dart';
import 'package:fiber_patrol/features/camera/domain/entities/photo_capture_models.dart';
import 'package:fiber_patrol/features/camera/domain/services/i_exif_writer_service.dart';
import 'package:fiber_patrol/features/camera/domain/services/i_photo_gps_fix_resolver.dart';
import 'package:fiber_patrol/features/camera/domain/services/i_photo_sync_trigger.dart';
import 'package:fiber_patrol/features/camera/presentation/providers/photo_dependencies_provider.dart';
import 'package:fiber_patrol/features/camera/presentation/screens/in_app_camera_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _NoopExifWriter implements IExifWriterService {
  @override
  Future<bool> writeExif({
    required String jpegFilePath,
    required PhotoGpsFix gpsFix,
  }) async =>
      true;
}

class _NoopPhotoSyncTrigger implements IPhotoSyncTrigger {
  @override
  Future<PhotoSyncProgress> syncPhotosNow({
    required String patrolId,
    void Function(PhotoSyncProgress progress)? onProgress,
  }) async =>
      const PhotoSyncProgress.idle();

  @override
  Future<void> triggerAutoSyncIfEnabled({required String patrolId}) async {}
}

class _FixedGpsFixResolver implements IPhotoGpsFixResolver {
  @override
  Future<PhotoGpsFix?> resolveFix({
    required String patrolId,
    PhotoGpsFix? liveFix,
  }) async {
    return PhotoGpsFix(
      latitude: 10.776889,
      longitude: 106.700806,
      accuracy: 4.5,
      capturedAt: DateTime.utc(2026, 12, 6, 6, 0),
      source: PhotoGpsFixSource.live,
    );
  }
}

void main() {
  testWidgets(
    'InAppCameraScreen displays Simulator fallback when no physical camera exists and creates sample photo with watermark',
    (WidgetTester tester) async {
      final Directory tempDir = Directory.systemTemp.createTempSync(
        'fiber_patrol_cam_fallback_',
      );
      final AppDatabase db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(() async {
        await db.close().timeout(
          const Duration(seconds: 2),
          onTimeout: () {},
        );
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });

      const String patrolId = 'patrol-sim-cam-01';
      await db.patrolSessionDao.insertSession(
        PatrolSessionsCompanion.insert(
          id: patrolId,
          technicianId: 'tech-sim-01',
          technicianEmail: 'tech@fiberpatrol.vn',
          technicianName: 'KTV Simulator',
          routeCode: 'TUYEN-SIM',
          patrolName: 'Kiểm tra Simulator',
          startedAt: '2026-12-06T06:00:00Z',
          createdAt: '2026-12-06T06:00:00Z',
          updatedAt: '2026-12-06T06:00:00Z',
        ),
      );

      final CameraCaptureService noCamService = CameraCaptureService(
        availableCamerasProvider: () async => <CameraDescription>[],
      );

      await tester.pumpWidget(
        ProviderScope(
          retry: (int _, Object _) => null,
          overrides: <dynamic>[
            appDatabaseProvider.overrideWithValue(db),
            cameraCaptureServiceProvider.overrideWithValue(noCamService),
            exifWriterServiceProvider.overrideWithValue(_NoopExifWriter()),
            photoSyncTriggerProvider.overrideWithValue(_NoopPhotoSyncTrigger()),
            photoStorageServiceProvider.overrideWithValue(
              PhotoStorageService(documentsDirectoryProvider: () async => tempDir),
            ),
            photoGpsFixResolverProvider.overrideWithValue(_FixedGpsFixResolver()),
          ].cast(),
          child: const MaterialApp(
            home: InAppCameraScreen(patrolId: patrolId),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(
        find.text(CameraStringsVi.simulatorCameraFallbackHint),
        findsOneWidget,
      );
      expect(
        find.text(CameraStringsVi.pickPhotoFromDeviceButton),
        findsOneWidget,
      );
      expect(
        find.text(CameraStringsVi.createSamplePhotoButton),
        findsOneWidget,
      );

      await tester.tap(find.text(CameraStringsVi.createSamplePhotoButton));
      await tester.pump();
      for (int i = 0; i < 100; i++) {
        if (find.textContaining('Watermark:').evaluate().isNotEmpty) {
          break;
        }
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
      }

      expect(find.textContaining('Watermark:'), findsOneWidget);
      expect(find.text(AppStringsVi.savePhotoButton), findsOneWidget);

      final List<PatrolPhotoRow> saved =
          await db.patrolPhotoDao.getPhotosForPatrol(patrolId);
      expect(saved, hasLength(1));
      expect(File(saved.single.localFilePath).existsSync(), isTrue);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
    },
  );
}
