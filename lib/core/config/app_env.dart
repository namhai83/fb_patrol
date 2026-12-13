import 'dart:convert';

import 'package:flutter/services.dart';

import '../constants/tracking_defaults.dart';

/// Cấu hình môi trường khởi tạo cho FiberPatrol.
///
/// Ưu tiên đọc giá trị từ `--dart-define` (biên dịch), sau đó fallback về
/// `assets/config/default_env.json` (không chứa secret thật) và `TrackingDefaults`.
class AppEnv {
  const AppEnv({
    required this.appEnv,
    required this.defaultSyncAdapter,
    required this.supabaseUrl,
    required this.supabaseAnonKey,
    required this.directServerBaseUrl,
    required this.mapTileUrlTemplate,
  });

  static const String _defineAppEnv = String.fromEnvironment('APP_ENV');
  static const String _defineDefaultSyncAdapter =
      String.fromEnvironment('DEFAULT_SYNC_ADAPTER');
  static const String _defineSupabaseUrl =
      String.fromEnvironment('SUPABASE_URL');
  static const String _defineSupabaseAnonKey =
      String.fromEnvironment('SUPABASE_ANON_KEY');
  static const String _defineDirectServerBaseUrl =
      String.fromEnvironment('DIRECT_SERVER_BASE_URL');
  static const String _defineMapTileUrlTemplate =
      String.fromEnvironment('MAP_TILE_URL_TEMPLATE');
  static const String _defineDefaultTileUrl =
      String.fromEnvironment('DEFAULT_TILE_URL');

  final String appEnv;
  final String defaultSyncAdapter;
  final String supabaseUrl;
  final String supabaseAnonKey;
  final String directServerBaseUrl;
  final String mapTileUrlTemplate;

  /// Chỉ khởi tạo Supabase SDK khi đã cấu hình đủ URL và Anon Key hợp lệ.
  bool get isSupabaseConfigured =>
      supabaseUrl.trim().isNotEmpty && supabaseAnonKey.trim().isNotEmpty;

  /// Nạp cấu hình từ `--dart-define` kết hợp fallback `assets/config/default_env.json`.
  static Future<AppEnv> load({
    AssetBundle? bundle,
    String assetPath = 'assets/config/default_env.json',
  }) async {
    Map<String, dynamic> jsonDefaults = <String, dynamic>{};
    try {
      final AssetBundle effectiveBundle = bundle ?? rootBundle;
      final String raw = await effectiveBundle.loadString(assetPath);
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        jsonDefaults = decoded;
      }
    } catch (_) {
      // Bỏ qua nếu asset chưa sẵn sàng trong một số ngữ cảnh unit test thuần.
    }

    String resolveValue(
      String defineValue,
      List<String> jsonKeys,
      String fallback,
    ) {
      if (defineValue.trim().isNotEmpty) {
        return defineValue.trim();
      }
      for (final String key in jsonKeys) {
        final Object? rawVal = jsonDefaults[key];
        if (rawVal is String && rawVal.trim().isNotEmpty) {
          return rawVal.trim();
        }
      }
      return fallback;
    }

    final String tileDefine = _defineMapTileUrlTemplate.trim().isNotEmpty
        ? _defineMapTileUrlTemplate
        : _defineDefaultTileUrl;

    return AppEnv(
      appEnv: resolveValue(_defineAppEnv, const <String>['APP_ENV'], 'staging'),
      defaultSyncAdapter: resolveValue(
        _defineDefaultSyncAdapter,
        const <String>['DEFAULT_SYNC_ADAPTER'],
        'supabase_staging',
      ),
      supabaseUrl: resolveValue(
        _defineSupabaseUrl,
        const <String>['SUPABASE_URL'],
        '',
      ),
      supabaseAnonKey: resolveValue(
        _defineSupabaseAnonKey,
        const <String>['SUPABASE_ANON_KEY'],
        '',
      ),
      directServerBaseUrl: resolveValue(
        _defineDirectServerBaseUrl,
        const <String>['DIRECT_SERVER_BASE_URL'],
        TrackingDefaults.defaultDirectServerBaseUrl,
      ),
      mapTileUrlTemplate: resolveValue(
        tileDefine,
        const <String>['MAP_TILE_URL_TEMPLATE', 'DEFAULT_TILE_URL'],
        TrackingDefaults.defaultMapTileUrl,
      ),
    );
  }

  /// Tạo cấu hình mặc định đồng bộ trong bộ nhớ (hữu ích cho test/khởi tạo nhanh).
  factory AppEnv.defaults() => const AppEnv(
        appEnv: 'staging',
        defaultSyncAdapter: 'supabase_staging',
        supabaseUrl: '',
        supabaseAnonKey: '',
        directServerBaseUrl: TrackingDefaults.defaultDirectServerBaseUrl,
        mapTileUrlTemplate: TrackingDefaults.defaultMapTileUrl,
      );
}
