// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database_connection.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Provider SSOT cho [AppDatabase].
///
/// Trong `main.dart` được override bằng instance từ `bootstrap()`; trong unit/widget test
/// override bằng `AppDatabase.forTesting(NativeDatabase.memory())`.

@ProviderFor(appDatabase)
final appDatabaseProvider = AppDatabaseProvider._();

/// Provider SSOT cho [AppDatabase].
///
/// Trong `main.dart` được override bằng instance từ `bootstrap()`; trong unit/widget test
/// override bằng `AppDatabase.forTesting(NativeDatabase.memory())`.

final class AppDatabaseProvider
    extends $FunctionalProvider<AppDatabase, AppDatabase, AppDatabase>
    with $Provider<AppDatabase> {
  /// Provider SSOT cho [AppDatabase].
  ///
  /// Trong `main.dart` được override bằng instance từ `bootstrap()`; trong unit/widget test
  /// override bằng `AppDatabase.forTesting(NativeDatabase.memory())`.
  AppDatabaseProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'appDatabaseProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$appDatabaseHash();

  @$internal
  @override
  $ProviderElement<AppDatabase> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  AppDatabase create(Ref ref) {
    return appDatabase(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AppDatabase value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AppDatabase>(value),
    );
  }
}

String _$appDatabaseHash() => r'b8457ff91394ce918d4657b33370c2bd72e94624';
