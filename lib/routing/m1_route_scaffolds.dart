import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/config/sync_config_provider.dart';
import '../core/constants/app_strings_vi.dart';
import '../core/theme/app_theme.dart';
import '../features/auth/domain/entities/technician_entity.dart';
import '../features/auth/presentation/providers/auth_provider.dart';

/// Màn hình chính tạm thời cho Milestone M1 (sẽ được thay thế hoàn chỉnh ở M5).
class M1HomeScaffold extends ConsumerWidget {
  const M1HomeScaffold({super.key});

  Future<void> _handleLogout(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(authControllerProvider.notifier).logout();
    } on AuthExceptionDomain catch (e) {
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (BuildContext dialogContext) {
          return AlertDialog(
            title: const Text(AppStringsVi.logoutButton),
            content: Text(e.messageVi),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text(AppStringsVi.understood),
              ),
            ],
          );
        },
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AuthViewState authState = ref.watch(authControllerProvider);
    final SyncConfigState syncConfig = ref.watch(syncConfigProvider);
    final TechnicianEntity? technician = authState.technician;

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStringsVi.screenHomeTitle),
        actions: <Widget>[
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
                    Text(
                      technician != null
                          ? 'Kỹ thuật viên: ${technician.technicianName}'
                          : AppStringsVi.screenHomeTitle,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (technician != null) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(technician.technicianEmail),
                    ],
                    const SizedBox(height: 8),
                    Text(
                      'Chế độ đồng bộ: ${syncConfig.adapterMode == SyncAdapterMode.supabaseStaging ? AppStringsVi.adapterSupabaseLabel : AppStringsVi.adapterDirectLabel}',
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Chu kỳ GPS mặc định: ${syncConfig.gpsIntervalSec} giây / ${syncConfig.gpsDistanceFilterM.toStringAsFixed(0)} mét',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => context.push('/patrol/active'),
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text(AppStringsVi.startPatrolButton),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => context.push('/history'),
              icon: const Icon(Icons.history_rounded),
              label: const Text(AppStringsVi.screenHistoryTitle),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => context.push('/settings'),
              icon: const Icon(Icons.tune_rounded),
              label: const Text(AppStringsVi.screenSettingsTitle),
            ),
          ],
        ),
      ),
    );
  }
}

/// Khung màn hình tiếng Việt cho các route sẽ hoàn thiện chi tiết ở M2–M5.
class M1RoutePlaceholderScaffold extends StatelessWidget {
  const M1RoutePlaceholderScaffold({
    super.key,
    required this.title,
  });

  final String title;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  title,
                  style: Theme.of(context).textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                const Text(
                  AppStringsVi.m1ScaffoldNotice,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                OutlinedButton(
                  onPressed: () => context.go('/home'),
                  child: const Text(AppStringsVi.routeBackHomeButton),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
