import 'dart:io';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;

import '../../../../core/constants/app_strings_vi.dart';
import '../../../../core/theme/app_theme.dart';
import '../../data/services/camera_capture_service.dart';
import '../../domain/constants/camera_strings_vi.dart';
import '../../domain/entities/patrol_photo_entity.dart';
import '../../domain/services/i_camera_capture_service.dart';
import '../providers/photo_dependencies_provider.dart';
import '../providers/photo_queue_provider.dart';

/// Màn hình 4: Chụp ảnh hiện trường gắn Watermark GPS & Ngày/Giờ (`/patrol/camera`).
class InAppCameraScreen extends ConsumerStatefulWidget {
  const InAppCameraScreen({
    super.key,
    required this.patrolId,
  });

  final String patrolId;

  @override
  ConsumerState<InAppCameraScreen> createState() => _InAppCameraScreenState();
}

class _InAppCameraScreenState extends ConsumerState<InAppCameraScreen> {
  final TextEditingController _noteCtrl = TextEditingController();
  PatrolPhotoEntity? _capturedPreview;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final PhotoCaptureController ctrl =
          ref.read(photoCaptureControllerProvider.notifier);
      ctrl.initializeCamera();
      ctrl.refreshGpsFix(patrolId: widget.patrolId);
    });
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _onCapturePressed() async {
    final PatrolPhotoEntity? photo =
        await ref.read(photoCaptureControllerProvider.notifier).captureFromCamera(
              patrolId: widget.patrolId,
              note: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
            );
    if (photo != null && mounted) {
      setState(() => _capturedPreview = photo);
    }
  }

  Future<void> _onPickFromDevicePressed() async {
    final List<PlatformFile> files = await FilePicker.pickFiles(
      type: FileType.image,
    );
    if (files.isEmpty) return;

    final String? path = files.first.path;
    if (path == null || path.trim().isEmpty) return;
    final File file = File(path);
    if (!await file.exists()) return;
    final Uint8List bytes = await file.readAsBytes();
    if (!mounted) return;

    final PatrolPhotoEntity? photo =
        await ref.read(photoCaptureControllerProvider.notifier).saveCapturedBytes(
              patrolId: widget.patrolId,
              sourceJpegBytes: bytes,
              note: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
            );
    if (photo != null && mounted) {
      setState(() => _capturedPreview = photo);
    }
  }

  Future<void> _onCreateSamplePhotoPressed() async {
    final img.Image canvas = img.Image(width: 640, height: 480);
    img.fill(canvas, color: img.ColorRgb8(28, 78, 128));
    final Uint8List jpegBytes = Uint8List.fromList(
      img.encodeJpg(canvas, quality: 90),
    );
    final PatrolPhotoEntity? photo =
        await ref.read(photoCaptureControllerProvider.notifier).saveCapturedBytes(
              patrolId: widget.patrolId,
              sourceJpegBytes: jpegBytes,
              note: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
            );
    if (photo != null && mounted) {
      setState(() => _capturedPreview = photo);
    }
  }

  @override
  Widget build(BuildContext context) {
    final PhotoCaptureState state = ref.watch(photoCaptureControllerProvider);
    final ICameraCaptureService captureService =
        ref.watch(cameraCaptureServiceProvider);
    final CameraController? camCtrl = captureService is CameraCaptureService
        ? captureService.controller
        : null;

    final bool hasValidGps =
        state.currentGpsFix != null && state.currentGpsFix!.isValid;

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStringsVi.screenCameraTitle),
        actions: <Widget>[
          IconButton(
            tooltip: 'Làm mới GPS',
            icon: const Icon(Icons.my_location_rounded),
            onPressed: () => ref
                .read(photoCaptureControllerProvider.notifier)
                .refreshGpsFix(patrolId: widget.patrolId),
          ),
        ],
      ),
      body: SafeArea(
        child: _capturedPreview != null
            ? _buildPostCaptureView(context, _capturedPreview!)
            : Column(
                children: <Widget>[
                  // Huy hiệu trạng thái GPS (Zero-GPS-Fix Guard)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    color: hasValidGps
                        ? AppTheme.statusSyncedGreen.withValues(alpha: 0.12)
                        : AppTheme.errorRed.withValues(alpha: 0.12),
                    child: Row(
                      children: <Widget>[
                        Icon(
                          hasValidGps
                              ? Icons.gps_fixed_rounded
                              : Icons.gps_off_rounded,
                          color: hasValidGps
                              ? AppTheme.statusSyncedGreen
                              : AppTheme.errorRed,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            state.gpsStatusMessageVi ??
                                (hasValidGps
                                    ? 'GPS sẵn sàng (${state.currentGpsFix!.latitude.toStringAsFixed(6)}, ${state.currentGpsFix!.longitude.toStringAsFixed(6)})'
                                    : AppStringsVi.zeroGpsFixWarning),
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: hasValidGps
                                  ? AppTheme.statusSyncedGreen
                                  : AppTheme.errorRed,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Khung ngắm camera (hoặc fallback trên Simulator / thiết bị không có camera)
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      color: Colors.black,
                      child: state.isCameraInitialized &&
                              camCtrl != null &&
                              camCtrl.value.isInitialized
                          ? CameraPreview(camCtrl)
                          : state.isCameraUnavailable
                              ? Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(24),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        const Icon(
                                          Icons.no_photography_outlined,
                                          color: Colors.white70,
                                          size: 56,
                                        ),
                                        const SizedBox(height: 12),
                                        const Text(
                                          CameraStringsVi
                                              .simulatorCameraFallbackHint,
                                          style: TextStyle(color: Colors.white),
                                          textAlign: TextAlign.center,
                                        ),
                                        const SizedBox(height: 16),
                                        Wrap(
                                          spacing: 12,
                                          runSpacing: 10,
                                          alignment: WrapAlignment.center,
                                          children: <Widget>[
                                            OutlinedButton.icon(
                                              onPressed: state.canCapture
                                                  ? _onPickFromDevicePressed
                                                  : null,
                                              style: OutlinedButton.styleFrom(
                                                foregroundColor: Colors.white,
                                                side: const BorderSide(
                                                  color: Colors.white54,
                                                ),
                                              ),
                                              icon: const Icon(
                                                Icons.photo_library_outlined,
                                              ),
                                              label: const Text(
                                                CameraStringsVi
                                                    .pickPhotoFromDeviceButton,
                                              ),
                                            ),
                                            FilledButton.icon(
                                              onPressed: state.canCapture
                                                  ? _onCreateSamplePhotoPressed
                                                  : null,
                                              icon: const Icon(
                                                Icons.add_photo_alternate_outlined,
                                              ),
                                              label: const Text(
                                                CameraStringsVi
                                                    .createSamplePhotoButton,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                              : const Center(
                                  child: Text(
                                    'Đang khởi tạo máy ảnh...',
                                    style: TextStyle(color: Colors.white),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                    ),
                  ),
                  // Ghi chú & nút chụp
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        TextField(
                          controller: _noteCtrl,
                          decoration: const InputDecoration(
                            labelText: AppStringsVi.photoNoteLabel,
                            hintText: 'Nhập ghi chú ngắn cho ảnh (nếu cần)',
                          ),
                        ),
                        if (state.errorMessageVi != null) ...<Widget>[
                          const SizedBox(height: 8),
                          Text(
                            state.errorMessageVi!,
                            style: const TextStyle(
                              color: AppTheme.errorRed,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: state.canCapture ? _onCapturePressed : null,
                          icon: state.isCapturing
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.camera_alt_rounded),
                          label: Text(
                            state.isCapturing
                                ? 'Đang xử lý watermark...'
                                : AppStringsVi.capturePhotoButton,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildPostCaptureView(BuildContext context, PatrolPhotoEntity photo) {
    final File file = File(photo.localFilePath);
    return Column(
      children: <Widget>[
        Expanded(
          child: Container(
            width: double.infinity,
            color: Colors.black,
            child: file.existsSync()
                ? Image.file(file, fit: BoxFit.contain)
                : const Center(
                    child: Icon(
                      Icons.photo_outlined,
                      color: Colors.white,
                      size: 64,
                    ),
                  ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'Watermark: ${photo.watermarkText}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              if (photo.note != null && photo.note!.isNotEmpty) ...<Widget>[
                const SizedBox(height: 4),
                Text('Ghi chú: ${photo.note}'),
              ],
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        setState(() => _capturedPreview = null);
                      },
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text(AppStringsVi.retakePhotoButton),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => Navigator.of(context).pop(photo),
                      icon: const Icon(Icons.check_rounded),
                      label: const Text(AppStringsVi.savePhotoButton),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
