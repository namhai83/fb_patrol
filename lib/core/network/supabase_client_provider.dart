import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/sync_config_provider.dart';

part 'supabase_client_provider.g.dart';

/// Trả về [SupabaseClient] nếu Supabase đã được cấu hình và khởi tạo thành công;
/// trả về `null` một cách an toàn khi ngoại tuyến, ở chế độ Direct Server hoặc trong unit test.
@Riverpod(keepAlive: true)
SupabaseClient? supabaseClient(Ref ref) {
  final bool isConfigured = ref.watch(appEnvProvider).isSupabaseConfigured;
  if (!isConfigured) {
    return null;
  }

  try {
    final Supabase instance = Supabase.instance;
    return instance.isInitialized ? instance.client : null;
  } on AssertionError {
    return null;
  } catch (_) {
    return null;
  }
}
