/// Trạng thái đồng bộ của một ảnh hiện trường trong hàng đợi cục bộ (Pure Dart).
enum PhotoItemSyncStatus {
  pending('pending'),
  syncing('syncing'),
  synced('synced'),
  failed('failed');

  const PhotoItemSyncStatus(this.storageValue);

  final String storageValue;

  static PhotoItemSyncStatus fromStorageValue(String value) {
    return switch (value) {
      'syncing' => PhotoItemSyncStatus.syncing,
      'synced' => PhotoItemSyncStatus.synced,
      'failed' => PhotoItemSyncStatus.failed,
      _ => PhotoItemSyncStatus.pending,
    };
  }
}

/// Thực thể ảnh hiện trường ánh xạ 1-to-1 với 19 cột bảng `patrol_photos` (Pure Dart).
class PatrolPhotoEntity {
  const PatrolPhotoEntity({
    required this.id,
    required this.patrolId,
    required this.localFilePath,
    required this.localFileDeleted,
    required this.fileName,
    required this.fileSizeBytes,
    required this.fileSha256,
    this.remoteStoragePath,
    required this.latitude,
    required this.longitude,
    this.altitude,
    required this.capturedAt,
    required this.watermarkText,
    required this.exifWritten,
    this.note,
    required this.syncStatus,
    this.lastSyncError,
    this.syncedAt,
    required this.createdAt,
  });

  final String id;
  final String patrolId;
  final String localFilePath;
  final bool localFileDeleted;
  final String fileName;
  final int fileSizeBytes;
  final String fileSha256;
  final String? remoteStoragePath;
  final double latitude;
  final double longitude;
  final double? altitude;
  final DateTime capturedAt;
  final String watermarkText;
  final bool exifWritten;
  final String? note;
  final PhotoItemSyncStatus syncStatus;
  final String? lastSyncError;
  final DateTime? syncedAt;
  final DateTime createdAt;

  bool get isLocallyAvailable => !localFileDeleted;

  bool get canDeleteLocalFile =>
      syncStatus == PhotoItemSyncStatus.synced && !localFileDeleted;

  bool get isPendingOrFailed =>
      syncStatus == PhotoItemSyncStatus.pending ||
      syncStatus == PhotoItemSyncStatus.failed;

  PatrolPhotoEntity copyWith({
    String? id,
    String? patrolId,
    String? localFilePath,
    bool? localFileDeleted,
    String? fileName,
    int? fileSizeBytes,
    String? fileSha256,
    String? remoteStoragePath,
    bool clearRemoteStoragePath = false,
    double? latitude,
    double? longitude,
    double? altitude,
    bool clearAltitude = false,
    DateTime? capturedAt,
    String? watermarkText,
    bool? exifWritten,
    String? note,
    bool clearNote = false,
    PhotoItemSyncStatus? syncStatus,
    String? lastSyncError,
    bool clearLastSyncError = false,
    DateTime? syncedAt,
    bool clearSyncedAt = false,
    DateTime? createdAt,
  }) {
    return PatrolPhotoEntity(
      id: id ?? this.id,
      patrolId: patrolId ?? this.patrolId,
      localFilePath: localFilePath ?? this.localFilePath,
      localFileDeleted: localFileDeleted ?? this.localFileDeleted,
      fileName: fileName ?? this.fileName,
      fileSizeBytes: fileSizeBytes ?? this.fileSizeBytes,
      fileSha256: fileSha256 ?? this.fileSha256,
      remoteStoragePath: clearRemoteStoragePath
          ? null
          : (remoteStoragePath ?? this.remoteStoragePath),
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      altitude: clearAltitude ? null : (altitude ?? this.altitude),
      capturedAt: capturedAt ?? this.capturedAt,
      watermarkText: watermarkText ?? this.watermarkText,
      exifWritten: exifWritten ?? this.exifWritten,
      note: clearNote ? null : (note ?? this.note),
      syncStatus: syncStatus ?? this.syncStatus,
      lastSyncError: clearLastSyncError
          ? null
          : (lastSyncError ?? this.lastSyncError),
      syncedAt: clearSyncedAt ? null : (syncedAt ?? this.syncedAt),
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
