import '../../../../core/config/sync_modes.dart';

export '../../../../core/sync/domain/entities/sync_models.dart'
    show AdapterSwitchBlockedException, AdapterSwitchCheckResult;

/// Thực thể cài đặt ứng dụng cục bộ (Pure Dart, ánh xạ từ bảng `app_settings`).
class AppSettingsEntity {
  const AppSettingsEntity({
    required this.id,
    required this.syncAdapterMode,
    this.directServerBaseUrl,
    required this.gpsIntervalSec,
    required this.gpsDistanceFilterM,
    required this.photoSyncMode,
    required this.updatedAt,
  });

  final int id;
  final SyncAdapterMode syncAdapterMode;
  final String? directServerBaseUrl;
  final int gpsIntervalSec;
  final double gpsDistanceFilterM;
  final PhotoSyncMode photoSyncMode;
  final DateTime updatedAt;
}
