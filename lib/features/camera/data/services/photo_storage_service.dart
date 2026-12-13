import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../../core/constants/tracking_defaults.dart';
import '../../../../core/utils/sha256_helper.dart';
import '../../domain/services/i_photo_storage_service.dart';

/// Quản lý lưu trữ tệp ảnh bền vững tại `<appDocDir>/patrol_photos/<patrol_id>/<photo_id>.jpg`.
class PhotoStorageService implements IPhotoStorageService {
  PhotoStorageService({
    Future<Directory> Function()? documentsDirectoryProvider,
  }) : _documentsDirectoryProvider =
            documentsDirectoryProvider ?? getApplicationDocumentsDirectory;

  final Future<Directory> Function() _documentsDirectoryProvider;

  @override
  Future<String> resolvePhotoFilePath({
    required String patrolId,
    required String photoId,
  }) async {
    final Directory docDir = await _documentsDirectoryProvider();
    return p.join(
      docDir.path,
      TrackingDefaults.photoFolderName,
      patrolId,
      '$photoId.jpg',
    );
  }

  @override
  Future<void> writePhotoBytes({
    required String filePath,
    required Uint8List bytes,
  }) async {
    final File file = File(filePath);
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes, flush: true);
  }

  @override
  Future<bool> deleteLocalFileIfExists(String filePath) async {
    final File file = File(filePath);
    if (!await file.exists()) {
      return false;
    }
    await file.delete();
    return true;
  }

  @override
  Future<bool> fileExists(String filePath) {
    return File(filePath).exists();
  }

  @override
  Future<({int fileSizeBytes, String fileSha256})> measureFileIntegrity(
    String filePath,
  ) async {
    final File file = File(filePath);
    final int fileSizeBytes = await file.length();
    final String fileSha256 = await Sha256Helper.sha256HexFromFile(file);
    return (fileSizeBytes: fileSizeBytes, fileSha256: fileSha256);
  }
}
