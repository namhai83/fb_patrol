import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../features/settings/data/repositories/settings_repository_impl.dart';
import '../../features/settings/domain/entities/app_settings_entity.dart';
import '../constants/tracking_defaults.dart';
import '../database/app_database.dart';
import '../database/connection/database_connection.dart';
import 'app_env.dart';
import 'sync_modes.dart';

export 'sync_modes.dart';

part 'sync_config_provider.g.dart';

/// Trạng thái cấu hình đồng bộ & GPS hiện hành (đồng bộ hóa với `app_settings` SQLite
/// khi `appDatabaseProvider` sẵn sàng, fallback từ [AppEnv] khi khởi tạo).
class SyncConfigState {
  const SyncConfigState({
    required this.adapterMode,
    required this.directServerBaseUrl,
    required this.mapTileUrlTemplate,
    required this.gpsIntervalSec,
    required this.gpsDistanceFilterM,
    required this.photoSyncMode,
  });

  factory SyncConfigState.fromEnv(AppEnv env) {
    return SyncConfigState(
      adapterMode: SyncAdapterMode.fromStorageValue(env.defaultSyncAdapter),
      directServerBaseUrl: env.directServerBaseUrl,
      mapTileUrlTemplate: env.mapTileUrlTemplate,
      gpsIntervalSec: TrackingDefaults.gpsIntervalSec,
      gpsDistanceFilterM: TrackingDefaults.gpsDistanceFilterM,
      photoSyncMode: PhotoSyncMode.auto,
    );
  }

  final SyncAdapterMode adapterMode;
  final String directServerBaseUrl;
  final String mapTileUrlTemplate;
  final int gpsIntervalSec;
  final double gpsDistanceFilterM;
  final PhotoSyncMode photoSyncMode;

  SyncConfigState copyWith({
    SyncAdapterMode? adapterMode,
    String? directServerBaseUrl,
    String? mapTileUrlTemplate,
    int? gpsIntervalSec,
    double? gpsDistanceFilterM,
    PhotoSyncMode? photoSyncMode,
  }) {
    return SyncConfigState(
      adapterMode: adapterMode ?? this.adapterMode,
      directServerBaseUrl: directServerBaseUrl ?? this.directServerBaseUrl,
      mapTileUrlTemplate: mapTileUrlTemplate ?? this.mapTileUrlTemplate,
      gpsIntervalSec: gpsIntervalSec ?? this.gpsIntervalSec,
      gpsDistanceFilterM: gpsDistanceFilterM ?? this.gpsDistanceFilterM,
      photoSyncMode: photoSyncMode ?? this.photoSyncMode,
    );
  }
}

/// Provider cung cấp [AppEnv] đã nạp từ `bootstrap()`. Có thể override tại `ProviderScope`.
@Riverpod(keepAlive: true)
AppEnv appEnv(Ref ref) => AppEnv.defaults();

/// Giá trị [AppSettingsEntity] nạp đồng bộ trước `runApp` trong `bootstrap()` để
/// `syncConfigProvider` và `syncRepositoryProvider` có ngay cấu hình chuẩn khi cold start.
@Riverpod(keepAlive: true)
AppSettingsEntity? initialAppSettings(Ref ref) => null;

/// Luồng phản ứng đọc bảng `app_settings (id = 1)` từ SQLite.
@Riverpod(keepAlive: true)
Stream<AppSettingsEntity> appSettingsStream(Ref ref) {
  return ref.watch(settingsRepositoryProvider).watchSettings();
}

/// Provider cấu hình đồng bộ & tham số GPS trung tâm (`keepAlive: true`).
@Riverpod(keepAlive: true)
class SyncConfig extends _$SyncConfig {
  DateTime? _latestAppliedUpdatedAt;
  late AppEnv _env;

  @override
  SyncConfigState build() {
    _env = ref.watch(appEnvProvider);
    final AppSettingsEntity? initialSettings =
        ref.watch(initialAppSettingsProvider);
    SyncConfigState initialState = SyncConfigState.fromEnv(_env);
    _latestAppliedUpdatedAt = null;

    if (initialSettings != null) {
      _latestAppliedUpdatedAt = initialSettings.updatedAt.toUtc();
      initialState = _mergeSettings(initialState, initialSettings, _env);
    }

    AppDatabase? db;
    try {
      db = ref.watch(appDatabaseProvider);
    } catch (_) {
      db = null;
    }

    if (db != null) {
      // Đăng ký trực tiếp stream từ Drift DAO (không qua StreamProvider ref.listen)
      // để không bị Riverpod 3 tự pause khi chưa có Widget listen syncConfigProvider.
      final StreamSubscription<AppSettingsRow> sub =
          db.appSettingsDao.watchSettings().listen(
        (AppSettingsRow row) {
          if (!ref.mounted) return;
          _applyRowIfFresh(row);
        },
        onError: (Object _, StackTrace _) {},
      );
      ref.onDispose(sub.cancel);

      if (initialSettings == null) {
        unawaited(
          db.appSettingsDao.getSettings().then(
            (AppSettingsRow row) {
              if (!ref.mounted) return;
              _applyRowIfFresh(row);
            },
            onError: (Object _, StackTrace _) {},
          ),
        );
      }
    }

    return initialState;
  }

  /// Áp dụng đồng bộ ngay lập tức [AppSettingsEntity] vừa lưu vào SQLite
  /// (gọi từ `SettingsRepositoryImpl` trước khi `Future` trả về).
  void applyAppSettings(AppSettingsEntity settings) {
    final DateTime incomingTs = settings.updatedAt.toUtc();
    if (_latestAppliedUpdatedAt == null ||
        !incomingTs.isBefore(_latestAppliedUpdatedAt!)) {
      _latestAppliedUpdatedAt = incomingTs;
    }
    state = _mergeSettings(state, settings, _env);
  }

  /// Áp dụng đồng bộ [AppSettingsRow] đọc trực tiếp từ SQLite.
  void applyAppSettingsRow(AppSettingsRow row) {
    applyAppSettings(SettingsRepositoryImpl.mapRow(row));
  }

  void _applyRowIfFresh(AppSettingsRow row) {
    final DateTime? rowUpdatedAt = DateTime.tryParse(row.updatedAt)?.toUtc();
    if (_latestAppliedUpdatedAt != null &&
        rowUpdatedAt != null &&
        rowUpdatedAt.isBefore(_latestAppliedUpdatedAt!)) {
      return;
    }
    applyAppSettings(SettingsRepositoryImpl.mapRow(row));
  }

  SyncConfigState _mergeSettings(
    SyncConfigState current,
    AppSettingsEntity settings,
    AppEnv env,
  ) {
    final String effectiveBaseUrl =
        (settings.directServerBaseUrl != null &&
                settings.directServerBaseUrl!.trim().isNotEmpty)
            ? settings.directServerBaseUrl!.trim()
            : env.directServerBaseUrl;
    return current.copyWith(
      adapterMode: settings.syncAdapterMode,
      directServerBaseUrl: effectiveBaseUrl,
      gpsIntervalSec: settings.gpsIntervalSec,
      gpsDistanceFilterM: settings.gpsDistanceFilterM,
      photoSyncMode: settings.photoSyncMode,
    );
  }

  void updateAdapterMode(SyncAdapterMode mode) {
    state = state.copyWith(adapterMode: mode);
  }

  void updateDirectServerBaseUrl(String url) {
    state = state.copyWith(directServerBaseUrl: url.trim());
  }

  void updateGpsTrackingParams({
    required int intervalSec,
    required double distanceFilterM,
  }) {
    state = state.copyWith(
      gpsIntervalSec: intervalSec,
      gpsDistanceFilterM: distanceFilterM,
    );
  }

  void updatePhotoSyncMode(PhotoSyncMode mode) {
    state = state.copyWith(photoSyncMode: mode);
  }
}
