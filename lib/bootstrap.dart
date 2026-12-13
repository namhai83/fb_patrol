import 'package:flutter/foundation.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config/app_env.dart';
import 'core/constants/app_strings_vi.dart';
import 'core/constants/tracking_defaults.dart';
import 'core/database/app_database.dart';
import 'core/database/connection/database_connection.dart';
import 'features/settings/data/repositories/settings_repository_impl.dart';
import 'features/settings/domain/entities/app_settings_entity.dart';

typedef BootstrapResult = ({
  AppEnv env,
  AppDatabase database,
  AppSettingsEntity initialSettings,
});

/// Khởi tạo hạ tầng nền tảng trước khi chạy [FiberPatrolApp].
///
/// Đảm bảo an toàn khi thiết bị ngoại tuyến hoặc chưa truyền `--dart-define`
/// cho Supabase Staging (không ném ngoại lệ chặn khởi động cục bộ).
Future<BootstrapResult> bootstrap() async {
  final AppEnv env = await AppEnv.load();

  _initForegroundTaskOptions();

  final AppDatabase database = await openMainAppDatabase();
  await database.resetAllStuckSyncStates();
  AppSettingsRow settingsRow = await database.appSettingsDao.getSettings();
  final TechnicianSessionRow? activeSession =
      await database.technicianSessionDao.getActiveSession();
  if (activeSession == null &&
      settingsRow.directServerBaseUrl == null &&
      env.defaultSyncAdapter == 'direct_server') {
    settingsRow = await database.appSettingsDao.updateSettings(
      syncAdapterMode: 'direct_server',
      directServerBaseUrl: env.directServerBaseUrl.trim().isNotEmpty
          ? env.directServerBaseUrl.trim()
          : null,
      updatedAt: DateTime.now().toUtc().toIso8601String(),
    );
  }
  final AppSettingsEntity initialSettings =
      SettingsRepositoryImpl.mapRow(settingsRow);

  if (env.isSupabaseConfigured) {
    try {
      await Supabase.initialize(
        url: env.supabaseUrl,
        publishableKey: env.supabaseAnonKey,
      );
    } catch (e, st) {
      debugPrint('[FiberPatrol] Bỏ qua khởi tạo Supabase khi offline/lỗi: $e');
      debugPrintStack(stackTrace: st);
    }
  }

  return (
    env: env,
    database: database,
    initialSettings: initialSettings,
  );
}

void _initForegroundTaskOptions() {
  FlutterForegroundTask.init(
    androidNotificationOptions: AndroidNotificationOptions(
      channelId: AppStringsVi.fgChannelId,
      channelName: AppStringsVi.fgChannelName,
      channelDescription: AppStringsVi.fgChannelDescription,
      channelImportance: NotificationChannelImportance.HIGH,
      priority: NotificationPriority.HIGH,
      onlyAlertOnce: true,
    ),
    iosNotificationOptions: const IOSNotificationOptions(
      showNotification: true,
      playSound: false,
    ),
    foregroundTaskOptions: ForegroundTaskOptions(
      eventAction: ForegroundTaskEventAction.repeat(
        TrackingDefaults.androidLocationIntervalSec * 1000,
      ),
      autoRunOnBoot: false,
      autoRunOnMyPackageReplaced: false,
      allowWakeLock: true,
      allowWifiLock: false,
      allowAutoRestart: true,
    ),
  );
}
