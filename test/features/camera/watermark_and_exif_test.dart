import 'package:fiber_patrol/features/camera/data/services/exif_writer_service.dart';
import 'package:fiber_patrol/features/camera/data/services/watermark_processor.dart';
import 'package:fiber_patrol/features/camera/domain/entities/photo_capture_models.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('WatermarkProcessor (Isolate.run + package:image)', () {
    const WatermarkProcessor processor = WatermarkProcessor();
    final WatermarkPayload samplePayload = WatermarkPayload(
      latitude: 21.028511,
      longitude: 105.804817,
      capturedAt: DateTime(2026, 11, 29, 14, 46, 5),
    );

    Uint8List makeSolidJpeg(
      int width,
      int height, {
      int r = 40,
      int g = 110,
      int b = 180,
      int? exifOrientation,
    }) {
      final img.Image image = img.Image(width: width, height: height);
      img.fill(image, color: img.ColorRgb8(r, g, b));
      if (exifOrientation != null) {
        image.exif.imageIfd.orientation = exifOrientation;
      }
      return Uint8List.fromList(img.encodeJpg(image, quality: 92));
    }

    test('thu nhỏ ảnh ngang 2400x1800 -> 1920x1440, vẽ dải nền tối + chữ trắng tiếng Việt', () async {
      final Uint8List sourceBytes = makeSolidJpeg(2400, 1800);

      final ({Uint8List jpegBytes, String watermarkText}) result =
          await processor.applyWatermark(
        sourceJpegBytes: sourceBytes,
        payload: samplePayload,
      );

      expect(
        result.watermarkText,
        'Vĩ độ: 21.028511 | Kinh độ: 105.804817\n29/11/2026 14:46:05',
      );
      expect(result.watermarkText, isNot(contains('TUYEN')));
      expect(result.watermarkText, isNot(contains('Nguyen')));

      final img.Image? out = img.decodeJpg(result.jpegBytes);
      expect(out, isNotNull);
      expect(out!.width, 1920);
      expect(out.height, 1440);

      // Vùng phía trên ảnh giữ nguyên màu nền xanh dương ban đầu (~40, 110, 180).
      final img.Pixel topPixel = out.getPixel(100, 100);
      expect(topPixel.b.toInt(), greaterThan(150));
      expect(topPixel.r.toInt(), lessThan(70));

      // Vùng đáy ảnh có dải nền tối bán trong suốt + các pixel chữ trắng sáng (bao gồm vùng 'Vĩ độ').
      int brightWhitePixelsInLeftBanner = 0;
      int darkBannerPixels = 0;
      for (int y = out.height - 140; y < out.height; y++) {
        for (int x = 10; x < 420; x++) {
          final img.Pixel px = out.getPixel(x, y);
          final int pr = px.r.toInt();
          final int pg = px.g.toInt();
          final int pb = px.b.toInt();
          if (pr > 210 && pg > 210 && pb > 210) {
            brightWhitePixelsInLeftBanner++;
          } else if (pr < 30 && pg < 55 && pb < 80) {
            darkBannerPixels++;
          }
        }
      }
      expect(darkBannerPixels, greaterThan(1000));
      expect(brightWhitePixelsInLeftBanner, greaterThan(120));
    });

    test('thu nhỏ ảnh dọc 1800x2400 -> 1440x1920 và giữ tỷ lệ khung hình', () async {
      final Uint8List sourceBytes = makeSolidJpeg(1800, 2400);
      final ({Uint8List jpegBytes, String watermarkText}) result =
          await processor.applyWatermark(
        sourceJpegBytes: sourceBytes,
        payload: samplePayload,
      );

      final img.Image? out = img.decodeJpg(result.jpegBytes);
      expect(out, isNotNull);
      expect(out!.width, 1440);
      expect(out.height, 1920);
    });

    test('xoay ảnh theo EXIF Orientation = 6 trước khi đo kích thước và đóng dấu', () async {
      final Uint8List rotatedSource = makeSolidJpeg(
        2400,
        1800,
        exifOrientation: 6,
      );
      final ({Uint8List jpegBytes, String watermarkText}) result =
          await processor.applyWatermark(
        sourceJpegBytes: rotatedSource,
        payload: samplePayload,
      );

      final img.Image? out = img.decodeJpg(result.jpegBytes);
      expect(out, isNotNull);
      // 2400x1800 với Orientation=6 xoay 90° thành ảnh dọc 1800x2400 -> thu nhỏ thành 1440x1920.
      expect(out!.width, 1440);
      expect(out.height, 1920);
    });

    test('KHÔNG phóng to ảnh nhỏ hơn 1920px (640x480 giữ nguyên 640x480)', () async {
      final Uint8List smallSource = makeSolidJpeg(640, 480);
      final ({Uint8List jpegBytes, String watermarkText}) result =
          await processor.applyWatermark(
        sourceJpegBytes: smallSource,
        payload: samplePayload,
      );

      final img.Image? out = img.decodeJpg(result.jpegBytes);
      expect(out, isNotNull);
      expect(out!.width, 640);
      expect(out.height, 480);

      int whiteGlyphPixels = 0;
      for (int y = out.height - 90; y < out.height; y++) {
        for (int x = 0; x < 300; x++) {
          final img.Pixel px = out.getPixel(x, y);
          if (px.r > 200 && px.g > 200 && px.b > 200) {
            whiteGlyphPixels++;
          }
        }
      }
      expect(whiteGlyphPixels, greaterThan(40));
    });

    test('ném PhotoProcessingException khi bytes ảnh bị hỏng', () async {
      await expectLater(
        processor.applyWatermark(
          sourceJpegBytes: Uint8List.fromList(<int>[1, 2, 3, 4]),
          payload: samplePayload,
        ),
        throwsA(isA<PhotoProcessingException>()),
      );
    });
  });

  group('ExifWriterService (MethodChannel native_exif mock)', () {
    const MethodChannel channel = MethodChannel('native_exif');

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('ghi đúng giá trị String cho Nam/Tây bán cầu (S/W), độ cao âm, ngày giờ và luôn gọi close()', () async {
      final List<String> methodCalls = <String>[];
      Map<Object?, Object?>? capturedAttributes;

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
        methodCalls.add(call.method);
        if (call.method == 'initPath') {
          return 42;
        }
        if (call.method == 'setAttributes') {
          final Map<Object?, Object?> args =
              call.arguments as Map<Object?, Object?>;
          capturedAttributes = args['values'] as Map<Object?, Object?>;
          return null;
        }
        if (call.method == 'close') {
          return null;
        }
        return null;
      });

      final ExifWriterService androidWriter =
          ExifWriterService(isAndroidOverride: true);
      final DateTime captureLocal = DateTime(2026, 11, 29, 14, 46, 5);
      final bool ok = await androidWriter.writeExif(
        jpegFilePath: '/tmp/sample.jpg',
        gpsFix: PhotoGpsFix(
          latitude: -33.868812,
          longitude: -151.209345,
          altitude: -12.34,
          capturedAt: captureLocal,
          source: PhotoGpsFixSource.live,
        ),
      );

      expect(ok, isTrue);
      expect(methodCalls, <String>['initPath', 'setAttributes', 'close']);
      expect(capturedAttributes, isNotNull);

      for (final Object? value in capturedAttributes!.values) {
        expect(value, isA<String>());
      }
      expect(capturedAttributes!['GPSLatitude'], '33.868812');
      expect(capturedAttributes!['GPSLatitudeRef'], 'S');
      expect(capturedAttributes!['GPSLongitude'], '151.209345');
      expect(capturedAttributes!['GPSLongitudeRef'], 'W');
      expect(capturedAttributes!['GPSAltitude'], '1234/100');
      expect(capturedAttributes!['GPSAltitudeRef'], '1');
      expect(capturedAttributes!['DateTimeOriginal'], '2026:11:29 14:46:05');
      expect(capturedAttributes!['DateTimeDigitized'], '2026:11:29 14:46:05');
      expect(capturedAttributes!['Orientation'], '1');
      expect(
        capturedAttributes!['GPSDateStamp'],
        matches(RegExp(r'^\d{4}:\d{2}:\d{2}$')),
      );
      expect(
        capturedAttributes!['GPSTimeStamp'],
        matches(RegExp(r'^\d{2}:\d{2}:\d{2}$')),
      );
    });

    test('ghi đúng N/E và độ cao thập phân trên iOS', () async {
      Map<Object?, Object?>? capturedAttributes;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
        if (call.method == 'initPath') return 7;
        if (call.method == 'setAttributes') {
          capturedAttributes = (call.arguments as Map<Object?, Object?>)['values']
              as Map<Object?, Object?>;
        }
        return null;
      });

      final ExifWriterService iosWriter =
          ExifWriterService(isAndroidOverride: false);
      final bool ok = await iosWriter.writeExif(
        jpegFilePath: '/tmp/sample_ios.jpg',
        gpsFix: PhotoGpsFix(
          latitude: 21.028511,
          longitude: 105.804817,
          altitude: 42.5,
          capturedAt: DateTime.utc(2026, 11, 29, 7, 46, 5),
          source: PhotoGpsFixSource.live,
        ),
      );

      expect(ok, isTrue);
      expect(capturedAttributes!['GPSLatitude'], '21.028511');
      expect(capturedAttributes!['GPSLatitudeRef'], 'N');
      expect(capturedAttributes!['GPSLongitude'], '105.804817');
      expect(capturedAttributes!['GPSLongitudeRef'], 'E');
      expect(capturedAttributes!['GPSAltitude'], '42.50');
      expect(capturedAttributes!['GPSAltitudeRef'], '0');
    });

    test('trả về false an toàn và vẫn gọi close() khi native plugin lỗi', () async {
      bool closed = false;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
        if (call.method == 'initPath') return 9;
        if (call.method == 'setAttributes') {
          throw PlatformException(code: 'EXIF_ERR', message: 'write failed');
        }
        if (call.method == 'close') {
          closed = true;
          return null;
        }
        return null;
      });

      final ExifWriterService writer = ExifWriterService(isAndroidOverride: true);
      final bool ok = await writer.writeExif(
        jpegFilePath: '/tmp/broken.jpg',
        gpsFix: PhotoGpsFix(
          latitude: 21.0,
          longitude: 105.0,
          capturedAt: DateTime.utc(2026, 11, 29, 7, 0, 0),
          source: PhotoGpsFixSource.live,
        ),
      );

      expect(ok, isFalse);
      expect(closed, isTrue);
    });

    test('trả về false an toàn khi thiếu plugin (MissingPluginException)', () async {
      // Không đăng ký mock handler -> MissingPluginException.
      final ExifWriterService writer = ExifWriterService(isAndroidOverride: true);
      final bool ok = await writer.writeExif(
        jpegFilePath: '/tmp/headless.jpg',
        gpsFix: PhotoGpsFix(
          latitude: 21.0,
          longitude: 105.0,
          capturedAt: DateTime.utc(2026, 11, 29, 7, 0, 0),
          source: PhotoGpsFixSource.live,
        ),
      );

      expect(ok, isFalse);
    });
  });
}
