import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_strings_vi.dart';
import '../../../../core/network/connectivity_monitor.dart';
import '../../../../core/sync/presentation/providers/sync_providers.dart';
import '../../../../core/theme/app_theme.dart';

/// Thanh hiển thị trạng thái kết nối mạng và hàng đợi đồng bộ tổng quát.
class SyncQueueBanner extends ConsumerStatefulWidget {
  const SyncQueueBanner({
    super.key,
    this.pendingGpsCount = 0,
    this.pendingPhotoCount = 0,
    this.onSyncPressed,
  });

  final int pendingGpsCount;
  final int pendingPhotoCount;
  final VoidCallback? onSyncPressed;

  @override
  ConsumerState<SyncQueueBanner> createState() => _SyncQueueBannerState();
}

class _SyncQueueBannerState extends ConsumerState<SyncQueueBanner> {
  bool _isSyncing = false;

  Future<void> _handleSync() async {
    if (_isSyncing) return;
    if (widget.onSyncPressed != null) {
      widget.onSyncPressed!();
      return;
    }
    setState(() => _isSyncing = true);
    try {
      await ref.read(syncCoordinatorProvider).syncPending(ignoreBackoff: true);
    } finally {
      if (mounted) {
        setState(() => _isSyncing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<bool> isOnlineAsync = ref.watch(hasNetworkStreamProvider);
    final bool isOnline = isOnlineAsync.value ?? true;

    final Color accentColor = isOnline
        ? (widget.pendingGpsCount > 0 || widget.pendingPhotoCount > 0
            ? AppTheme.statusPendingAmber
            : AppTheme.statusSyncedGreen)
        : AppTheme.errorRed;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accentColor.withValues(alpha: 0.6)),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            isOnline ? Icons.cloud_done_outlined : Icons.cloud_off_rounded,
            color: accentColor,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  isOnline
                      ? AppStringsVi.onlineBadge
                      : AppStringsVi.noNetworkBadge,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: accentColor,
                  ),
                ),
                if (widget.pendingGpsCount > 0 || widget.pendingPhotoCount > 0)
                  Text(
                    'Chờ đồng bộ: ${widget.pendingGpsCount} tọa độ • ${widget.pendingPhotoCount} ảnh',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
              ],
            ),
          ),
          if (isOnline &&
              (widget.pendingGpsCount > 0 || widget.pendingPhotoCount > 0))
            TextButton(
              onPressed: _isSyncing ? null : _handleSync,
              child: Text(
                _isSyncing ? 'Đang đồng bộ...' : 'Đồng bộ ngay',
              ),
            ),
        ],
      ),
    );
  }
}
