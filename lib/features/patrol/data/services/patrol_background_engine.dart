import 'dart:async';
import 'dart:math' as math;

import 'package:drift/drift.dart';
import 'package:fiber_patrol/core/constants/app_strings_vi.dart';
import 'package:fiber_patrol/core/database/app_database.dart';
import 'package:fiber_patrol/core/database/connection/background_db_bridge.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:uuid/uuid.dart';

import '../../domain/constants/patrol_strings_vi.dart';
import '../../domain/entities/gps_point_entity.dart';
import '../../domain/services/gps_dual_trigger_filter.dart';
import 'location_gateway.dart';

/// Khóa lưu trữ trạng thái chia sẻ qua `FlutterForegroundTask.saveData`/`getData`.
abstract final class PatrolForegroundStorageKeys {
  static const String activePatrolId = 'patrol_active_id';
  static const String routeCode = 'patrol_route_code';
  static const String runStartedAtUtc = 'patrol_run_started_at_utc';
  static const String baseActiveDurationSec = 'patrol_base_active_duration_sec';
  static const String gpsIntervalSec = 'patrol_gps_interval_sec';
  static const String gpsDistanceFilterM = 'patrol_gps_distance_filter_m';
}

/// Tên lệnh giao tiếp JSON-safe giữa UI Isolate và `PatrolForegroundTaskHandler`.
abstract final class PatrolTaskCommands {
  static const String start = 'start';
  static const String pause = 'pause';
  static const String resume = 'resume';
  static const String stop = 'stop';
  static const String updateThresholds = 'update_thresholds';
}

/// Bộ xử lý GPS chạy ngầm độc lập với Flutter channel để có thể kiểm thử trực tiếp
/// cùng `AppDatabase` + `DriftIsolate` trong `flutter test`.
class PatrolBackgroundEngine {
  PatrolBackgroundEngine({
    Future<AppDatabase> Function()? openDatabase,
    ILocationGateway? locationGateway,
    Future<String?> Function(String key)? readSharedString,
    Future<int?> Function(String key)? readSharedInt,
    Future<void> Function(String key, String value)? writeSharedString,
    Future<void> Function(String key, int value)? writeSharedInt,
    Future<void> Function(String title, String text)? updateNotification,
    void Function(Object data)? sendToMain,
    this._uuid = const Uuid(),
    DateTime Function()? clock,
  })  : _openDatabase = openDatabase ?? openBackgroundAppDatabase,
        _locationGateway = locationGateway ?? const GeolocatorLocationGateway(),
        _readSharedString = readSharedString ??
            ((String key) => FlutterForegroundTask.getData<String>(key: key)),
        _readSharedInt = readSharedInt ??
            ((String key) => FlutterForegroundTask.getData<int>(key: key)),
        _writeSharedString = writeSharedString ??
            ((String key, String value) =>
                FlutterForegroundTask.saveData(key: key, value: value)),
        _writeSharedInt = writeSharedInt ??
            ((String key, int value) =>
                FlutterForegroundTask.saveData(key: key, value: value)),
        _updateNotification = updateNotification ?? _defaultUpdateNotification,
        _sendToMain = sendToMain ?? FlutterForegroundTask.sendDataToMain,
        _clock = clock ?? (() => DateTime.now().toUtc());

  final Future<AppDatabase> Function() _openDatabase;
  final ILocationGateway _locationGateway;
  final Future<String?> Function(String key) _readSharedString;
  final Future<int?> Function(String key) _readSharedInt;
  final Future<void> Function(String key, String value) _writeSharedString;
  final Future<void> Function(String key, int value) _writeSharedInt;
  final Future<void> Function(String title, String text) _updateNotification;
  final void Function(Object data) _sendToMain;
  final Uuid _uuid;
  final DateTime Function() _clock;

  final GpsDualTriggerFilter _filter = GpsDualTriggerFilter();

  AppDatabase? _db;
  StreamSubscription<GpsSample>? _locationSub;
  Future<void> _processingChain = Future<void>.value();

  String? _patrolId;
  String _routeCode = '';
  int _sequenceNo = 0;
  int _segmentIndex = 0;
  double _totalDistanceM = 0.0;
  int _baseActiveDurationSec = 0;
  DateTime? _runStartedAtUtc;
  bool _isPaused = false;
  bool _isDisposed = false;

  bool get isListeningLocation => _locationSub != null;
  int get currentSequenceNo => _sequenceNo;
  int get currentSegmentIndex => _segmentIndex;

  static Future<void> _defaultUpdateNotification(
    String title,
    String text,
  ) async {
    try {
      await FlutterForegroundTask.updateService(
        notificationTitle: title,
        notificationText: text,
      );
    } catch (_) {
      // Bỏ qua trong môi trường headless test không có service binding.
    }
  }

  Future<void> _saveTrackingRunAnchor({
    required DateTime runStartedAtUtc,
    required int baseActiveDurationSec,
  }) async {
    try {
      await _writeSharedString(
        PatrolForegroundStorageKeys.runStartedAtUtc,
        runStartedAtUtc.toUtc().toIso8601String(),
      );
      await _writeSharedInt(
        PatrolForegroundStorageKeys.baseActiveDurationSec,
        baseActiveDurationSec,
      );
    } catch (_) {}
  }

  Future<void> onStart({bool isSystemRestart = false}) async {
    if (_isDisposed) return;
    _db ??= await _openDatabase();
    final AppDatabase db = _db!;

    String? patrolId;
    try {
      patrolId = await _readSharedString(
        PatrolForegroundStorageKeys.activePatrolId,
      );
    } catch (_) {
      patrolId = null;
    }

    PatrolSessionRow? session;
    if (patrolId != null && patrolId.trim().isNotEmpty) {
      final PatrolSessionRow? candidate =
          await db.patrolSessionDao.getById(patrolId.trim());
      if (candidate != null &&
          (candidate.status == 'active' || candidate.status == 'paused')) {
        session = candidate;
      }
    }
    session ??= await db.patrolSessionDao.getOngoingSession();

    if (session == null ||
        (session.status != 'active' && session.status != 'paused')) {
      return;
    }

    if (patrolId?.trim() != session.id) {
      try {
        await _writeSharedString(
          PatrolForegroundStorageKeys.activePatrolId,
          session.id,
        );
      } catch (_) {}
    }

    await _hydrateFromSession(
      db,
      session,
      isSystemRestart: isSystemRestart,
    );
    if (_isPaused) {
      await _updateNotification(
        AppStringsVi.fgTitlePaused(_routeCode),
        AppStringsVi.fgBodyPaused,
      );
      return;
    }

    _ensureLocationSubscription();
    await _updateNotification(
      AppStringsVi.fgTitleActive(_routeCode),
      AppStringsVi.fgBodyActive(PatrolStringsVi.formatKmVi(_totalDistanceM)),
    );
  }

  Future<void> _hydrateFromSession(
    AppDatabase db,
    PatrolSessionRow session, {
    bool isSystemRestart = false,
  }) async {
    _patrolId = session.id;
    _routeCode = session.routeCode;
    _totalDistanceM = session.totalDistanceM;
    _isPaused = session.status == 'paused';

    _filter.updateThresholds(
      intervalSec: session.gpsIntervalSec,
      distanceFilterM: session.gpsDistanceFilterM,
    );

    final ({int lastSeq, int lastSeg}) lastMeta =
        await db.gpsPointDao.getLastSequenceAndSegment(session.id);
    _sequenceNo = lastMeta.lastSeq;

    final List<GpsPointRow> existingPoints =
        await db.gpsPointDao.getPointsForPatrol(session.id);

    int? sharedBaseDuration;
    String? sharedRunStartIso;
    try {
      sharedBaseDuration = await _readSharedInt(
        PatrolForegroundStorageKeys.baseActiveDurationSec,
      );
      sharedRunStartIso = await _readSharedString(
        PatrolForegroundStorageKeys.runStartedAtUtc,
      );
    } catch (_) {}

    final DateTime? parsedAnchor = sharedRunStartIso != null
        ? DateTime.tryParse(sharedRunStartIso)?.toUtc()
        : null;
    final DateTime nowUtc = _clock().toUtc();

    if (_isPaused) {
      _segmentIndex = session.currentSegmentIndex;
      _baseActiveDurationSec =
          sharedBaseDuration != null &&
                  sharedBaseDuration >= session.activeDurationSec
              ? sharedBaseDuration
              : session.activeDurationSec;
      _runStartedAtUtc = null;
      _filter.resetForNewSegment(_segmentIndex);
      return;
    }

    final DateTime sessionStartedUtc =
        DateTime.parse(session.startedAt).toUtc();
    final DateTime sessionUpdatedUtc =
        DateTime.parse(session.updatedAt).toUtc();
    final DateTime? lastPointUtc = existingPoints.isNotEmpty
        ? DateTime.parse(existingPoints.last.timestamp).toUtc()
        : null;
    final DateTime preCrashAnchor = parsedAnchor ?? sessionStartedUtc;
    DateTime lastKnownActivityUtc = (lastPointUtc != null &&
            lastPointUtc.isAfter(sessionUpdatedUtc))
        ? lastPointUtc
        : sessionUpdatedUtc;
    if (lastKnownActivityUtc.isBefore(preCrashAnchor)) {
      lastKnownActivityUtc = preCrashAnchor;
    }

    final int staleThresholdSec = math.max(session.gpsIntervalSec * 3, 60);
    final bool hasStaleRestartGap =
        nowUtc.difference(lastKnownActivityUtc) >
            Duration(seconds: staleThresholdSec);

    if (isSystemRestart || hasStaleRestartGap) {
      final int preCrashElapsedSec = math.max(
        0,
        lastKnownActivityUtc.difference(preCrashAnchor).inSeconds,
      );
      final int anchorBaseSec = sharedBaseDuration ?? 0;
      final int recoveredBaseSec = math.max(
        session.activeDurationSec,
        anchorBaseSec + preCrashElapsedSec,
      );
      final int nextSegmentIndex =
          math.max(session.currentSegmentIndex, lastMeta.lastSeg) + 1;
      final String nowIso = nowUtc.toIso8601String();

      await db.transaction(() async {
        await db.patrolSessionDao.updateLifecycleStatus(
          id: session.id,
          status: 'active',
          clearPausedAt: true,
          currentSegmentIndex: nextSegmentIndex,
          activeDurationSec: recoveredBaseSec,
          syncStatus: 'pending',
          updatedAt: nowIso,
        );
        await db.syncOutboxDao.enqueueTask(
          SyncOutboxCompanion.insert(
            id: _uuid.v4(),
            entityType: 'patrol_start',
            entityId: session.id,
            patrolId: session.id,
            createdAt: nowIso,
            updatedAt: nowIso,
          ),
        );
      });

      _segmentIndex = nextSegmentIndex;
      _baseActiveDurationSec = recoveredBaseSec;
      _runStartedAtUtc = nowUtc;
      _filter.resetForNewSegment(nextSegmentIndex);
      await _saveTrackingRunAnchor(
        runStartedAtUtc: nowUtc,
        baseActiveDurationSec: recoveredBaseSec,
      );
      return;
    }

    _segmentIndex = session.currentSegmentIndex;
    _baseActiveDurationSec =
        sharedBaseDuration != null &&
                sharedBaseDuration >= session.activeDurationSec
            ? sharedBaseDuration
            : session.activeDurationSec;
    _runStartedAtUtc = parsedAnchor ?? nowUtc;

    GpsPointRow? lastInCurrentSegment;
    for (int i = existingPoints.length - 1; i >= 0; i--) {
      if (existingPoints[i].segmentIndex == _segmentIndex) {
        lastInCurrentSegment = existingPoints[i];
        break;
      }
    }

    if (lastInCurrentSegment != null) {
      _filter.seedLastAccepted(
        GpsSample(
          latitude: lastInCurrentSegment.latitude,
          longitude: lastInCurrentSegment.longitude,
          altitude: lastInCurrentSegment.altitude,
          accuracy: lastInCurrentSegment.accuracy,
          speed: lastInCurrentSegment.speed,
          timestamp: DateTime.parse(lastInCurrentSegment.timestamp).toUtc(),
        ),
        segmentIndex: _segmentIndex,
      );
    } else {
      _filter.resetForNewSegment(_segmentIndex);
    }
  }

  void _ensureLocationSubscription() {
    if (_isDisposed || _isPaused || _locationSub != null) return;
    _locationSub = _locationGateway.watchPositions().listen(
      (GpsSample sample) {
        _enqueueSample(sample);
      },
      onError: (Object _, StackTrace _) {
        // Giữ nguyên stream listener khi có lỗi định vị tạm thời từ OS.
      },
    );
  }

  void _enqueueSample(GpsSample sample) {
    if (_isDisposed || _isPaused) return;
    _processingChain = _processingChain
        .then((_) => _processSample(sample))
        .catchError((Object _, StackTrace _) {});
  }

  /// Phương thức hỗ trợ kiểm thử đồng bộ: đợi toàn bộ hàng đợi xử lý điểm GPS hoàn tất.
  Future<void> flushPendingProcessing() => _processingChain;

  Future<void> _processSample(GpsSample sample) async {
    if (_isDisposed || _isPaused) return;
    final AppDatabase? db = _db;
    final String? patrolId = _patrolId;
    if (db == null || patrolId == null) return;

    final PatrolSessionRow? row = await db.patrolSessionDao.getById(patrolId);
    if (row == null || row.status != 'active') {
      _isPaused = true;
      return;
    }

    if (row.currentSegmentIndex != _segmentIndex) {
      _segmentIndex = row.currentSegmentIndex;
      _filter.resetForNewSegment(_segmentIndex);
    }

    final DualTriggerDecision decision = _filter.evaluate(
      sample,
      segmentIndex: _segmentIndex,
    );
    if (!decision.accepted) {
      return;
    }

    final DateTime nowUtc = _clock().toUtc();
    final String nowIso = nowUtc.toIso8601String();
    final GpsSample clean = sample.sanitized();
    final int activeDurationSec = _computeActiveDurationSec(
      nowUtc,
      persistedFloor: row.activeDurationSec,
    );

    final ({int lastSeq, int lastSeg}) dbLast =
        await db.gpsPointDao.getLastSequenceAndSegment(patrolId);
    final int nextSeq =
        (_sequenceNo > dbLast.lastSeq ? _sequenceNo : dbLast.lastSeq) + 1;
    _sequenceNo = nextSeq;

    await db.transaction(() async {
      await db.gpsPointDao.insertPointAndUpdatePatrol(
        point: GpsPointsCompanion.insert(
          id: _uuid.v4(),
          patrolId: patrolId,
          sequenceNo: nextSeq,
          segmentIndex: Value<int>(_segmentIndex),
          latitude: clean.latitude,
          longitude: clean.longitude,
          altitude: Value<double>(clean.altitude),
          accuracy: Value<double>(clean.accuracy),
          speed: Value<double>(clean.speed),
          timestamp: clean.timestamp.toUtc().toIso8601String(),
          syncStatus: const Value<String>('pending'),
          createdAt: nowIso,
        ),
        deltaDistanceM: decision.deltaDistanceM,
        activeDurationSec: activeDurationSec,
        updatedAt: nowIso,
      );

      await db.syncOutboxDao.enqueueTask(
        SyncOutboxCompanion.insert(
          id: _uuid.v4(),
          entityType: 'gps_batch',
          entityId: patrolId,
          patrolId: patrolId,
          createdAt: nowIso,
          updatedAt: nowIso,
        ),
      );
    });

    _totalDistanceM = row.totalDistanceM + decision.deltaDistanceM;
    await _updateNotification(
      AppStringsVi.fgTitleActive(_routeCode),
      AppStringsVi.fgBodyActive(PatrolStringsVi.formatKmVi(_totalDistanceM)),
    );

    final LivePatrolTelemetry telemetry = LivePatrolTelemetry(
      patrolId: patrolId,
      status: 'active',
      segmentIndex: _segmentIndex,
      sequenceNo: nextSeq,
      totalDistanceM: _totalDistanceM,
      activeDurationSec: activeDurationSec,
      latitude: clean.latitude,
      longitude: clean.longitude,
      accuracy: clean.accuracy,
      speed: clean.speed,
      timestamp: clean.timestamp.toUtc(),
    );
    try {
      _sendToMain(telemetry.toJsonMap());
    } catch (_) {}
  }

  int _computeActiveDurationSec(
    DateTime nowUtc, {
    required int persistedFloor,
  }) {
    final DateTime? anchor = _runStartedAtUtc;
    if (anchor == null) {
      return persistedFloor > _baseActiveDurationSec
          ? persistedFloor
          : _baseActiveDurationSec;
    }
    final int elapsed = nowUtc.difference(anchor).inSeconds;
    final int computed = _baseActiveDurationSec + (elapsed < 0 ? 0 : elapsed);
    return computed > persistedFloor ? computed : persistedFloor;
  }

  void onRepeatEvent(DateTime timestamp) {
    if (_isDisposed || _isPaused) return;
    if (_patrolId != null && _locationSub == null) {
      _ensureLocationSubscription();
    }
  }

  void onReceiveData(Object data) {
    if (_isDisposed || data is! Map<Object?, Object?>) return;
    final String? cmd = data['cmd'] as String?;
    if (cmd == null) return;

    _processingChain = _processingChain
        .then((_) => _handleCommand(cmd, data))
        .catchError((Object _, StackTrace _) {});
  }

  Future<void> _handleCommand(
    String cmd,
    Map<Object?, Object?> data,
  ) async {
    if (_isDisposed) return;

    switch (cmd) {
      case PatrolTaskCommands.start:
        final String? patrolId = data['patrolId'] as String?;
        if (patrolId != null && _db != null) {
          final PatrolSessionRow? row =
              await _db!.patrolSessionDao.getById(patrolId);
          if (row != null) {
            await _hydrateFromSession(_db!, row);
          }
        }
        if (!_isPaused) {
          _ensureLocationSubscription();
          await _updateNotification(
            AppStringsVi.fgTitleActive(_routeCode),
            AppStringsVi.fgBodyActive(
              PatrolStringsVi.formatKmVi(_totalDistanceM),
            ),
          );
        }
      case PatrolTaskCommands.pause:
        _isPaused = true;
        await _locationSub?.cancel();
        _locationSub = null;
        final num? baseDuration = data['baseActiveDurationSec'] as num?;
        if (baseDuration != null) {
          _baseActiveDurationSec = baseDuration.toInt();
        }
        _runStartedAtUtc = null;
        await _updateNotification(
          AppStringsVi.fgTitlePaused(_routeCode),
          AppStringsVi.fgBodyPaused,
        );
      case PatrolTaskCommands.resume:
        _isPaused = false;
        final num? segmentIdx = data['segmentIndex'] as num?;
        if (segmentIdx != null) {
          _segmentIndex = segmentIdx.toInt();
        } else if (_db != null && _patrolId != null) {
          final PatrolSessionRow? row =
              await _db!.patrolSessionDao.getById(_patrolId!);
          if (row != null) {
            _segmentIndex = row.currentSegmentIndex;
          }
        }
        final num? baseDuration = data['baseActiveDurationSec'] as num?;
        if (baseDuration != null) {
          _baseActiveDurationSec = baseDuration.toInt();
        }
        final String? runStartRaw = data['runStartedAtUtc'] as String?;
        final DateTime? parsedRunStart =
            runStartRaw != null ? DateTime.tryParse(runStartRaw) : null;
        _runStartedAtUtc = parsedRunStart?.toUtc() ?? _clock().toUtc();
        _filter.resetForNewSegment(_segmentIndex);
        _ensureLocationSubscription();
        await _updateNotification(
          AppStringsVi.fgTitleActive(_routeCode),
          AppStringsVi.fgBodyActive(
            PatrolStringsVi.formatKmVi(_totalDistanceM),
          ),
        );
      case PatrolTaskCommands.updateThresholds:
        final num? intervalSec = data['gpsIntervalSec'] as num?;
        final num? distanceFilterM = data['gpsDistanceFilterM'] as num?;
        _filter.updateThresholds(
          intervalSec: intervalSec?.toInt(),
          distanceFilterM: distanceFilterM?.toDouble(),
        );
      case PatrolTaskCommands.stop:
        _isPaused = true;
        await _locationSub?.cancel();
        _locationSub = null;
    }
  }

  Future<void> onDestroy() async {
    _isDisposed = true;
    _isPaused = true;
    await _locationSub?.cancel();
    _locationSub = null;
    await _processingChain;
    final AppDatabase? db = _db;
    _db = null;
    await db?.close();
  }
}
