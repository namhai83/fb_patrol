import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/sync_config_provider.dart';
import '../../../../core/constants/app_strings_vi.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../auth/domain/entities/technician_entity.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../domain/entities/app_settings_entity.dart';
import '../../data/repositories/settings_repository_impl.dart';
import '../providers/settings_provider.dart';

/// Màn hình 7: Cài đặt (`/settings`).
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final TextEditingController _intervalCtrl = TextEditingController();
  final TextEditingController _distanceCtrl = TextEditingController();
  final TextEditingController _baseUrlCtrl = TextEditingController();
  final TextEditingController _tokenCtrl = TextEditingController();
  bool _seeded = false;

  @override
  void dispose() {
    _intervalCtrl.dispose();
    _distanceCtrl.dispose();
    _baseUrlCtrl.dispose();
    _tokenCtrl.dispose();
    super.dispose();
  }

  Future<void> _seedFields(SyncConfigState config) async {
    if (_seeded) return;
    _seeded = true;
    _intervalCtrl.text = '${config.gpsIntervalSec}';
    _distanceCtrl.text = config.gpsDistanceFilterM.toStringAsFixed(0);
    _baseUrlCtrl.text = config.directServerBaseUrl;
    final String? token = await ref
        .read(settingsRepositoryProvider)
        .readDirectServerBearerToken();
    if (mounted && token != null && _tokenCtrl.text.isEmpty) {
      _tokenCtrl.text = token;
    }
  }

  Future<void> _onAdapterChanged(SyncAdapterMode target) async {
    final AdapterSwitchCheckResult result = await ref
        .read(settingsControllerProvider.notifier)
        .switchAdapter(target);
    if (!result.allowed && mounted) {
      await showDialog<void>(
        context: context,
        builder: (BuildContext dialogContext) => AlertDialog(
          title: const Text(AppStringsVi.adapterSwitchBlockedTitle),
          content: Text(
            result.reasonVi ?? AppStringsVi.adapterSwitchBlockedBody,
          ),
          actions: <Widget>[
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text(AppStringsVi.understood),
            ),
          ],
        ),
      );
    }
  }

  Future<void> _onSaveGps() async {
    final int? interval = int.tryParse(_intervalCtrl.text.trim());
    final double? distance = double.tryParse(_distanceCtrl.text.trim());
    if (interval == null || distance == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng nhập giá trị số hợp lệ cho chu kỳ GPS.'),
        ),
      );
      return;
    }
    await ref.read(settingsControllerProvider.notifier).saveGpsParams(
          gpsIntervalSec: interval,
          gpsDistanceFilterM: distance,
        );
  }

  Future<void> _onLogout() async {
    try {
      await ref.read(authControllerProvider.notifier).logout();
    } on AuthExceptionDomain catch (e) {
      if (!mounted) return;
      await showDialog<void>(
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
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final SyncConfigState config = ref.watch(syncConfigProvider);
    final SettingsActionState actionState =
        ref.watch(settingsControllerProvider);
    _seedFields(config);

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStringsVi.screenSettingsTitle),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            if (actionState.statusMessageVi != null) ...<Widget>[
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.statusSyncedGreen.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppTheme.statusSyncedGreen),
                ),
                child: Text(
                  actionState.statusMessageVi!,
                  style: const TextStyle(
                    color: AppTheme.statusSyncedGreen,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
            if (actionState.errorMessageVi != null) ...<Widget>[
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.errorRed.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppTheme.errorRed),
                ),
                child: Text(
                  actionState.errorMessageVi!,
                  style: const TextStyle(
                    color: AppTheme.errorRed,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      'Chu kỳ ghi nhận GPS chạy ngầm',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _intervalCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Chu kỳ thời gian (giây, mặc định 10)',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _distanceCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Ngưỡng khoảng cách (mét, mặc định 15)',
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: actionState.isSaving ? null : _onSaveGps,
                      child: const Text(AppStringsVi.saveSettingsButton),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      'Chế độ đồng bộ ảnh hiện trường',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 10),
                    SegmentedButton<PhotoSyncMode>(
                      segments: const <ButtonSegment<PhotoSyncMode>>[
                        ButtonSegment<PhotoSyncMode>(
                          value: PhotoSyncMode.auto,
                          label: Text(AppStringsVi.photoSyncAutoLabel),
                        ),
                        ButtonSegment<PhotoSyncMode>(
                          value: PhotoSyncMode.manual,
                          label: Text(AppStringsVi.photoSyncManualLabel),
                        ),
                      ],
                      selected: <PhotoSyncMode>{config.photoSyncMode},
                      onSelectionChanged: (Set<PhotoSyncMode> selected) {
                        if (selected.isEmpty) return;
                        ref
                            .read(settingsControllerProvider.notifier)
                            .setPhotoSyncMode(selected.first);
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      'Máy chủ đồng bộ (ISyncRepository)',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 10),
                    RadioGroup<SyncAdapterMode>(
                      groupValue: config.adapterMode,
                      onChanged: (SyncAdapterMode? value) {
                        if (value != null && value != config.adapterMode) {
                          _onAdapterChanged(value);
                        }
                      },
                      child: const Column(
                        children: <Widget>[
                          RadioListTile<SyncAdapterMode>(
                            contentPadding: EdgeInsets.zero,
                            value: SyncAdapterMode.supabaseStaging,
                            title: Text(AppStringsVi.adapterSupabaseLabel),
                          ),
                          RadioListTile<SyncAdapterMode>(
                            contentPadding: EdgeInsets.zero,
                            value: SyncAdapterMode.directServer,
                            title: Text(AppStringsVi.adapterDirectLabel),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _baseUrlCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Base URL Server nội bộ',
                        hintText: 'https://fiber-internal.example.vn/api',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _tokenCtrl,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Bearer Token Server nội bộ',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: OutlinedButton(
                            onPressed: actionState.isSaving
                                ? null
                                : () => ref
                                    .read(settingsControllerProvider.notifier)
                                    .saveDirectServerConfig(
                                      baseUrl: _baseUrlCtrl.text,
                                      bearerToken: _tokenCtrl.text,
                                    ),
                            child: const Text('Lưu cấu hình Server'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton.tonal(
                            onPressed: actionState.isTestingConnection
                                ? null
                                : () => ref
                                    .read(settingsControllerProvider.notifier)
                                    .testConnection(),
                            child: Text(
                              actionState.isTestingConnection
                                  ? 'Đang kiểm tra...'
                                  : AppStringsVi.testConnectionButton,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.errorRed,
                side: const BorderSide(color: AppTheme.errorRed, width: 1.5),
              ),
              onPressed: _onLogout,
              icon: const Icon(Icons.logout_rounded),
              label: const Text(AppStringsVi.logoutButton),
            ),
          ],
        ),
      ),
    );
  }
}
