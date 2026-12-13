/// Chế độ Adapter đồng bộ dữ liệu lên máy chủ (Pure Dart).
enum SyncAdapterMode {
  supabaseStaging('supabase_staging'),
  directServer('direct_server');

  const SyncAdapterMode(this.storageValue);

  final String storageValue;

  static SyncAdapterMode fromStorageValue(String value) {
    return switch (value) {
      'direct_server' => SyncAdapterMode.directServer,
      _ => SyncAdapterMode.supabaseStaging,
    };
  }
}

/// Chế độ đồng bộ ảnh hiện trường (Pure Dart).
enum PhotoSyncMode {
  auto('auto'),
  manual('manual');

  const PhotoSyncMode(this.storageValue);

  final String storageValue;

  static PhotoSyncMode fromStorageValue(String value) {
    return switch (value) {
      'manual' => PhotoSyncMode.manual,
      _ => PhotoSyncMode.auto,
    };
  }
}
