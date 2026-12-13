// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'dio_client_factory.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(directServerDio)
final directServerDioProvider = DirectServerDioFamily._();

final class DirectServerDioProvider extends $FunctionalProvider<Dio, Dio, Dio>
    with $Provider<Dio> {
  DirectServerDioProvider._({
    required DirectServerDioFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'directServerDioProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$directServerDioHash();

  @override
  String toString() {
    return r'directServerDioProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<Dio> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  Dio create(Ref ref) {
    final argument = this.argument as String;
    return directServerDio(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Dio value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Dio>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is DirectServerDioProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$directServerDioHash() => r'dd51ab6fd873c7d4ba1120d98c8baf4879f6409b';

final class DirectServerDioFamily extends $Family
    with $FunctionalFamilyOverride<Dio, String> {
  DirectServerDioFamily._()
    : super(
        retry: null,
        name: r'directServerDioProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  DirectServerDioProvider call(String baseUrl) =>
      DirectServerDioProvider._(argument: baseUrl, from: this);

  @override
  String toString() => r'directServerDioProvider';
}
