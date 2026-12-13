import 'dart:async';

import 'package:fiber_patrol/core/constants/app_strings_vi.dart';
import 'package:fiber_patrol/core/constants/tracking_defaults.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';

import '../../domain/constants/patrol_strings_vi.dart';
import '../../domain/entities/gps_point_entity.dart';
import '../../domain/entities/patrol_session_entity.dart';
import '../../domain/services/i_patrol_tracking_gateway.dart';
import 'location_gateway.dart';
import 'patrol_background_engine.dart';
import 'patrol_foreground_task_handler.dart';

/// Triển khai [IPatrolTrackingGateway] dùng `flutter_foreground_task` & [ILocationGateway].
class ForegroundTrackingGateway implements IPatrolTrackingGateway {
  ForegroundTrackingGateway({
    this._locationGateway = const GeolocatorLocationGateway(),
  });

  final ILocationGateway _locationGateway;

  @override
  Future<LocationPermissionState> ensureTrackingPermissions() {
    return _locationGateway.ensureLocationPermissions();
  }

  @override
  Future<bool> isServiceRunning() async {
    try {
      return await FlutterForegroundTask.isRunningService;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> startTracking(PatrolSessionEntity session) async {
    await _persistActiveSessionKeys(session);

    final bool running = await isServiceRunning();
    final String title = session.isPaused
        ? AppStringsVi.fgTitlePaused(session.routeCode)
        : AppStringsVi.fgTitleActive(session.routeCode);
    final String body = session.isPaused
        ? AppStringsVi.fgBodyPaused
        : AppStringsVi.fgBodyActive(
            PatrolStringsVi.formatKmVi(session.totalDistanceM),
          );

    if (running) {
      FlutterForegroundTask.sendDataToTask(<String, Object?>{
        'cmd': PatrolTaskCommands.start,
        'patrolId': session.id,
      });
      await FlutterForegroundTask.updateService(
        notificationTitle: title,
        notificationText: body,
      );
      return;
    }

    final ServiceRequestResult result =
        await FlutterForegroundTask.startService(
      serviceId: TrackingDefaults.fgNotificationId,
      serviceTypes: const <ForegroundServiceTypes>[
        ForegroundServiceTypes.location,
      ],
      notificationTitle: title,
      notificationText: body,
      callback: patrolForegroundTaskCallback,
    );

    if (result is ServiceRequestFailure) {
      throw result.error;
    }
  }

  @override
  Future<void> pauseTracking(PatrolSessionEntity session) async {
    await _persistActiveSessionKeys(session);
    final bool running = await isServiceRunning();
    if (!running) return;

    FlutterForegroundTask.sendDataToTask(<String, Object?>{
      'cmd': PatrolTaskCommands.pause,
      'patrolId': session.id,
      'baseActiveDurationSec': session.activeDurationSec,
    });
    await FlutterForegroundTask.updateService(
      notificationTitle: AppStringsVi.fgTitlePaused(session.routeCode),
      notificationText: AppStringsVi.fgBodyPaused,
    );
  }

  @override
  Future<void> resumeTracking(PatrolSessionEntity session) async {
    await _persistActiveSessionKeys(session);
    final bool running = await isServiceRunning();
    if (!running) {
      await startTracking(session);
      return;
    }

    final ({DateTime? runStartedAtUtc, int baseActiveDurationSec}) anchor =
        await readTrackingRunAnchor();
    FlutterForegroundTask.sendDataToTask(<String, Object?>{
      'cmd': PatrolTaskCommands.resume,
      'patrolId': session.id,
      'segmentIndex': session.currentSegmentIndex,
      'baseActiveDurationSec': session.activeDurationSec,
      'runStartedAtUtc':
          (anchor.runStartedAtUtc ?? DateTime.now().toUtc()).toIso8601String(),
    });
    await FlutterForegroundTask.updateService(
      notificationTitle: AppStringsVi.fgTitleActive(session.routeCode),
      notificationText: AppStringsVi.fgBodyActive(
        PatrolStringsVi.formatKmVi(session.totalDistanceM),
      ),
    );
  }

  @override
  Future<void> stopTracking() async {
    try {
      await FlutterForegroundTask.removeData(
        key: PatrolForegroundStorageKeys.activePatrolId,
      );
      await FlutterForegroundTask.removeData(
        key: PatrolForegroundStorageKeys.routeCode,
      );
    } catch (_) {}

    final bool running = await isServiceRunning();
    if (!running) return;

    FlutterForegroundTask.sendDataToTask(<String, Object?>{
      'cmd': PatrolTaskCommands.stop,
    });
    await FlutterForegroundTask.stopService();
  }

  @override
  Future<void> updateThresholds({
    required int gpsIntervalSec,
    required double gpsDistanceFilterM,
  }) async {
    try {
      await FlutterForegroundTask.saveData(
        key: PatrolForegroundStorageKeys.gpsIntervalSec,
        value: gpsIntervalSec,
      );
      await FlutterForegroundTask.saveData(
        key: PatrolForegroundStorageKeys.gpsDistanceFilterM,
        value: gpsDistanceFilterM,
      );
    } catch (_) {}

    if (await isServiceRunning()) {
      FlutterForegroundTask.sendDataToTask(<String, Object?>{
        'cmd': PatrolTaskCommands.updateThresholds,
        'gpsIntervalSec': gpsIntervalSec,
        'gpsDistanceFilterM': gpsDistanceFilterM,
      });
    }
  }

  @override
  Future<void> saveTrackingRunAnchor({
    required DateTime runStartedAtUtc,
    required int baseActiveDurationSec,
  }) async {
    try {
      await FlutterForegroundTask.saveData(
        key: PatrolForegroundStorageKeys.runStartedAtUtc,
        value: runStartedAtUtc.toUtc().toIso8601String(),
      );
      await FlutterForegroundTask.saveData(
        key: PatrolForegroundStorageKeys.baseActiveDurationSec,
        value: baseActiveDurationSec,
      );
    } catch (_) {}
  }

  @override
  Future<({DateTime? runStartedAtUtc, int baseActiveDurationSec})>
      readTrackingRunAnchor() async {
    try {
      final String? runStartRaw = await FlutterForegroundTask.getData<String>(
        key: PatrolForegroundStorageKeys.runStartedAtUtc,
      );
      final int? baseDuration = await FlutterForegroundTask.getData<int>(
        key: PatrolForegroundStorageKeys.baseActiveDurationSec,
      );
      return (
        runStartedAtUtc:
            runStartRaw != null ? DateTime.tryParse(runStartRaw)?.toUtc() : null,
        baseActiveDurationSec: baseDuration ?? 0,
      );
    } catch (_) {
      return (runStartedAtUtc: null, baseActiveDurationSec: 0);
    }
  }

  @override
  Future<void> clearTrackingRunAnchor() async {
    try {
      await FlutterForegroundTask.removeData(
        key: PatrolForegroundStorageKeys.runStartedAtUtc,
      );
      await FlutterForegroundTask.removeData(
        key: PatrolForegroundStorageKeys.baseActiveDurationSec,
      );
    } catch (_) {}
  }

  @override
  Stream<LivePatrolTelemetry> watchTelemetry() {
    late final StreamController<LivePatrolTelemetry> controller;
    void onData(Object raw) {
      final LivePatrolTelemetry? parsed =
          LivePatrolTelemetry.tryFromJsonMap(raw);
      if (parsed != null && !controller.isClosed) {
        controller.add(parsed);
      }
    }

    controller = StreamController<LivePatrolTelemetry>.broadcast(
      onListen: () => FlutterForegroundTask.addTaskDataCallback(onData),
      onCancel: () {
        FlutterForegroundTask.removeTaskDataCallback(onData);
        unawaited(controller.close());
      },
    );
    return controller.stream;
  }

  Future<void> _persistActiveSessionKeys(PatrolSessionEntity session) async {
    try {
      await FlutterForegroundTask.saveData(
        key: PatrolForegroundStorageKeys.activePatrolId,
        value: session.id,
      );
      await FlutterForegroundTask.saveData(
        key: PatrolForegroundStorageKeys.routeCode,
        value: session.routeCode,
      );
    } catch (_) {}
  }
}
