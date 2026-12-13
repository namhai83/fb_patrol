// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'supabase_client_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Trả về [SupabaseClient] nếu Supabase đã được cấu hình và khởi tạo thành công;
/// trả về `null` một cách an toàn khi ngoại tuyến, ở chế độ Direct Server hoặc trong unit test.

@ProviderFor(supabaseClient)
final supabaseClientProvider = SupabaseClientProvider._();

/// Trả về [SupabaseClient] nếu Supabase đã được cấu hình và khởi tạo thành công;
/// trả về `null` một cách an toàn khi ngoại tuyến, ở chế độ Direct Server hoặc trong unit test.

final class SupabaseClientProvider
    extends
        $FunctionalProvider<SupabaseClient?, SupabaseClient?, SupabaseClient?>
    with $Provider<SupabaseClient?> {
  /// Trả về [SupabaseClient] nếu Supabase đã được cấu hình và khởi tạo thành công;
  /// trả về `null` một cách an toàn khi ngoại tuyến, ở chế độ Direct Server hoặc trong unit test.
  SupabaseClientProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'supabaseClientProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$supabaseClientHash();

  @$internal
  @override
  $ProviderElement<SupabaseClient?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  SupabaseClient? create(Ref ref) {
    return supabaseClient(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SupabaseClient? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SupabaseClient?>(value),
    );
  }
}

String _$supabaseClientHash() => r'd8af01126f8130dd35d4db5c4a47a3e44bd42024';
