import 'package:flutter/material.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'bootstrap.dart';
import 'core/config/sync_config_provider.dart';
import 'core/database/connection/database_connection.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterForegroundTask.initCommunicationPort();

  final BootstrapResult boot = await bootstrap();

  runApp(
    ProviderScope(
      // Tắt auto-retry của Riverpod 3 trên UI providers cho môi trường Offline-First.
      // Việc thử lại đồng bộ mạng do SyncCoordinator & sync_outbox điều khiển.
      retry: (int retryCount, Object error) => null,
      overrides: [
        appEnvProvider.overrideWithValue(boot.env),
        appDatabaseProvider.overrideWithValue(boot.database),
        initialAppSettingsProvider.overrideWithValue(boot.initialSettings),
      ],
      child: const FiberPatrolApp(),
    ),
  );
}
