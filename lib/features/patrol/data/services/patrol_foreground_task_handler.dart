import 'package:fiber_patrol/core/database/app_database.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';

import 'location_gateway.dart';
import 'patrol_background_engine.dart';

/// Top-level entry-point bắt buộc cho `flutter_foreground_task` chạy trên Background Isolate.
@pragma('vm:entry-point')
void patrolForegroundTaskCallback() {
  FlutterForegroundTask.setTaskHandler(PatrolForegroundTaskHandler());
}

/// `TaskHandler` gắn với Android Foreground Service / iOS Background Location.
class PatrolForegroundTaskHandler extends TaskHandler {
  PatrolForegroundTaskHandler({
    Future<AppDatabase> Function()? openDatabase,
    ILocationGateway? locationGateway,
    Future<String?> Function(String key)? readSharedString,
    Future<int?> Function(String key)? readSharedInt,
    Future<void> Function(String key, String value)? writeSharedString,
    Future<void> Function(String key, int value)? writeSharedInt,
    Future<void> Function(String title, String text)? updateNotification,
    void Function(Object data)? sendToMain,
    DateTime Function()? clock,
  }) : engine = PatrolBackgroundEngine(
          openDatabase: openDatabase,
          locationGateway: locationGateway,
          readSharedString: readSharedString,
          readSharedInt: readSharedInt,
          writeSharedString: writeSharedString,
          writeSharedInt: writeSharedInt,
          updateNotification: updateNotification,
          sendToMain: sendToMain,
          clock: clock,
        );

  final PatrolBackgroundEngine engine;

  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) {
    return engine.onStart(isSystemRestart: starter == TaskStarter.system);
  }

  @override
  void onRepeatEvent(DateTime timestamp) {
    engine.onRepeatEvent(timestamp);
  }

  @override
  void onReceiveData(Object data) {
    engine.onReceiveData(data);
  }

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) {
    return engine.onDestroy();
  }
}
