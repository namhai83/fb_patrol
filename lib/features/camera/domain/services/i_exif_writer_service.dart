import '../entities/photo_capture_models.dart';

/// Giao diện ghi thẻ siêu dữ liệu EXIF GPS & thời gian vào tệp JPEG trên đĩa (Pure Dart).
abstract interface class IExifWriterService {
  /// Trả về `true` nếu ghi EXIF thành công, `false` nếu thất bại (không làm mất ảnh).
  Future<bool> writeExif({
    required String jpegFilePath,
    required PhotoGpsFix gpsFix,
  });
}
