import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/config/app_env.dart';
import '../../../../core/config/sync_config_provider.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/database/connection/database_connection.dart';
import '../../../../core/network/supabase_client_provider.dart';
import '../../../../core/security/secure_storage_service.dart';
import '../../domain/entities/technician_entity.dart';
import '../../domain/repositories/i_auth_repository.dart';
import '../datasources/auth_local_datasource.dart';
import '../datasources/auth_remote_datasource.dart';

part 'auth_repository_impl.g.dart';

class AuthRepositoryImpl implements IAuthRepository {
  AuthRepositoryImpl({
    required AppDatabase database,
    required AuthLocalDatasource localDatasource,
    required AuthRemoteDatasource remoteDatasource,
    required this._env,
  })  : _db = database,
        _local = localDatasource,
        _remote = remoteDatasource;

  final AppDatabase _db;
  final AuthLocalDatasource _local;
  final AuthRemoteDatasource _remote;
  final AppEnv _env;

  @override
  Future<TechnicianEntity> login({
    required String email,
    required String password,
  }) async {
    final AppSettingsRow settings = await _db.appSettingsDao.getSettings();
    final SyncAdapterMode mode =
        SyncAdapterMode.fromStorageValue(settings.syncAdapterMode);

    final AuthRemoteLoginResult result;
    switch (mode) {
      case SyncAdapterMode.supabaseStaging:
        result = await _remote.loginSupabase(
          email: email,
          password: password,
        );
      case SyncAdapterMode.directServer:
        final String baseUrl =
            (settings.directServerBaseUrl != null &&
                    settings.directServerBaseUrl!.trim().isNotEmpty)
                ? settings.directServerBaseUrl!.trim()
                : _env.directServerBaseUrl;
        result = await _remote.loginDirectServer(
          baseUrl: baseUrl,
          email: email,
          password: password,
        );
    }

    await _local.saveActiveSession(
      result.technician,
      accessToken: result.accessToken,
      refreshToken: result.refreshToken,
    );
    return result.technician;
  }

  @override
  Future<TechnicianEntity?> restoreOfflineSession() {
    // Khôi phục từ SQLite kể cả khi mất sóng hoặc JWT đã quá hạn.
    return _local.getActiveSession();
  }

  @override
  Future<bool> refreshSession() async {
    final TechnicianEntity? current = await _local.getActiveSession();
    if (current == null) return false;

    final String? refreshToken = await _local.readRefreshToken();
    final AppSettingsRow settings = await _db.appSettingsDao.getSettings();

    if (current.authProvider == 'direct') {
      if (refreshToken == null || refreshToken.trim().isEmpty) {
        return false;
      }
      final String baseUrl =
          (settings.directServerBaseUrl != null &&
                  settings.directServerBaseUrl!.trim().isNotEmpty)
              ? settings.directServerBaseUrl!.trim()
              : _env.directServerBaseUrl;
      final AuthRemoteRefreshResult? refreshed =
          await _remote.refreshDirectServer(
        baseUrl: baseUrl,
        refreshToken: refreshToken,
      );
      if (refreshed == null) return false;
      await _local.updateTokensAfterRefresh(
        technicianId: current.technicianId,
        authProvider: current.authProvider,
        accessToken: refreshed.accessToken,
        refreshToken: refreshed.refreshToken,
        expiresAt: refreshed.expiresAt,
      );
      return true;
    }

    final AuthRemoteRefreshResult? refreshed = await _remote.refreshSupabase(
      refreshToken: refreshToken,
    );
    if (refreshed == null) return false;
    await _local.updateTokensAfterRefresh(
      technicianId: current.technicianId,
      authProvider: current.authProvider,
      accessToken: refreshed.accessToken,
      refreshToken: refreshed.refreshToken,
      expiresAt: refreshed.expiresAt,
    );
    return true;
  }

  @override
  Future<bool> hasUnsyncedData() => _local.hasUnsyncedData();

  @override
  Future<void> logout({bool force = false}) async {
    final TechnicianEntity? current = await _local.getActiveSession();
    if (current?.authProvider == 'supabase') {
      await _remote.logoutSupabase();
    }
    await _local.clearActiveSession();
  }

  @override
  Stream<TechnicianEntity?> watchActiveTechnician() {
    return _local.watchActiveSession();
  }
}

@Riverpod(keepAlive: true)
IAuthRepository authRepository(Ref ref) {
  final AppDatabase db = ref.watch(appDatabaseProvider);
  final SecureStorageService secureStorage =
      ref.watch(secureStorageServiceProvider);
  final SupabaseClient? supabaseClient = ref.watch(supabaseClientProvider);
  final AppEnv env = ref.watch(appEnvProvider);

  return AuthRepositoryImpl(
    database: db,
    localDatasource: AuthLocalDatasource(
      database: db,
      secureStorage: secureStorage,
    ),
    remoteDatasource: AuthRemoteDatasource(
      supabaseClient: supabaseClient,
    ),
    env: env,
  );
}
