/// Loại Adapter đồng bộ dữ liệu hiện hành (Pure Dart).
enum SyncAdapterType {
  supabaseStaging('supabase_staging'),
  directServer('direct_server');

  const SyncAdapterType(this.storageValue);

  final String storageValue;

  static SyncAdapterType fromStorageValue(String value) {
    return switch (value) {
      'direct_server' => SyncAdapterType.directServer,
      _ => SyncAdapterType.supabaseStaging,
    };
  }
}
