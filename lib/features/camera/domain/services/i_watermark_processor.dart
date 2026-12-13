import 'dart:typed_data';

import '../entities/photo_capture_models.dart';

/// Giao diện bộ xử lý nén ảnh & đóng dấu Watermark tọa độ GPS (Pure Dart).
abstract interface class IWatermarkProcessor {
  Future<({Uint8List jpegBytes, String watermarkText})> applyWatermark({
    required Uint8List sourceJpegBytes,
    required WatermarkPayload payload,
  });
}
