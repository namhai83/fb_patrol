// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'auth_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(AuthController)
final authControllerProvider = AuthControllerProvider._();

final class AuthControllerProvider
    extends $NotifierProvider<AuthController, AuthViewState> {
  AuthControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'authControllerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$authControllerHash();

  @$internal
  @override
  AuthController create() => AuthController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AuthViewState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AuthViewState>(value),
    );
  }
}

String _$authControllerHash() => r'94e56670a572038c671f25fc5e450c8a35e66f89';

abstract class _$AuthController extends $Notifier<AuthViewState> {
  AuthViewState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AuthViewState, AuthViewState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AuthViewState, AuthViewState>,
              AuthViewState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

@ProviderFor(authRouterListenable)
final authRouterListenableProvider = AuthRouterListenableProvider._();

final class AuthRouterListenableProvider
    extends
        $FunctionalProvider<
          AuthRouterListenable,
          AuthRouterListenable,
          AuthRouterListenable
        >
    with $Provider<AuthRouterListenable> {
  AuthRouterListenableProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'authRouterListenableProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$authRouterListenableHash();

  @$internal
  @override
  $ProviderElement<AuthRouterListenable> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AuthRouterListenable create(Ref ref) {
    return authRouterListenable(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AuthRouterListenable value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AuthRouterListenable>(value),
    );
  }
}

String _$authRouterListenableHash() =>
    r'6f66a2200f2e775c53a4adad23f289576df4ac1a';
