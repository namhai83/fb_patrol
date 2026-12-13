import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_strings_vi.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/vi_formatters.dart';
import '../../domain/entities/patrol_photo_entity.dart';
import '../../domain/entities/photo_capture_models.dart';
import '../providers/photo_queue_provider.dart';
import '../widgets/photo_sync_bar.dart';

/// Màn hình 5: Quản lý ảnh & Đồng bộ (`/patrol/photos`).
class PhotoManagerScreen extends ConsumerStatefulWidget {
  const PhotoManagerScreen({
    super.key,
    required this.patrolId,
  });

  final String patrolId;

  @override
  ConsumerState<PhotoManagerScreen> createState() => _PhotoManagerScreenState();
}

class _PhotoManagerScreenState extends ConsumerState<PhotoManagerScreen> {
  PhotoItemSyncStatus? _filterStatus;
  final Set<String> _selectedIds = <String>{};

  Future<void> _confirmAndDeleteSelected(List<PatrolPhotoEntity> all) async {
    final List<String> deletableIds = all
        .where(
          (PatrolPhotoEntity p) =>
              _selectedIds.contains(p.id) &&
              p.syncStatus == PhotoItemSyncStatus.synced &&
              !p.localFileDeleted,
        )
        .map((PatrolPhotoEntity p) => p.id)
        .toList(growable: false);

    if (deletableIds.isEmpty) return;

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text(AppStringsVi.deletePhotosDialogTitle),
        content: Text(AppStringsVi.deletePhotosDialogBody(deletableIds.length)),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text(AppStringsVi.keep),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.errorRed),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text(AppStringsVi.delete),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final ManualPhotoDeleteResult result = await ref
        .read(photoCaptureControllerProvider.notifier)
        .deleteLocalSyncedPhotos(
          deletableIds,
          userConfirmed: true,
        );

    if (mounted) {
      setState(() => _selectedIds.clear());
      if (result.deletedIds.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Đã xóa ${result.deletedIds.length} ảnh gốc khỏi bộ nhớ thiết bị.',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<PatrolPhotoEntity>> photosAsync =
        ref.watch(patrolPhotosStreamProvider(widget.patrolId));
    final PhotoCaptureState captureState =
        ref.watch(photoCaptureControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStringsVi.screenPhotoManagerTitle),
      ),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  PhotoSyncBar(
                    patrolId: widget.patrolId,
                    showManageLink: false,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    AppStringsVi.originalPhotosKeptHint,
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: <Widget>[
                        _buildFilterChip(null, 'Tất cả'),
                        const SizedBox(width: 6),
                        _buildFilterChip(
                          PhotoItemSyncStatus.pending,
                          AppStringsVi.photoStatusPending,
                        ),
                        const SizedBox(width: 6),
                        _buildFilterChip(
                          PhotoItemSyncStatus.syncing,
                          AppStringsVi.photoStatusUploading,
                        ),
                        const SizedBox(width: 6),
                        _buildFilterChip(
                          PhotoItemSyncStatus.synced,
                          AppStringsVi.photoStatusSynced,
                        ),
                        const SizedBox(width: 6),
                        _buildFilterChip(
                          PhotoItemSyncStatus.failed,
                          AppStringsVi.photoStatusFailed,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: photosAsync.when(
                data: (List<PatrolPhotoEntity> all) {
                  final List<PatrolPhotoEntity> filtered = _filterStatus == null
                      ? all
                      : all
                          .where(
                            (PatrolPhotoEntity p) =>
                                p.syncStatus == _filterStatus,
                          )
                          .toList(growable: false);

                  if (filtered.isEmpty) {
                    return const Center(
                      child: Text('Không có ảnh nào trong mục này.'),
                    );
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (BuildContext context, int index) {
                      final PatrolPhotoEntity photo = filtered[index];
                      final bool canSelectForDelete =
                          photo.syncStatus == PhotoItemSyncStatus.synced &&
                              !photo.localFileDeleted;
                      final bool isSelected = _selectedIds.contains(photo.id);
                      final File file = File(photo.localFilePath);

                      return Card(
                        child: ListTile(
                          leading: SizedBox(
                            width: 56,
                            height: 56,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: !photo.localFileDeleted && file.existsSync()
                                  ? Image.file(file, fit: BoxFit.cover)
                                  : Container(
                                      color: Colors.grey.shade200,
                                      child: const Icon(
                                        Icons.image_not_supported_outlined,
                                      ),
                                    ),
                            ),
                          ),
                          title: Text(
                            _statusLabel(photo),
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: _statusColor(photo),
                            ),
                          ),
                          subtitle: Text(
                            '${ViFormatters.formatDateTime(photo.capturedAt)}\n'
                            '${photo.latitude.toStringAsFixed(6)}, ${photo.longitude.toStringAsFixed(6)}'
                            '${photo.note != null ? '\nGhi chú: ${photo.note}' : ''}',
                          ),
                          trailing: canSelectForDelete
                              ? Checkbox(
                                  value: isSelected,
                                  onChanged: (bool? checked) {
                                    setState(() {
                                      if (checked == true) {
                                        _selectedIds.add(photo.id);
                                      } else {
                                        _selectedIds.remove(photo.id);
                                      }
                                    });
                                  },
                                )
                              : null,
                        ),
                      );
                    },
                  );
                },
                loading: () =>
                    const Center(child: CircularProgressIndicator()),
                error: (Object error, StackTrace stack) => const Center(
                  child: Text('Không thể tải danh sách ảnh.'),
                ),
              ),
            ),
            if (_selectedIds.isNotEmpty)
              Padding(
                padding: const EdgeInsets.all(12),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.errorRed,
                    ),
                    onPressed: captureState.isDeleting
                        ? null
                        : () {
                            final List<PatrolPhotoEntity> all =
                                photosAsync.value ?? const <PatrolPhotoEntity>[];
                            _confirmAndDeleteSelected(all);
                          },
                    icon: const Icon(Icons.delete_outline_rounded),
                    label: Text(
                      '${AppStringsVi.deleteSelectedPhotosButton} (${_selectedIds.length})',
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip(PhotoItemSyncStatus? status, String label) {
    return ChoiceChip(
      label: Text(label),
      selected: _filterStatus == status,
      onSelected: (_) => setState(() => _filterStatus = status),
    );
  }

  static String _statusLabel(PatrolPhotoEntity photo) {
    if (photo.localFileDeleted) return AppStringsVi.photoStatusDeleted;
    return switch (photo.syncStatus) {
      PhotoItemSyncStatus.pending => AppStringsVi.photoStatusPending,
      PhotoItemSyncStatus.syncing => AppStringsVi.photoStatusUploading,
      PhotoItemSyncStatus.synced => AppStringsVi.photoStatusSynced,
      PhotoItemSyncStatus.failed => AppStringsVi.photoStatusFailed,
    };
  }

  static Color _statusColor(PatrolPhotoEntity photo) {
    if (photo.localFileDeleted) return AppTheme.statusPausedSlate;
    return switch (photo.syncStatus) {
      PhotoItemSyncStatus.pending => AppTheme.statusPendingAmber,
      PhotoItemSyncStatus.syncing => AppTheme.primaryBlue,
      PhotoItemSyncStatus.synced => AppTheme.statusSyncedGreen,
      PhotoItemSyncStatus.failed => AppTheme.errorRed,
    };
  }
}
