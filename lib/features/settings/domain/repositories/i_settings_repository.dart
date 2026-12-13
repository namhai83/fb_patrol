import '../../../../core/config/sync_modes.dart';
import '../entities/app_settings_entity.dart';

/// Kho lưu trữ cấu hình vận hành và bảo vệ chuyển đổi Adapter đồng bộ (Pure Dart).
abstract interface class ISettingsRepository {
  Future<AppSettingsEntity> getSettings();

  Stream<AppSettingsEntity> watchSettings();

  Future<AppSettingsEntity> updateGpsParams({
    required int gpsIntervalSec,
    required double gpsDistanceFilterM,
  });

  Future<AppSettingsEntity> updatePhotoSyncMode(PhotoSyncMode mode);

  Future<AppSettingsEntity> updateDirectServerConfig({
    required String? baseUrl,
    String? bearerToken,
  });

  Future<String?> readDirectServerBearerToken();

  Future<AdapterSwitchCheckResult> canSwitchAdapter(
    SyncAdapterMode targetAdapter,
  );

  Future<AppSettingsEntity> switchSyncAdapter(SyncAdapterMode targetAdapter);
}
