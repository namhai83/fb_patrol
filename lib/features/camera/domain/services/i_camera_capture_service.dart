import 'dart:typed_data';

/// Tùy chọn đèn flash khi chụp ảnh trong ứng dụng (Pure Dart).
enum CameraFlashOption {
  off,
  auto,
  torch,
}

/// Giao diện trừu tượng hóa dịch vụ camera trong ứng dụng (Pure Dart).
abstract interface class ICameraCaptureService {
  bool get isInitialized;

  Future<void> initialize();

  Future<void> setFlashMode(CameraFlashOption flashOption);

  Future<Uint8List> takePictureBytes();

  Future<void> dispose();
}
