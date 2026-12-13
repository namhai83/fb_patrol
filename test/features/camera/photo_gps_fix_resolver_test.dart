import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:fiber_patrol/core/constants/app_strings_vi.dart';
import 'package:fiber_patrol/core/database/app_database.dart';
import 'package:fiber_patrol/features/camera/data/repositories/camera_repository_impl.dart';
import 'package:fiber_patrol/features/camera/data/services/photo_gps_fix_resolver.dart';
import 'package:fiber_patrol/features/camera/data/services/photo_storage_service.dart';
import 'package:fiber_patrol/features/camera/data/services/watermark_processor.dart';
import 'package:fiber_patrol/features/camera/domain/entities/photo_capture_models.dart';
import 'package:fiber_patrol/features/camera/domain/services/i_exif_writer_service.dart';
import 'package:fiber_patrol/features/camera/domain/services/watermark_text_formatter.dart';
import 'package:fiber_patrol/features/camera/domain/usecases/capture_patrol_photo_usecase.dart';
import 'package:fiber_patrol/features/camera/domain/usecases/resolve_photo_gps_fix_usecase.dart';
import 'package:fiber_patrol/core/config/sync_modes.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image/image.dart' as img;
import 'dart:io';
import 'dart:typed_data';

class _NoopExifWriter implements IExifWriterService {
  @override
  Future<bool> writeExif({
    required String jpegFilePath,
    required PhotoGpsFix gpsFix,
  }) async =>
      true;
}

Position _makePosition({
  required double latitude,
  required double longitude,
  double altitude = 15.0,
  double accuracy = 6.0,
}) {
  return Position(
    longitude: longitude,
    latitude: latitude,
    timestamp: DateTime.utc(2026, 11, 30, 12, 0, 0),
    accuracy: accuracy,
    altitude: altitude,
    altitudeAccuracy: 3.0,
    heading: 0.0,
    headingAccuracy: 0.0,
    speed: 0.0,
    speedAccuracy: 0.0,
  );
}

void main() {
  late AppDatabase db;
  late Directory tempDir;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    tempDir = await Directory.systemTemp.createTemp('fp_cam_gps_test_');
    const String now = '2026-11-30T10:00:00.000Z';
    await db.patrolSessionDao.insertSession(
      PatrolSessionsCompanion.insert(
        id: 'patrol-1',
        technicianId: 'tech-1',
        technicianEmail: 'ktv@vn.vn',
        technicianName: 'Nguyễn Văn A',
        routeCode: 'TUYEN-HN-01',
        patrolName: 'Tuần tra tuyến HN-01',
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

  group('PhotoGpsFixResolver & Null Island Guard', () {
    test('ưu tiên liveFix hợp lệ và gắn nhãn GPS sẵn sàng', () async {
      await db.gpsPointDao.insertPoint(
        GpsPointsCompanion.insert(
          id: 'pt-1',
          patrolId: 'patrol-1',
          sequenceNo: 1,
          latitude: 10.776889,
          longitude: 106.700806,
          timestamp: '2026-11-30T10:01:00.000Z',
          createdAt: '2026-11-30T10:01:00.000Z',
        ),
      );

      final PhotoGpsFixResolver resolver = PhotoGpsFixResolver(
        gpsPointDao: db.gpsPointDao,
        lastKnownPositionProvider: () async =>
            _makePosition(latitude: 16.0, longitude: 108.0),
      );
      final ResolvePhotoGpsFixUseCase useCase =
          ResolvePhotoGpsFixUseCase(resolver);

      final PhotoGpsFix? fix = await useCase(
        patrolId: 'patrol-1',
        liveFix: PhotoGpsFix(
          latitude: 21.028511,
          longitude: 105.804817,
          capturedAt: DateTime.utc(2026, 11, 30, 10, 5, 0),
          source: PhotoGpsFixSource.live,
        ),
      );

      expect(fix, isNotNull);
      expect(fix!.source, PhotoGpsFixSource.live);
      expect(fix.isLastKnown, isFalse);
      expect(fix.statusMessageVi, startsWith('GPS sẵn sàng:'));
      expect(fix.statusMessageVi, contains('21.028511'));
    });

    test('bỏ qua Null Island (0.0, 0.0) và fallback sang điểm GPS gần nhất của phiên', () async {
      await db.gpsPointDao.insertPoint(
        GpsPointsCompanion.insert(
          id: 'pt-valid',
          patrolId: 'patrol-1',
          sequenceNo: 1,
          latitude: 21.028500,
          longitude: 105.804800,
          timestamp: '2026-11-30T10:01:00.000Z',
          createdAt: '2026-11-30T10:01:00.000Z',
        ),
      );
      await db.gpsPointDao.insertPoint(
        GpsPointsCompanion.insert(
          id: 'pt-null-island',
          patrolId: 'patrol-1',
          sequenceNo: 2,
          latitude: 0.0,
          longitude: 0.0,
          timestamp: '2026-11-30T10:02:00.000Z',
          createdAt: '2026-11-30T10:02:00.000Z',
        ),
      );

      final PhotoGpsFixResolver resolver = PhotoGpsFixResolver(
        gpsPointDao: db.gpsPointDao,
        lastKnownPositionProvider: () async =>
            _makePosition(latitude: 16.0, longitude: 108.0),
      );

      final PhotoGpsFix? fix = await resolver.resolveFix(
        patrolId: 'patrol-1',
        liveFix: PhotoGpsFix(
          latitude: 0.0,
          longitude: 0.0,
          capturedAt: DateTime.utc(2026, 11, 30, 10, 5, 0),
          source: PhotoGpsFixSource.live,
        ),
      );

      expect(fix, isNotNull);
      expect(fix!.source, PhotoGpsFixSource.sessionLastPoint);
      expect(fix.isLastKnown, isTrue);
      expect(fix.latitude, 21.028500);
      expect(fix.longitude, 105.804800);
      expect(fix.statusMessageVi, startsWith('Đang dùng vị trí gần nhất:'));
    });

    test('fallback sang Geolocator.getLastKnownPosition khi phiên chưa có điểm GPS hợp lệ', () async {
      final PhotoGpsFixResolver resolver = PhotoGpsFixResolver(
        gpsPointDao: db.gpsPointDao,
        lastKnownPositionProvider: () async =>
            _makePosition(latitude: 10.762622, longitude: 106.660172),
      );

      final PhotoGpsFix? fix = await resolver.resolveFix(
        patrolId: 'patrol-1',
        liveFix: PhotoGpsFix(
          latitude: 95.0, // WGS84 không hợp lệ
          longitude: 105.0,
          capturedAt: DateTime.utc(2026, 11, 30, 10, 5, 0),
          source: PhotoGpsFixSource.live,
        ),
      );

      expect(fix, isNotNull);
      expect(fix!.source, PhotoGpsFixSource.deviceLastKnown);
      expect(fix.isLastKnown, isTrue);
      expect(fix.latitude, 10.762622);
      expect(fix.statusMessageVi, startsWith('Đang dùng vị trí gần nhất:'));
    });

    test('trả về null khi live, phiên và getLastKnownPosition đều null hoặc Null Island / WGS84 sai', () async {
      await db.gpsPointDao.insertPoint(
        GpsPointsCompanion.insert(
          id: 'pt-zero',
          patrolId: 'patrol-1',
          sequenceNo: 1,
          latitude: 0.0,
          longitude: 0.0,
          timestamp: '2026-11-30T10:01:00.000Z',
          createdAt: '2026-11-30T10:01:00.000Z',
        ),
      );

      final PhotoGpsFixResolver resolver = PhotoGpsFixResolver(
        gpsPointDao: db.gpsPointDao,
        lastKnownPositionProvider: () async =>
            _makePosition(latitude: 0.0, longitude: 0.0),
      );

      expect(
        await resolver.resolveFix(patrolId: 'patrol-1', liveFix: null),
        isNull,
      );
      expect(
        await resolver.resolveFix(
          patrolId: 'patrol-1',
          liveFix: PhotoGpsFix(
            latitude: 21.0,
            longitude: 200.0,
            capturedAt: DateTime.utc(2026, 11, 30, 10, 5, 0),
            source: PhotoGpsFixSource.live,
          ),
        ),
        isNull,
      );
    });

    test('CapturePatrolPhotoUseCase chặn chụp khi thiếu GPS hợp lệ hoặc Null Island và KHÔNG ghi file/CSDL', () async {
      final PhotoStorageService storage = PhotoStorageService(
        documentsDirectoryProvider: () async => tempDir,
      );
      final PhotoGpsFixResolver resolver = PhotoGpsFixResolver(
        gpsPointDao: db.gpsPointDao,
        lastKnownPositionProvider: () async =>
            _makePosition(latitude: 0.0, longitude: 0.0),
      );
      final CameraRepositoryImpl repo = CameraRepositoryImpl(
        database: db,
        gpsFixResolver: resolver,
        watermarkProcessor: const WatermarkProcessor(),
        exifWriterService: _NoopExifWriter(),
        storageService: storage,
        readPhotoSyncMode: () => PhotoSyncMode.manual,
      );
      final CapturePatrolPhotoUseCase captureUseCase =
          CapturePatrolPhotoUseCase(repo);

      final Uint8List sourceJpeg = Uint8List.fromList(
        img.encodeJpg(img.Image(width: 320, height: 240)),
      );

      await expectLater(
        captureUseCase(
          patrolId: 'patrol-1',
          sourceJpegBytes: sourceJpeg,
          liveFix: PhotoGpsFix(
            latitude: 0.0,
            longitude: 0.0,
            capturedAt: DateTime.utc(2026, 11, 30, 10, 5, 0),
            source: PhotoGpsFixSource.live,
          ),
        ),
        throwsA(
          isA<MissingValidGpsFixException>().having(
            (MissingValidGpsFixException e) => e.messageVi,
            'messageVi',
            AppStringsVi.zeroGpsFixWarning,
          ),
        ),
      );

      expect(await db.patrolPhotoDao.countForPatrol('patrol-1'), 0);
      expect(await db.syncOutboxDao.countActiveOutboxTasks(), 0);
      expect(tempDir.listSync(recursive: true), isEmpty);
    });
  });

  group('WatermarkTextFormatter', () {
    test('định dạng đúng chuẩn và từ chối Null Island / WGS84 sai', () {
      final DateTime sampleUtc = DateTime.utc(2026, 11, 29, 7, 46, 5);
      final String formatted = WatermarkTextFormatter.format(
        WatermarkPayload(
          latitude: 21.028511,
          longitude: 105.804817,
          capturedAt: sampleUtc,
        ),
      );

      expect(
        formatted,
        matches(
          RegExp(
            r'^Vĩ độ: -?\d+\.\d{6} \| Kinh độ: -?\d+\.\d{6}\n\d{2}/\d{2}/\d{4} \d{2}:\d{2}:\d{2}$',
          ),
        ),
      );
      expect(formatted, contains('Vĩ độ: 21.028511 | Kinh độ: 105.804817'));

      expect(
        () => WatermarkTextFormatter.assertValidPhotoCoordinates(0.0, 0.0),
        throwsA(isA<MissingValidGpsFixException>()),
      );
      expect(
        () => WatermarkTextFormatter.assertValidPhotoCoordinates(double.nan, 105.0),
        throwsA(isA<MissingValidGpsFixException>()),
      );
      expect(
        () => WatermarkTextFormatter.assertValidPhotoCoordinates(-91.0, 105.0),
        throwsA(isA<MissingValidGpsFixException>()),
      );
    });
  });
}
