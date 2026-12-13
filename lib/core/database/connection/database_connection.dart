import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:ui';

import 'package:drift/drift.dart';
import 'package:drift/isolate.dart';
import 'package:drift/native.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../constants/tracking_defaults.dart';
import '../app_database.dart';

part 'database_connection.g.dart';

const String _dbPathStorageKey = 'db_path';

/// Khóa single-flight theo `portName` trong cùng một Isolate để tránh gọi
/// `DriftIsolate.spawn` hoặc mở WAL song song gây `SqliteException(5): database is locked`.
final Map<String, Future<DriftIsolate>> _inFlightIsolates =
    <String, Future<DriftIsolate>>{};

/// Trả về đường dẫn tuyệt đối của file SQLite trong `ApplicationDocumentsDirectory`.
Future<String> resolveDatabasePath() async {
  final Directory docsDir = await getApplicationDocumentsDirectory();
  return p.join(docsDir.path, TrackingDefaults.dbFileName);
}

/// Lưu `db_path` vào kho chia sẻ của `flutter_foreground_task` để Background Isolate
/// luôn mở được đúng tệp SQLite kể cả khi UI Isolate bị OS giải phóng.
Future<void> persistDatabasePathForBackground(String dbPath) async {
  try {
    await FlutterForegroundTask.saveData(
      key: _dbPathStorageKey,
      value: dbPath,
    );
  } catch (_) {
    // Bỏ qua trong môi trường test thuần không có plugin channel.
  }
}

/// Kết nối tới `DriftIsolate` đã đăng ký qua `IsolateNameServer` (kèm timeout ~1s
/// và phục hồi `SendPort` chết bằng `removePortNameMapping` + spawn mới).
Future<DatabaseConnection> connectOrSpawnDriftIsolate({
  required String dbPath,
  String portName = TrackingDefaults.dbIsolatePortName,
  Duration connectTimeout = TrackingDefaults.dbPortConnectTimeout,
}) async {
  final Future<DriftIsolate>? inFlight = _inFlightIsolates[portName];
  if (inFlight != null) {
    final DriftIsolate iso = await inFlight;
    return iso.connect(connectTimeout: connectTimeout);
  }

  final Completer<DriftIsolate> completer = Completer<DriftIsolate>();
  _inFlightIsolates[portName] = completer.future;

  try {
    final SendPort? existingPort = IsolateNameServer.lookupPortByName(portName);
    if (existingPort != null) {
      try {
        final DriftIsolate existingIsolate =
            DriftIsolate.fromConnectPort(existingPort);
        final DatabaseConnection conn = await existingIsolate
            .connect(connectTimeout: connectTimeout)
            .timeout(connectTimeout);
        completer.complete(existingIsolate);
        return conn;
      } catch (_) {
        IsolateNameServer.removePortNameMapping(portName);
      }
    }

    final DriftIsolate spawned = await DriftIsolate.spawn(
      () => _createNativeExecutor(dbPath),
    );
    IsolateNameServer.removePortNameMapping(portName);
    IsolateNameServer.registerPortWithName(spawned.connectPort, portName);
    completer.complete(spawned);
    return await spawned.connect(connectTimeout: connectTimeout);
  } catch (e, st) {
    if (!completer.isCompleted) {
      completer.completeError(e, st);
    }
    rethrow;
  } finally {
    if (identical(_inFlightIsolates[portName], completer.future)) {
      unawaited(_inFlightIsolates.remove(portName));
    }
  }
}

/// Mở kết nối [AppDatabase] cho Main UI Isolate thông qua `DriftIsolate`.
Future<AppDatabase> openMainAppDatabase() async {
  final String dbPath = await resolveDatabasePath();
  await persistDatabasePathForBackground(dbPath);
  final DatabaseConnection connection = await connectOrSpawnDriftIsolate(
    dbPath: dbPath,
  );
  return AppDatabase(connection);
}

QueryExecutor _createNativeExecutor(String dbPath) {
  return NativeDatabase(
    File(dbPath),
    setup: (dynamic db) {
      // Đặt busy_timeout TRƯỚC journal_mode = WAL để tránh SQLITE_BUSY khi mở song song.
      db.execute('PRAGMA busy_timeout = ${TrackingDefaults.dbBusyTimeoutMs};');
      db.execute('PRAGMA foreign_keys = ON;');
      db.execute('PRAGMA journal_mode = WAL;');
      db.execute('PRAGMA synchronous = NORMAL;');
      db.execute('PRAGMA temp_store = MEMORY;');
    },
  );
}

/// Provider SSOT cho [AppDatabase].
///
/// Trong `main.dart` được override bằng instance từ `bootstrap()`; trong unit/widget test
/// override bằng `AppDatabase.forTesting(NativeDatabase.memory())`.
@Riverpod(keepAlive: true)
AppDatabase appDatabase(Ref ref) {
  throw UnimplementedError(
    'appDatabaseProvider must be overridden in ProviderScope.',
  );
}
