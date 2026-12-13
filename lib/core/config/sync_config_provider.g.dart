// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sync_config_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Provider cung cấp [AppEnv] đã nạp từ `bootstrap()`. Có thể override tại `ProviderScope`.

@ProviderFor(appEnv)
final appEnvProvider = AppEnvProvider._();

/// Provider cung cấp [AppEnv] đã nạp từ `bootstrap()`. Có thể override tại `ProviderScope`.

final class AppEnvProvider extends $FunctionalProvider<AppEnv, AppEnv, AppEnv>
    with $Provider<AppEnv> {
  /// Provider cung cấp [AppEnv] đã nạp từ `bootstrap()`. Có thể override tại `ProviderScope`.
  AppEnvProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'appEnvProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$appEnvHash();

  @$internal
  @override
  $ProviderElement<AppEnv> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  AppEnv create(Ref ref) {
    return appEnv(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AppEnv value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AppEnv>(value),
    );
  }
}

String _$appEnvHash() => r'73a8d32ee483c9c7d92b0dcb9772e1b80cf590b4';

/// Giá trị [AppSettingsEntity] nạp đồng bộ trước `runApp` trong `bootstrap()` để
/// `syncConfigProvider` và `syncRepositoryProvider` có ngay cấu hình chuẩn khi cold start.

@ProviderFor(initialAppSettings)
final initialAppSettingsProvider = InitialAppSettingsProvider._();

/// Giá trị [AppSettingsEntity] nạp đồng bộ trước `runApp` trong `bootstrap()` để
/// `syncConfigProvider` và `syncRepositoryProvider` có ngay cấu hình chuẩn khi cold start.

final class InitialAppSettingsProvider
    extends
        $FunctionalProvider<
          AppSettingsEntity?,
          AppSettingsEntity?,
          AppSettingsEntity?
        >
    with $Provider<AppSettingsEntity?> {
  /// Giá trị [AppSettingsEntity] nạp đồng bộ trước `runApp` trong `bootstrap()` để
  /// `syncConfigProvider` và `syncRepositoryProvider` có ngay cấu hình chuẩn khi cold start.
  InitialAppSettingsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'initialAppSettingsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$initialAppSettingsHash();

  @$internal
  @override
  $ProviderElement<AppSettingsEntity?> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AppSettingsEntity? create(Ref ref) {
    return initialAppSettings(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AppSettingsEntity? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AppSettingsEntity?>(value),
    );
  }
}

String _$initialAppSettingsHash() =>
    r'6326065c514990e78a3a82de25f8425ef9c93417';

/// Luồng phản ứng đọc bảng `app_settings (id = 1)` từ SQLite.

@ProviderFor(appSettingsStream)
final appSettingsStreamProvider = AppSettingsStreamProvider._();

/// Luồng phản ứng đọc bảng `app_settings (id = 1)` từ SQLite.

final class AppSettingsStreamProvider
    extends
        $FunctionalProvider<
          AsyncValue<AppSettingsEntity>,
          AppSettingsEntity,
          Stream<AppSettingsEntity>
        >
    with
        $FutureModifier<AppSettingsEntity>,
        $StreamProvider<AppSettingsEntity> {
  /// Luồng phản ứng đọc bảng `app_settings (id = 1)` từ SQLite.
  AppSettingsStreamProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'appSettingsStreamProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$appSettingsStreamHash();

  @$internal
  @override
  $StreamProviderElement<AppSettingsEntity> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<AppSettingsEntity> create(Ref ref) {
    return appSettingsStream(ref);
  }
}

String _$appSettingsStreamHash() => r'cce18a468dbb9038598219da70a4c8ff2c9c41eb';

/// Provider cấu hình đồng bộ & tham số GPS trung tâm (`keepAlive: true`).

@ProviderFor(SyncConfig)
final syncConfigProvider = SyncConfigProvider._();

/// Provider cấu hình đồng bộ & tham số GPS trung tâm (`keepAlive: true`).
final class SyncConfigProvider
    extends $NotifierProvider<SyncConfig, SyncConfigState> {
  /// Provider cấu hình đồng bộ & tham số GPS trung tâm (`keepAlive: true`).
  SyncConfigProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'syncConfigProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$syncConfigHash();

  @$internal
  @override
  SyncConfig create() => SyncConfig();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SyncConfigState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SyncConfigState>(value),
    );
  }
}

String _$syncConfigHash() => r'e29e8a2695f5cc4599c34d1781980bc88b26e430';

/// Provider cấu hình đồng bộ & tham số GPS trung tâm (`keepAlive: true`).

abstract class _$SyncConfig extends $Notifier<SyncConfigState> {
  SyncConfigState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<SyncConfigState, SyncConfigState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<SyncConfigState, SyncConfigState>,
              SyncConfigState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
