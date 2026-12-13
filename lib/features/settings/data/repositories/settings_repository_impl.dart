import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/config/sync_config_provider.dart';
import '../../../../core/constants/app_strings_vi.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/database/connection/database_connection.dart';
import '../../../../core/database/daos/app_settings_dao.dart';
import '../../../../core/database/daos/sync_outbox_dao.dart';
import '../../../../core/database/daos/technician_session_dao.dart';
import '../../../../core/network/dio_client_factory.dart';
import '../../../../core/security/secure_storage_service.dart';
import '../../domain/entities/app_settings_entity.dart';
import '../../domain/repositories/i_settings_repository.dart';

part 'settings_repository_impl.g.dart';

class SettingsRepositoryImpl implements ISettingsRepository {
  SettingsRepositoryImpl({
    required this._appSettingsDao,
    required this._syncOutboxDao,
    required this._technicianSessionDao,
    required this._secureStorageService,
    this._onSettingsChanged,
  });

  final AppSettingsDao _appSettingsDao;
  final SyncOutboxDao _syncOutboxDao;
  final TechnicianSessionDao _technicianSessionDao;
  final SecureStorageService _secureStorageService;
  final void Function(AppSettingsEntity updated)? _onSettingsChanged;

  @override
  Future<AppSettingsEntity> getSettings() async {
    final AppSettingsRow row = await _appSettingsDao.getSettings();
    return mapRow(row);
  }

  @override
  Stream<AppSettingsEntity> watchSettings() {
    return _appSettingsDao.watchSettings().map(mapRow);
  }

  @override
  Future<AppSettingsEntity> updateGpsParams({
    required int gpsIntervalSec,
    required double gpsDistanceFilterM,
  }) async {
    final AppSettingsRow row = await _appSettingsDao.updateSettings(
      gpsIntervalSec: gpsIntervalSec < 1 ? 1 : gpsIntervalSec,
      gpsDistanceFilterM: gpsDistanceFilterM < 0.0 ? 0.0 : gpsDistanceFilterM,
      updatedAt: DateTime.now().toUtc().toIso8601String(),
    );
    final AppSettingsEntity entity = mapRow(row);
    _onSettingsChanged?.call(entity);
    return entity;
  }

  @override
  Future<AppSettingsEntity> updatePhotoSyncMode(PhotoSyncMode mode) async {
    final AppSettingsRow row = await _appSettingsDao.updateSettings(
      photoSyncMode: mode.storageValue,
      updatedAt: DateTime.now().toUtc().toIso8601String(),
    );
    final AppSettingsEntity entity = mapRow(row);
    _onSettingsChanged?.call(entity);
    return entity;
  }

  @override
  Future<AppSettingsEntity> updateDirectServerConfig({
    required String? baseUrl,
    String? bearerToken,
  }) async {
    final String? normalized = (baseUrl != null && baseUrl.trim().isNotEmpty)
        ? DioClientFactory.normalizeBaseUrl(baseUrl)
        : null;
    if (bearerToken != null) {
      await _secureStorageService.saveDirectServerBearerToken(bearerToken);
    }
    final AppSettingsRow row = await _appSettingsDao.updateSettings(
      directServerBaseUrl: normalized,
      clearDirectServerBaseUrl: normalized == null,
      updatedAt: DateTime.now().toUtc().toIso8601String(),
    );
    final AppSettingsEntity entity = mapRow(row);
    _onSettingsChanged?.call(entity);
    return entity;
  }

  @override
  Future<String?> readDirectServerBearerToken() {
    return _secureStorageService.readDirectServerBearerToken();
  }

  @override
  Future<AdapterSwitchCheckResult> canSwitchAdapter(
    SyncAdapterMode targetAdapter,
  ) async {
    final AppSettingsRow current = await _appSettingsDao.getSettings();
    final SyncAdapterMode currentMode =
        SyncAdapterMode.fromStorageValue(current.syncAdapterMode);
    if (currentMode == targetAdapter) {
      return const AdapterSwitchCheckResult(
        allowed: true,
        pendingOutboxCount: 0,
        authProviderMismatch: false,
      );
    }

    final int pendingOutboxCount =
        await _syncOutboxDao.countActiveOutboxTasks();
    final TechnicianSessionRow? activeSession =
        await _technicianSessionDao.getActiveSession();

    final bool authProviderMismatch = activeSession != null &&
        ((targetAdapter == SyncAdapterMode.supabaseStaging &&
                activeSession.authProvider != 'supabase') ||
            (targetAdapter == SyncAdapterMode.directServer &&
                activeSession.authProvider != 'direct'));

    final bool allowed = pendingOutboxCount == 0 && !authProviderMismatch;
    return AdapterSwitchCheckResult(
      allowed: allowed,
      reasonVi: allowed ? null : AppStringsVi.adapterSwitchBlockedBody,
      pendingOutboxCount: pendingOutboxCount,
      authProviderMismatch: authProviderMismatch,
    );
  }

  @override
  Future<AppSettingsEntity> switchSyncAdapter(
    SyncAdapterMode targetAdapter,
  ) async {
    final AdapterSwitchCheckResult check = await canSwitchAdapter(targetAdapter);
    if (!check.allowed) {
      throw AdapterSwitchBlockedException(check);
    }
    final AppSettingsRow row = await _appSettingsDao.updateSettings(
      syncAdapterMode: targetAdapter.storageValue,
      updatedAt: DateTime.now().toUtc().toIso8601String(),
    );
    final AppSettingsEntity entity = mapRow(row);
    _onSettingsChanged?.call(entity);
    return entity;
  }

  static AppSettingsEntity mapRow(AppSettingsRow row) {
    return AppSettingsEntity(
      id: row.id,
      syncAdapterMode: SyncAdapterMode.fromStorageValue(row.syncAdapterMode),
      directServerBaseUrl: row.directServerBaseUrl,
      gpsIntervalSec: row.gpsIntervalSec,
      gpsDistanceFilterM: row.gpsDistanceFilterM,
      photoSyncMode: PhotoSyncMode.fromStorageValue(row.photoSyncMode),
      updatedAt: DateTime.tryParse(row.updatedAt) ?? DateTime.now().toUtc(),
    );
  }
}

@Riverpod(keepAlive: true)
ISettingsRepository settingsRepository(Ref ref) {
  final AppDatabase db = ref.watch(appDatabaseProvider);
  final SecureStorageService secureStorage =
      ref.watch(secureStorageServiceProvider);
  return SettingsRepositoryImpl(
    appSettingsDao: db.appSettingsDao,
    syncOutboxDao: db.syncOutboxDao,
    technicianSessionDao: db.technicianSessionDao,
    secureStorageService: secureStorage,
    onSettingsChanged: (AppSettingsEntity updated) {
      ref.read(syncConfigProvider.notifier).applyAppSettings(updated);
    },
  );
}
