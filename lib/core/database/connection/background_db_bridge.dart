import 'dart:ui';

import 'package:drift/drift.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';

import '../app_database.dart';
import 'database_connection.dart';

const String _dbPathStorageKey = 'db_path';

/// Cầu nối mở [AppDatabase] trong Background Isolate (`flutter_foreground_task`).
///
/// - Gọi `DartPluginRegistrant.ensureInitialized()` trước khi đụng plugin channel.
/// - Đọc `db_path` đã lưu (fallback sang `resolveDatabasePath()` nếu cần).
/// - Kết nối tới `DriftIsolate` qua `IsolateNameServer` với timeout ~1s (`serialize: null`
///   tự động thương lượng cross-engine serialization) và tự dọn `SendPort` chết nếu UI
///   Isolate đã bị hệ điều hành đóng.
Future<AppDatabase> openBackgroundAppDatabase() async {
  DartPluginRegistrant.ensureInitialized();

  String? savedDbPath;
  try {
    savedDbPath = await FlutterForegroundTask.getData<String>(
      key: _dbPathStorageKey,
    );
  } catch (_) {
    savedDbPath = null;
  }

  final String effectiveDbPath =
      (savedDbPath != null && savedDbPath.trim().isNotEmpty)
          ? savedDbPath.trim()
          : await resolveDatabasePath();

  final DatabaseConnection connection = await connectOrSpawnDriftIsolate(
    dbPath: effectiveDbPath,
  );
  return AppDatabase(connection);
}
