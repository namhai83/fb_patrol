import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/sync_config_provider.dart';
import '../../../../core/constants/app_strings_vi.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/vi_formatters.dart';
import '../../../auth/domain/entities/technician_entity.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../route_reference/domain/entities/reference_route_entity.dart';
import '../../../route_reference/presentation/providers/route_reference_provider.dart';
import '../../../route_reference/presentation/widgets/route_import_sheet.dart';
import '../../domain/entities/patrol_session_entity.dart';
import '../providers/patrol_session_provider.dart';
import '../widgets/start_patrol_dialog.dart';
import '../widgets/sync_queue_banner.dart';

/// Màn hình 2: Trang chính Tuần tra cáp quang (`/home`).
class PatrolHomeScreen extends ConsumerWidget {
  const PatrolHomeScreen({super.key});

  Future<void> _handleLogout(BuildContext context, WidgetRef ref) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text(AppStringsVi.logoutConfirmTitle),
        content: const Text(AppStringsVi.logoutConfirmBody),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text(AppStringsVi.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text(AppStringsVi.logoutButton),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      await ref.read(authControllerProvider.notifier).logout();
    } on AuthExceptionDomain catch (e) {
      if (!context.mounted) return;
      unawaited(
        showDialog<void>(
          context: context,
          builder: (BuildContext dialogContext) => AlertDialog(
            title: const Text(AppStringsVi.logoutButton),
            content: Text(e.messageVi),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text(AppStringsVi.understood),
              ),
            ],
          ),
        ),
      );
    }
  }

  Future<void> _onStartPatrolPressed(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final PatrolSessionEntity? started =
        await StartPatrolDialog.show(context);
    if (started != null && context.mounted) {
      await context.push('/patrol/active');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AuthViewState authState = ref.watch(authControllerProvider);
    final SyncConfigState syncConfig = ref.watch(syncConfigProvider);
    final TechnicianEntity? technician = authState.technician;
    final ReferenceRouteEntity? activeRoute =
        ref.watch(activeReferenceRouteProvider);
    final AsyncValue<PatrolSessionEntity?> ongoingAsync =
        ref.watch(ongoingPatrolStreamProvider);
    final AsyncValue<List<PatrolSessionEntity>> endedLocalAsync =
        ref.watch(endedLocalPatrolsProvider);

    final PatrolSessionEntity? ongoingSession = ongoingAsync.value;
    final List<PatrolSessionEntity> endedLocalList =
        endedLocalAsync.value ?? const <PatrolSessionEntity>[];

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStringsVi.screenHomeTitle),
        actions: <Widget>[
          IconButton(
            tooltip: AppStringsVi.screenHistoryTitle,
            icon: const Icon(Icons.history_rounded),
            onPressed: () => context.push('/history'),
          ),
          IconButton(
            tooltip: AppStringsVi.screenSettingsTitle,
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push('/settings'),
          ),
          IconButton(
            tooltip: AppStringsVi.logoutButton,
            icon: const Icon(Icons.logout_rounded),
            onPressed: () => _handleLogout(context, ref),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            const SyncQueueBanner(),
            const SizedBox(height: 12),
            if (authState.isTokenExpiredOffline) ...<Widget>[
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.statusPendingAmber.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppTheme.statusPendingAmber),
                ),
                child: const Text(
                  AppStringsVi.sessionExpiredOfflineWarning,
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        const Icon(
                          Icons.badge_outlined,
                          color: AppTheme.primaryBlue,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            technician != null
                                ? technician.technicianName
                                : 'Kỹ thuật viên',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                      ],
                    ),
                    if (technician != null) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(technician.technicianEmail),
                      Text(
                        'Mã định danh: ${technician.technicianId}',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                    const Divider(height: 20),
                    Text(
                      'Chế độ đồng bộ: ${syncConfig.adapterMode == SyncAdapterMode.supabaseStaging ? AppStringsVi.adapterSupabaseLabel : AppStringsVi.adapterDirectLabel}',
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Chu kỳ GPS: ${syncConfig.gpsIntervalSec} giây / ${syncConfig.gpsDistanceFilterM.toStringAsFixed(0)} mét',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (ongoingSession != null) ...<Widget>[
              Card(
                color: AppTheme.primaryBlue.withValues(alpha: 0.08),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(
                        'Phiên tuần tra đang mở: ${ongoingSession.routeCode}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Trạng thái: ${ongoingSession.status == 'active' ? AppStringsVi.gpsRecordingStatus : AppStringsVi.gpsPausedStatus} • Quãng đường: ${ViFormatters.formatDistance(ongoingSession.totalDistanceM)}',
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: () => context.push('/patrol/active'),
                        icon: const Icon(Icons.navigation_rounded),
                        label: const Text('Quay lại màn hình Đang tuần tra'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (endedLocalList.isNotEmpty) ...<Widget>[
              Card(
                color: AppTheme.statusPendingAmber.withValues(alpha: 0.08),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(
                        'Có ${endedLocalList.length} phiên đã kết thúc chờ gửi báo cáo',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () => context.push(
                          '/patrol/summary?patrolId=${endedLocalList.first.id}',
                        ),
                        icon: const Icon(Icons.assignment_turned_in_outlined),
                        label: Text(
                          'Tổng hợp & gửi phiên ${endedLocalList.first.routeCode}',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      AppStringsVi.routeImportTitle,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      activeRoute != null
                          ? 'Đang chọn: ${activeRoute.name} (${activeRoute.polylines.fold<int>(0, (int s, List<dynamic> l) => s + l.length)} điểm, .${activeRoute.sourceFormat.storageValue})'
                          : 'Chưa chọn tuyến cáp tham chiếu (có thể bỏ qua nếu tuần tra tự do).',
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () => RouteImportSheet.show(context),
                      icon: const Icon(Icons.map_outlined),
                      label: Text(
                        activeRoute != null
                            ? 'Đổi tuyến tham chiếu'
                            : AppStringsVi.pickRouteFileButton,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (ongoingSession == null)
              FilledButton.icon(
                onPressed: () => _onStartPatrolPressed(context, ref),
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text(AppStringsVi.startPatrolButton),
              ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => context.push('/history'),
                    icon: const Icon(Icons.history_rounded),
                    label: const Text(AppStringsVi.screenHistoryTitle),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => context.push('/settings'),
                    icon: const Icon(Icons.settings_outlined),
                    label: const Text(AppStringsVi.screenSettingsTitle),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
