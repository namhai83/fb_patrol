import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/sync_modes.dart';
import '../../../../core/constants/app_strings_vi.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/entities/photo_capture_models.dart';
import '../providers/photo_queue_provider.dart';
import '../providers/photo_sync_progress_provider.dart';

/// Thanh điều khiển chế độ đồng bộ ảnh (Tự động / Thủ công) + nút "Đồng bộ ảnh ngay" + thanh tiến trình.
class PhotoSyncBar extends ConsumerWidget {
  const PhotoSyncBar({
    super.key,
    required this.patrolId,
    this.showManageLink = true,
  });

  final String patrolId;
  final bool showManageLink;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final PhotoSyncMode mode = ref.watch(photoSyncModeProvider);
    final int pendingCount =
        ref.watch(pendingPhotoCountProvider(patrolId)).value ?? 0;
    final PhotoSyncProgress progress = ref.watch(photoSyncProgressProvider);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: SegmentedButton<PhotoSyncMode>(
                    segments: const <ButtonSegment<PhotoSyncMode>>[
                      ButtonSegment<PhotoSyncMode>(
                        value: PhotoSyncMode.auto,
                        label: Text('Tự động'),
                        icon: Icon(Icons.autorenew_rounded, size: 16),
                      ),
                      ButtonSegment<PhotoSyncMode>(
                        value: PhotoSyncMode.manual,
                        label: Text('Thủ công'),
                        icon: Icon(Icons.touch_app_outlined, size: 16),
                      ),
                    ],
                    selected: <PhotoSyncMode>{mode},
                    onSelectionChanged: (Set<PhotoSyncMode> selected) {
                      if (selected.isEmpty) return;
                      ref
                          .read(photoCaptureControllerProvider.notifier)
                          .setPhotoSyncMode(selected.first);
                    },
                  ),
                ),
                if (showManageLink) ...<Widget>[
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: AppStringsVi.screenPhotoManagerTitle,
                    icon: const Icon(Icons.photo_library_outlined),
                    onPressed: () =>
                        context.push('/patrol/photos?patrolId=$patrolId'),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    pendingCount > 0
                        ? '$pendingCount ảnh chờ đồng bộ'
                        : 'Tất cả ảnh đã đồng bộ',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: pendingCount > 0
                          ? AppTheme.statusPendingAmber
                          : AppTheme.statusSyncedGreen,
                    ),
                  ),
                ),
                if (pendingCount > 0 || progress.isSyncing)
                  FilledButton.tonal(
                    onPressed: progress.isSyncing
                        ? null
                        : () => ref
                            .read(photoSyncProgressProvider.notifier)
                            .syncPhotosNow(patrolId),
                    child: Text(
                      progress.isSyncing
                          ? '${progress.syncedPhotos}/${progress.totalPhotos}'
                          : AppStringsVi.syncPhotosNowButton,
                    ),
                  ),
              ],
            ),
            if (progress.isSyncing && progress.totalPhotos > 0) ...<Widget>[
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: progress.syncedPhotos / progress.totalPhotos,
              ),
              const SizedBox(height: 4),
              Text(
                'Đang tải lên ${progress.currentIndex}/${progress.totalPhotos}'
                '${progress.currentFileName != null ? ' • ${progress.currentFileName}' : ''}',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
            if (!progress.isSyncing && progress.errorsVi.isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                progress.errorsVi.first,
                style: const TextStyle(
                  color: AppTheme.errorRed,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
