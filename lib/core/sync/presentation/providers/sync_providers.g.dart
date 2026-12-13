// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sync_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(syncPayloadMapper)
final syncPayloadMapperProvider = SyncPayloadMapperProvider._();

final class SyncPayloadMapperProvider
    extends
        $FunctionalProvider<
          SyncPayloadMapper,
          SyncPayloadMapper,
          SyncPayloadMapper
        >
    with $Provider<SyncPayloadMapper> {
  SyncPayloadMapperProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'syncPayloadMapperProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$syncPayloadMapperHash();

  @$internal
  @override
  $ProviderElement<SyncPayloadMapper> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  SyncPayloadMapper create(Ref ref) {
    return syncPayloadMapper(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SyncPayloadMapper value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SyncPayloadMapper>(value),
    );
  }
}

String _$syncPayloadMapperHash() => r'93f8ad3b57d39865b49332403d0b96674105986e';

@ProviderFor(syncRepository)
final syncRepositoryProvider = SyncRepositoryProvider._();

final class SyncRepositoryProvider
    extends
        $FunctionalProvider<ISyncRepository, ISyncRepository, ISyncRepository>
    with $Provider<ISyncRepository> {
  SyncRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'syncRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$syncRepositoryHash();

  @$internal
  @override
  $ProviderElement<ISyncRepository> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  ISyncRepository create(Ref ref) {
    return syncRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ISyncRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ISyncRepository>(value),
    );
  }
}

String _$syncRepositoryHash() => r'd03653b3471b7c75f708cc8bc1e853cb40642f34';

/// Sự kiện báo cho Auth UI biết phiên token đã hết hạn khi đồng bộ 401.

@ProviderFor(SyncAuthExpiredSignal)
final syncAuthExpiredSignalProvider = SyncAuthExpiredSignalProvider._();

/// Sự kiện báo cho Auth UI biết phiên token đã hết hạn khi đồng bộ 401.
final class SyncAuthExpiredSignalProvider
    extends $NotifierProvider<SyncAuthExpiredSignal, int> {
  /// Sự kiện báo cho Auth UI biết phiên token đã hết hạn khi đồng bộ 401.
  SyncAuthExpiredSignalProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'syncAuthExpiredSignalProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$syncAuthExpiredSignalHash();

  @$internal
  @override
  SyncAuthExpiredSignal create() => SyncAuthExpiredSignal();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(int value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<int>(value),
    );
  }
}

String _$syncAuthExpiredSignalHash() =>
    r'94220623c9a562d207d68d98b589cc632942c287';

/// Sự kiện báo cho Auth UI biết phiên token đã hết hạn khi đồng bộ 401.

abstract class _$SyncAuthExpiredSignal extends $Notifier<int> {
  int build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<int, int>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<int, int>,
              int,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

@ProviderFor(syncCoordinator)
final syncCoordinatorProvider = SyncCoordinatorProvider._();

final class SyncCoordinatorProvider
    extends
        $FunctionalProvider<SyncCoordinator, SyncCoordinator, SyncCoordinator>
    with $Provider<SyncCoordinator> {
  SyncCoordinatorProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'syncCoordinatorProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$syncCoordinatorHash();

  @$internal
  @override
  $ProviderElement<SyncCoordinator> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  SyncCoordinator create(Ref ref) {
    return syncCoordinator(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SyncCoordinator value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SyncCoordinator>(value),
    );
  }
}

String _$syncCoordinatorHash() => r'65a8b4f5f4235634522eaac0af97150ce5077266';
