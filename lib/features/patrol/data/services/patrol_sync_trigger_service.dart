import 'dart:async';

import 'package:fiber_patrol/core/database/app_database.dart';
import 'package:fiber_patrol/core/network/connectivity_monitor.dart';
import 'package:fiber_patrol/core/sync/application/sync_coordinator.dart';
import 'package:fiber_patrol/core/sync/domain/entities/sync_models.dart';

/// Dịch vụ lắng nghe `connectivity_plus` và kích hoạt `SyncCoordinator.syncPending()`
/// tự động khi thiết bị có kết nối mạng trở lại.
class PatrolSyncTriggerService {
  PatrolSyncTriggerService({
    required AppDatabase database,
    required this._connectivityMonitor,
    required this._syncCoordinator,
  }) : _db = database;

  final AppDatabase _db;
  final ConnectivityMonitor _connectivityMonitor;
  final SyncCoordinator _syncCoordinator;

  StreamSubscription<bool>? _connectivitySub;
  bool _disposed = false;

  bool get isListening => _connectivitySub != null;

  void start({bool checkImmediately = true}) {
    if (_disposed || _connectivitySub != null) return;
    _connectivitySub =
        _connectivityMonitor.watchHasNetworkTransport().listen(
      (bool hasNetwork) {
        if (hasNetwork && !_disposed) {
          unawaited(_triggerSafely());
        }
      },
      onError: (Object _, StackTrace _) {},
    );

    if (checkImmediately) {
      unawaited(_triggerSafely());
    }
  }

  Future<SyncRunSummary?> triggerSyncIfOnline({
    String? patrolId,
    bool ignoreBackoff = false,
  }) async {
    if (_disposed) return null;
    final bool hasNet = await _connectivityMonitor.hasNetworkTransportNow();
    if (!hasNet || _disposed) return null;

    final TechnicianSessionRow? activeTechnician =
        await _db.technicianSessionDao.getActiveSession();
    if (activeTechnician == null || _disposed) return null;

    return _syncCoordinator.syncPending(
      patrolId: patrolId,
      ignoreBackoff: ignoreBackoff,
      checkConnectivity: true,
    );
  }

  Future<void> _triggerSafely() async {
    try {
      await triggerSyncIfOnline();
    } catch (_) {
      // Lỗi đồng bộ đã được SyncCoordinator ghi vào sync_outbox để backoff/retry.
    }
  }

  Future<void> dispose() async {
    _disposed = true;
    await _connectivitySub?.cancel();
    _connectivitySub = null;
  }
}
