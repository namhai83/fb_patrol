import 'dart:io';
import 'dart:typed_data';

import 'package:camera/camera.dart';

import '../../domain/constants/camera_strings_vi.dart';
import '../../domain/entities/photo_capture_models.dart';
import '../../domain/services/i_camera_capture_service.dart';

/// Dịch vụ chụp ảnh trực tiếp trong ứng dụng thông qua `package:camera`.
class CameraCaptureService implements ICameraCaptureService {
  CameraCaptureService({
    Future<List<CameraDescription>> Function()? availableCamerasProvider,
    CameraController Function(CameraDescription description)? controllerFactory,
  })  : _availableCamerasProvider =
            availableCamerasProvider ?? availableCameras,
        _controllerFactory = controllerFactory ?? _defaultControllerFactory;

  final Future<List<CameraDescription>> Function() _availableCamerasProvider;
  final CameraController Function(CameraDescription description)
      _controllerFactory;

  CameraController? _controller;

  /// Truy cập [CameraController] để màn hình M5 hiển thị `CameraPreview`.
  CameraController? get controller => _controller;

  @override
  bool get isInitialized => _controller?.value.isInitialized ?? false;

  @override
  Future<void> initialize() async {
    if (isInitialized) return;
    try {
      final List<CameraDescription> cameras = await _availableCamerasProvider();
      if (cameras.isEmpty) {
        throw const CameraCaptureException(CameraStringsVi.cameraInitError);
      }
      final CameraDescription selected = cameras.firstWhere(
        (CameraDescription c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final CameraController? previous = _controller;
      _controller = null;
      await previous?.dispose();
      final CameraController next = _controllerFactory(selected);
      try {
        await next.initialize();
      } catch (_) {
        try {
          await next.dispose();
        } catch (_) {}
        rethrow;
      }
      try {
        await next.setFlashMode(FlashMode.auto);
      } catch (_) {
        // Camera trước hoặc thiết bị/trình giả lập không có đèn flash: bỏ qua lỗi khởi tạo flash.
      }
      _controller = next;
    } on CameraCaptureException {
      rethrow;
    } catch (_) {
      throw const CameraCaptureException(CameraStringsVi.cameraInitError);
    }
  }

  @override
  Future<void> setFlashMode(CameraFlashOption flashOption) async {
    final CameraController? active = _controller;
    if (active == null || !active.value.isInitialized) return;
    final FlashMode mode = switch (flashOption) {
      CameraFlashOption.off => FlashMode.off,
      CameraFlashOption.auto => FlashMode.auto,
      CameraFlashOption.torch => FlashMode.torch,
    };
    try {
      await active.setFlashMode(mode);
    } on CameraException {
      throw const CameraCaptureException(CameraStringsVi.cameraFlashError);
    } catch (_) {
      throw const CameraCaptureException(CameraStringsVi.cameraFlashError);
    }
  }

  @override
  Future<Uint8List> takePictureBytes() async {
    final CameraController? active = _controller;
    if (active == null || !active.value.isInitialized) {
      throw const CameraCaptureException(
        CameraStringsVi.cameraNotInitializedError,
      );
    }
    try {
      final XFile xFile = await active.takePicture();
      final Uint8List bytes = await xFile.readAsBytes();
      // Dọn tệp tạm do OS camera plugin sinh ra (chỉ lưu bản đã đóng dấu trong Documents).
      try {
        final File tempFile = File(xFile.path);
        if (await tempFile.exists()) {
          await tempFile.delete();
        }
      } catch (_) {}
      return bytes;
    } on CameraCaptureException {
      rethrow;
    } catch (_) {
      throw const CameraCaptureException(CameraStringsVi.cameraCaptureError);
    }
  }

  @override
  Future<void> dispose() async {
    final CameraController? active = _controller;
    _controller = null;
    if (active != null) {
      await active.dispose();
    }
  }

  static CameraController _defaultControllerFactory(
    CameraDescription description,
  ) {
    return CameraController(
      description,
      ResolutionPreset.high,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.jpeg,
    );
  }
}
