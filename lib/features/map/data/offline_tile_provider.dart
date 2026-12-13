import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio_cache_interceptor/dio_cache_interceptor.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_cache/flutter_map_cache.dart';
import 'package:http_cache_file_store/http_cache_file_store.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/constants/tracking_defaults.dart';

/// Kho đệm tile khởi tạo lười trên đĩa (`FileCacheStore`) kèm fallback `MemCacheStore`.
class LazyTileCacheStore extends CacheStore {
  LazyTileCacheStore({
    required Future<String> Function() directoryPathProvider,
    CacheStore? fallbackStore,
  }) : this._(
          directoryPathProvider,
          fallbackStore,
        );

  LazyTileCacheStore._(
    this._directoryPathProvider,
    this._fallbackStore,
  );

  final Future<String> Function() _directoryPathProvider;
  final CacheStore? _fallbackStore;

  Future<CacheStore>? _resolvedStoreFuture;

  Future<CacheStore> _resolveStore() {
    return _resolvedStoreFuture ??= _initStore();
  }

  Future<CacheStore> _initStore() async {
    try {
      final String dirPath = await _directoryPathProvider();
      final Directory dir = Directory(dirPath);
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      return FileCacheStore(dir.path);
    } catch (_) {
      return _fallbackStore ?? MemCacheStore();
    }
  }

  @override
  Future<void> clean({
    CachePriority priorityOrBelow = CachePriority.high,
    bool staleOnly = false,
  }) async {
    final CacheStore store = await _resolveStore();
    await store.clean(priorityOrBelow: priorityOrBelow, staleOnly: staleOnly);
  }

  @override
  Future<void> close() async {
    if (_resolvedStoreFuture == null) return;
    final CacheStore store = await _resolvedStoreFuture!;
    await store.close();
  }

  @override
  Future<void> delete(String key, {bool staleOnly = false}) async {
    final CacheStore store = await _resolveStore();
    await store.delete(key, staleOnly: staleOnly);
  }

  @override
  Future<void> deleteFromPath(
    RegExp pathPattern, {
    Map<String, String?>? queryParams,
  }) async {
    final CacheStore store = await _resolveStore();
    await store.deleteFromPath(pathPattern, queryParams: queryParams);
  }

  @override
  Future<bool> exists(String key) async {
    final CacheStore store = await _resolveStore();
    return store.exists(key);
  }

  @override
  Future<CacheResponse?> get(String key) async {
    final CacheStore store = await _resolveStore();
    return store.get(key);
  }

  @override
  Future<List<CacheResponse>> getFromPath(
    RegExp pathPattern, {
    Map<String, String?>? queryParams,
  }) async {
    final CacheStore store = await _resolveStore();
    return store.getFromPath(pathPattern, queryParams: queryParams);
  }

  @override
  Future<void> set(CacheResponse response) async {
    final CacheStore store = await _resolveStore();
    await store.set(response);
  }
}

/// TileProvider ưu tiên đọc từ cache cục bộ (`CachePolicy.forceCache`) để hiển thị
/// ổn định khi mất mạng và chịu lỗi template URL / dispose an toàn.
class OfflineTileProvider extends CachedTileProvider {
  OfflineTileProvider({
    required super.store,
    Dio? dio,
    super.cachePolicy = CachePolicy.forceCache,
    Duration maxStale = const Duration(days: 30),
    super.headers,
    this.fallbackUrlTemplate = TrackingDefaults.defaultMapTileUrl,
  }) : super(
          dio: _prepareDio(dio),
          maxStale: maxStale,
          hitCacheOnErrorCodes: const <int>[404, 500, 502, 503, 504],
          hitCacheOnNetworkFailure: true,
        );

  factory OfflineTileProvider.defaultDiskBacked({
    Dio? dio,
    Map<String, String>? headers,
    String fallbackUrlTemplate = TrackingDefaults.defaultMapTileUrl,
  }) {
    final CacheStore store = LazyTileCacheStore(
      directoryPathProvider: () async {
        final Directory cacheDir = await getApplicationCacheDirectory();
        return p.join(cacheDir.path, 'map_tiles');
      },
    );
    return OfflineTileProvider(
      store: store,
      dio: dio,
      headers: headers,
      fallbackUrlTemplate: fallbackUrlTemplate,
    );
  }

  factory OfflineTileProvider.forTesting({
    CacheStore? store,
    Dio? dio,
    Map<String, String>? headers,
    String fallbackUrlTemplate = TrackingDefaults.defaultMapTileUrl,
  }) {
    return OfflineTileProvider(
      store: store ?? MemCacheStore(),
      dio: dio,
      headers: headers,
      fallbackUrlTemplate: fallbackUrlTemplate,
    );
  }

  final String fallbackUrlTemplate;

  static Dio _prepareDio(Dio? dio) {
    final Dio target = dio ??
        Dio(
          BaseOptions(
            connectTimeout: const Duration(seconds: 5),
            receiveTimeout: const Duration(seconds: 10),
          ),
        );
    target.interceptors.removeWhere(
      (Interceptor interceptor) => interceptor is DioCacheInterceptor,
    );
    return target;
  }

  /// Tránh ném `ArgumentError` đồng bộ khi `urlTemplate` rỗng hoặc chứa placeholder lạ.
  @override
  String getTileUrl(TileCoordinates coordinates, TileLayer options) {
    if (options.wmsOptions != null) {
      return super.getTileUrl(coordinates, options);
    }

    final String rawTemplate = options.urlTemplate?.trim() ?? '';
    if (rawTemplate.isNotEmpty) {
      try {
        return super.getTileUrl(coordinates, options);
      } on ArgumentError {
        // Rơi xuống template dự phòng bên dưới nếu template cấu hình sai placeholder.
      }
    }

    if (fallbackUrlTemplate.trim().isNotEmpty) {
      try {
        final TileLayer fallbackOptions = TileLayer(
          urlTemplate: fallbackUrlTemplate,
          subdomains: options.subdomains,
          tms: options.tms,
          zoomOffset: options.zoomOffset,
          zoomReverse: options.zoomReverse,
          maxZoom: options.maxZoom,
          tileDimension: options.tileDimension,
          additionalOptions: options.additionalOptions,
          retinaMode: options.resolvedRetinaMode != RetinaMode.disabled,
          tileProvider: this,
        );
        return super.getTileUrl(coordinates, fallbackOptions);
      } on ArgumentError {
        // Rơi về URL không hợp lệ để ImageStreamListener.onError xử lý bất đồng bộ.
      }
    }

    return 'https://invalid.tile.local/${coordinates.z}/${coordinates.x}/${coordinates.y}.png';
  }

  /// Không đóng shared [CacheStore] khi `TileLayer` unmount giữa các màn hình.
  @override
  void dispose() {}
}
