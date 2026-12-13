import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

/// Tiện ích tạo JPEG hợp lệ, đọc kích thước, kiểm tra EXIF, SHA-256 và watermark.
abstract final class MediaFixtures {
  static final RegExp _watermarkDatePattern =
      RegExp(r'\d{2}/\d{2}/\d{4}\s+\d{2}:\d{2}:\d{2}');
  static final RegExp _exifDatePattern =
      RegExp(r'^\d{4}:\d{2}:\d{2}\s+\d{2}:\d{2}:\d{2}$');

  /// Tạo một ảnh JPEG tổng hợp hợp lệ (SOI/EOI chuẩn, không nén rỗng).
  static Uint8List createValidJpeg({
    int width = 640,
    int height = 480,
    int quality = 86,
  }) {
    final img.Image canvas = img.Image(
      width: width,
      height: height,
      numChannels: 3,
    );
    img.fill(canvas, color: img.ColorUint8.rgb(24, 92, 165));
    img.fillRect(
      canvas,
      x1: width ~/ 6,
      y1: height ~/ 6,
      x2: (width * 5) ~/ 6,
      y2: (height * 5) ~/ 6,
      color: img.ColorUint8.rgb(52, 134, 212),
    );
    img.fillRect(
      canvas,
      x1: width ~/ 3,
      y1: height ~/ 3,
      x2: (width * 2) ~/ 3,
      y2: (height * 2) ~/ 3,
      color: img.ColorUint8.rgb(230, 110, 30),
    );
    return img.encodeJpg(canvas, quality: quality);
  }

  /// Tạo ảnh JPEG kích thước lớn hơn ngưỡng `1920px` để kiểm thử nén/resize.
  static Uint8List createOversizedJpeg({
    int width = 2560,
    int height = 1440,
    int quality = 80,
  }) {
    return createValidJpeg(width: width, height: height, quality: quality);
  }

  /// Kiểm tra byte JPEG có đủ SOI (`0xFF 0xD8`), EOI (`0xFF 0xD9`) và header hợp lệ.
  static bool isValidJpeg(Uint8List bytes) {
    if (bytes.length < 4 ||
        bytes[0] != 0xFF ||
        bytes[1] != 0xD8 ||
        bytes[bytes.length - 2] != 0xFF ||
        bytes[bytes.length - 1] != 0xD9) {
      return false;
    }
    return img.JpegDecoder().isValidFile(bytes);
  }

  /// Đọc nhanh chiều rộng/cao từ header JPEG.
  static ({int width, int height})? readJpegDimensions(Uint8List bytes) {
    final img.DecodeInfo? info = img.JpegDecoder().startDecode(bytes);
    if (info == null) {
      return null;
    }
    return (width: info.width, height: info.height);
  }

  /// Tính mã băm SHA-256 dạng chuỗi 64 ký tự hex chữ thường.
  static String sha256Hex(List<int> bytes) => sha256.convert(bytes).toString();

  /// Đọc file trên đĩa và tính SHA-256 hex.
  static Future<String> fileSha256Hex(File file) async {
    final Uint8List bytes = await file.readAsBytes();
    return sha256Hex(bytes);
  }

  /// Giải mã dữ liệu EXIF nhúng trong byte JPEG.
  static img.ExifData? decodeJpegExif(Uint8List bytes) =>
      img.decodeJpgExif(bytes);

  /// Trích xuất bản tóm tắt các thẻ EXIF GPS & DateTime từ byte JPEG.
  static Map<String, Object?> readExifSummary(Uint8List bytes) {
    final img.ExifData? exif = decodeJpegExif(bytes);
    if (exif == null) {
      return <String, Object?>{};
    }
    return <String, Object?>{
      'GPSLatitudeRef': exif.gpsIfd[0x0001]?.toString(),
      'GPSLatitude': exif.gpsIfd[0x0002]?.toString(),
      'GPSLongitudeRef': exif.gpsIfd[0x0003]?.toString(),
      'GPSLongitude': exif.gpsIfd[0x0004]?.toString(),
      'GPSAltitude': exif.gpsIfd[0x0006]?.toString(),
      'DateTimeOriginal': exif.exifIfd['DateTimeOriginal']?.toString(),
      'DateTimeDigitized': exif.exifIfd['DateTimeDigitized']?.toString(),
    };
  }

  /// Kiểm tra các thẻ EXIF từ `native_exif` stub khớp với tọa độ kỳ vọng.
  static void verifyStubbedExifAttributes(
    Map<String, Object>? attrs, {
    required double expectedLat,
    required double expectedLng,
    bool expectOriginalDate = true,
  }) {
    expect(attrs, isNotNull);
    final Map<String, Object> nonNullAttrs = attrs!;

    final String expectedLatRef = expectedLat >= 0 ? 'N' : 'S';
    final String expectedLngRef = expectedLng >= 0 ? 'E' : 'W';
    expect(nonNullAttrs['GPSLatitudeRef'], expectedLatRef);
    expect(nonNullAttrs['GPSLongitudeRef'], expectedLngRef);

    final num? latVal = _asNum(nonNullAttrs['GPSLatitude']);
    final num? lngVal = _asNum(nonNullAttrs['GPSLongitude']);
    expect(latVal, isNotNull);
    expect(lngVal, isNotNull);
    expect(latVal!.toDouble(), closeTo(expectedLat.abs(), 1e-5));
    expect(lngVal!.toDouble(), closeTo(expectedLng.abs(), 1e-5));

    if (expectOriginalDate) {
      final Object? originalDate = nonNullAttrs['DateTimeOriginal'];
      expect(originalDate, isA<String>());
      expect(
        _exifDatePattern.hasMatch(originalDate! as String),
        isTrue,
        reason: 'DateTimeOriginal phải có dạng yyyy:MM:dd HH:mm:ss',
      );
      final Object? digitizedDate = nonNullAttrs['DateTimeDigitized'];
      expect(digitizedDate, isA<String>());
      expect(
        _exifDatePattern.hasMatch(digitizedDate! as String),
        isTrue,
        reason: 'DateTimeDigitized phải có dạng yyyy:MM:dd HH:mm:ss',
      );
    }
  }

  /// Kiểm tra chuỗi watermark CHỈ chứa Vĩ độ/Kinh độ và Ngày/Giờ chụp,
  /// tuyệt đối không lọt mã tuyến, tên tuyến, tên KTV hay ghi chú sự cố.
  static void assertWatermarkTextValid(
    String watermarkText, {
    required double latitude,
    required double longitude,
    List<String> forbiddenSubstrings = const <String>[],
  }) {
    expect(watermarkText, contains('Vĩ độ:'));
    expect(watermarkText, contains('Kinh độ:'));
    expect(watermarkText, contains(latitude.toStringAsFixed(6)));
    expect(watermarkText, contains(longitude.toStringAsFixed(6)));
    expect(
      _watermarkDatePattern.hasMatch(watermarkText),
      isTrue,
      reason: 'Watermark phải chứa dấu thời gian dd/MM/yyyy HH:mm:ss',
    );

    final String lowered = watermarkText.toLowerCase();
    for (final String forbidden in forbiddenSubstrings) {
      if (forbidden.trim().isEmpty) {
        continue;
      }
      expect(
        lowered.contains(forbidden.toLowerCase()),
        isFalse,
        reason: 'Watermark không được phép chứa "$forbidden"',
      );
    }
  }

  /// Tính sai khác trung bình RGB tại vùng 18% phía dưới ảnh để xác nhận
  /// watermark đã được vẽ trực tiếp lên pixel JPEG.
  static double bottomCornerMeanDifference(
    Uint8List originalJpeg,
    Uint8List watermarkedJpeg,
  ) {
    final img.Image? orig = img.decodeJpg(originalJpeg);
    final img.Image? marked = img.decodeJpg(watermarkedJpeg);
    if (orig == null || marked == null) {
      return 0.0;
    }

    final int w = math.min(orig.width, marked.width);
    final int h = math.min(orig.height, marked.height);
    if (w == 0 || h == 0) {
      return 0.0;
    }

    final int startY = (h * 0.82).floor();
    int totalDiff = 0;
    int channelSamples = 0;

    for (int y = startY; y < h; y++) {
      for (int x = 0; x < w; x++) {
        final img.Pixel p1 = orig.getPixel(x, y);
        final img.Pixel p2 = marked.getPixel(x, y);
        totalDiff += (p1.r.toInt() - p2.r.toInt()).abs();
        totalDiff += (p1.g.toInt() - p2.g.toInt()).abs();
        totalDiff += (p1.b.toInt() - p2.b.toInt()).abs();
        channelSamples += 3;
      }
    }

    if (channelSamples == 0) {
      return 0.0;
    }
    return totalDiff / channelSamples;
  }

  static num? _asNum(Object? value) {
    if (value is num) {
      return value;
    }
    if (value is String) {
      return num.tryParse(value);
    }
    return null;
  }
}
