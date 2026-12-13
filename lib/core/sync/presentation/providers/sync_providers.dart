import 'package:dio/dio.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../features/auth/data/repositories/auth_repository_impl.dart';
import '../../../config/app_env.dart';
import '../../../config/sync_config_provider.dart';
import '../../../database/app_database.dart';
import '../../../database/connection/database_connection.dart';
import '../../../network/connectivity_monitor.dart';
import '../../../network/dio_client_factory.dart';
import '../../../network/supabase_client_provider.dart';
import '../../../security/secure_storage_service.dart';
import '../../application/sync_coordinator.dart';
import '../../data/adapters/direct_server_sync_adapter.dart';
import '../../data/adapters/supabase_staging_sync_adapter.dart';
import '../../data/mappers/sync_payload_mapper.dart';
import '../../domain/repositories/i_sync_repository.dart';

part 'sync_providers.g.dart';

@Riverpod(keepAlive: true)
SyncPayloadMapper syncPayloadMapper(Ref ref) {
  return const SyncPayloadMapper();
}

@Riverpod(keepAlive: true)
ISyncRepository syncRepository(Ref ref) {
  final SyncConfigState config = ref.watch(syncConfigProvider);
  final SyncPayloadMapper mapper = ref.watch(syncPayloadMapperProvider);

  switch (config.adapterMode) {
    case SyncAdapterMode.supabaseStaging:
      final SupabaseClient? client = ref.watch(supabaseClientProvider);
      return SupabaseStagingSyncAdapter(
        client: client,
        mapper: mapper,
      );
    case SyncAdapterMode.directServer:
      final Dio dio = ref.watch(
        directServerDioProvider(config.directServerBaseUrl),
      );
      return DirectServerSyncAdapter(
        dio: dio,
        mapper: mapper,
      );
  }
}

/// Sự kiện báo cho Auth UI biết phiên token đã hết hạn khi đồng bộ 401.
@Riverpod(keepAlive: true)
class SyncAuthExpiredSignal extends _$SyncAuthExpiredSignal {
  @override
  int build() => 0;

  void notifyExpired() {
    state = state + 1;
  }
}

@Riverpod(keepAlive: true)
SyncCoordinator syncCoordinator(Ref ref) {
  final AppDatabase db = ref.watch(appDatabaseProvider);
  final ConnectivityMonitor connectivity =
      ref.watch(connectivityMonitorProvider);
  final SyncPayloadMapper mapper = ref.watch(syncPayloadMapperProvider);
  final AppEnv env = ref.watch(appEnvProvider);
  final SecureStorageService secureStorage =
      ref.watch(secureStorageServiceProvider);

  return SyncCoordinator(
    database: db,
    syncRepositoryProvider: () => ref.read(syncRepositoryProvider),
    syncRepositoryForSettings: (AppSettingsRow settings) {
      if (ref.mounted) {
        ref.read(syncConfigProvider.notifier).applyAppSettingsRow(settings);
      }
      final SyncAdapterMode mode =
          SyncAdapterMode.fromStorageValue(settings.syncAdapterMode);
      if (mode == SyncAdapterMode.directServer) {
        final String baseUrl =
            (settings.directServerBaseUrl != null &&
                    settings.directServerBaseUrl!.trim().isNotEmpty)
                ? settings.directServerBaseUrl!.trim()
                : env.directServerBaseUrl;
        final Dio dio = DioClientFactory.createDirectServerDio(
          baseUrl: baseUrl,
          secureStorage: secureStorage,
        );
        return DirectServerSyncAdapter(
          dio: dio,
          mapper: mapper,
          ownsDio: true,
        );
      }
      return ref.read(syncRepositoryProvider);
    },
    onRefreshSession: () => ref.read(authRepositoryProvider).refreshSession(),
    onAuthExpired: () =>
        ref.read(syncAuthExpiredSignalProvider.notifier).notifyExpired(),
    connectivityMonitor: connectivity,
    mapper: mapper,
  );
}
