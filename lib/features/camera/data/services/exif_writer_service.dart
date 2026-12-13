import 'dart:io';

import 'package:flutter/services.dart';
import 'package:native_exif/native_exif.dart';

import '../../domain/entities/photo_capture_models.dart';
import '../../domain/services/i_exif_writer_service.dart';

/// Ghi thẻ siêu dữ liệu EXIF GPS & thời gian bằng `native_exif` (truyền toàn bộ giá trị dạng `String`).
class ExifWriterService implements IExifWriterService {
  ExifWriterService({
    Future<Exif> Function(String path)? exifOpener,
    this._isAndroidOverride,
  }) : _exifOpener = exifOpener ?? Exif.fromPath;

  final Future<Exif> Function(String path) _exifOpener;
  final bool? _isAndroidOverride;

  bool get _isAndroid => _isAndroidOverride ?? Platform.isAndroid;

  @override
  Future<bool> writeExif({
    required String jpegFilePath,
    required PhotoGpsFix gpsFix,
  }) async {
    Exif? exif;
    try {
      exif = await _exifOpener(jpegFilePath);
      final Map<String, String> attributes = buildAttributes(
        gpsFix: gpsFix,
        isAndroid: _isAndroid,
      );
      await exif.writeAttributes(attributes);
      return true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    } finally {
      if (exif != null && exif.active) {
        try {
          await exif.close();
        } catch (_) {
          // Bỏ qua lỗi đóng handle EXIF khi kết thúc.
        }
      }
    }
  }

  /// Tạo bảng thuộc tính EXIF toàn bộ giá trị `String` tương thích Android `NativeExifPlugin.kt` & iOS `NativeExifPlugin.swift`.
  static Map<String, String> buildAttributes({
    required PhotoGpsFix gpsFix,
    required bool isAndroid,
  }) {
    final DateTime localTime = gpsFix.capturedAt.toLocal();
    final DateTime utcTime = gpsFix.capturedAt.toUtc();

    final String exifLocalDateTime = _formatExifDateTime(localTime);
    final String gpsDateStamp = _formatExifDate(utcTime);
    final String gpsTimeStamp = _formatExifTime(utcTime);

    final Map<String, String> attributes = <String, String>{
      'GPSLatitude': gpsFix.latitude.abs().toStringAsFixed(6),
      'GPSLatitudeRef': gpsFix.latitude < 0 ? 'S' : 'N',
      'GPSLongitude': gpsFix.longitude.abs().toStringAsFixed(6),
      'GPSLongitudeRef': gpsFix.longitude < 0 ? 'W' : 'E',
      'DateTimeOriginal': exifLocalDateTime,
      'DateTimeDigitized': exifLocalDateTime,
      'GPSTimeStamp': gpsTimeStamp,
      'GPSDateStamp': gpsDateStamp,
      'Orientation': '1',
    };

    final double? altitude = gpsFix.altitude;
    if (altitude != null && altitude.isFinite) {
      attributes['GPSAltitude'] = isAndroid
          ? '${(altitude.abs() * 100).round()}/100'
          : altitude.abs().toStringAsFixed(2);
      attributes['GPSAltitudeRef'] = altitude < 0 ? '1' : '0';
    }

    return attributes;
  }

  static String _formatExifDate(DateTime dt) {
    final String y = dt.year.toString().padLeft(4, '0');
    final String m = dt.month.toString().padLeft(2, '0');
    final String d = dt.day.toString().padLeft(2, '0');
    return '$y:$m:$d';
  }

  static String _formatExifTime(DateTime dt) {
    final String h = dt.hour.toString().padLeft(2, '0');
    final String m = dt.minute.toString().padLeft(2, '0');
    final String s = dt.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  static String _formatExifDateTime(DateTime dt) {
    return '${_formatExifDate(dt)} ${_formatExifTime(dt)}';
  }
}
