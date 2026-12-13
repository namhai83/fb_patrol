import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'connectivity_monitor.g.dart';

/// Theo dõi trạng thái kết nối mạng (`connectivity_plus 7.x` trả về `List<ConnectivityResult>`).
class ConnectivityMonitor {
  ConnectivityMonitor({Connectivity? connectivity})
      : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;

  bool hasNetworkFromResults(List<ConnectivityResult> results) {
    return results.any((ConnectivityResult r) => r != ConnectivityResult.none);
  }

  Stream<bool> watchHasNetworkTransport() {
    return _connectivity.onConnectivityChanged
        .map(hasNetworkFromResults)
        .distinct();
  }

  Future<bool> hasNetworkTransportNow() async {
    final List<ConnectivityResult> results =
        await _connectivity.checkConnectivity();
    return hasNetworkFromResults(results);
  }

  Future<bool> isServerReachable(Future<bool> Function() pingServer) async {
    final bool hasTransport = await hasNetworkTransportNow();
    if (!hasTransport) return false;
    try {
      return await pingServer();
    } catch (_) {
      return false;
    }
  }
}

@Riverpod(keepAlive: true)
ConnectivityMonitor connectivityMonitor(Ref ref) {
  return ConnectivityMonitor();
}

@riverpod
Stream<bool> hasNetworkStream(Ref ref) {
  return ref.watch(connectivityMonitorProvider).watchHasNetworkTransport();
}
