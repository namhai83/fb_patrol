import 'dart:typed_data';

/// Giao diện quản lý lưu trữ tệp ảnh bền vững và đo toàn vẹn SHA-256 trên thiết bị (Pure Dart).
abstract interface class IPhotoStorageService {
  Future<String> resolvePhotoFilePath({
    required String patrolId,
    required String photoId,
  });

  Future<void> writePhotoBytes({
    required String filePath,
    required Uint8List bytes,
  });

  Future<bool> deleteLocalFileIfExists(String filePath);

  Future<bool> fileExists(String filePath);

  Future<({int fileSizeBytes, String fileSha256})> measureFileIntegrity(
    String filePath,
  );
}
