import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dio_cache_interceptor/dio_cache_interceptor.dart';
import 'package:fiber_patrol/core/constants/tracking_defaults.dart';
import 'package:fiber_patrol/features/map/data/offline_tile_provider.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_cache_file_store/http_cache_file_store.dart';
import 'package:path/path.dart' as p;

class _FakeTileHttpAdapter implements HttpClientAdapter {
  _FakeTileHttpAdapter({required this.failAllRequests});

  final bool failAllRequests;
  int requestCount = 0;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requestCount++;
    if (failAllRequests) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'Mạng ngoại tuyến giả lập',
      );
    }
    return ResponseBody.fromBytes(
      TileProvider.transparentImage,
      200,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>['image/png'],
        'cache-control': <String>['public, max-age=86400'],
      },
    );
  }
}

Future<void> _resolveImage(ImageProvider<Object> provider) async {
  final Completer<void> completer = Completer<void>();
  final ImageStream stream = provider.resolve(ImageConfiguration.empty);
  late final ImageStreamListener listener;
  listener = ImageStreamListener(
    (ImageInfo info, bool synchronousCall) {
      info.dispose();
      stream.removeListener(listener);
      if (!completer.isCompleted) {
        completer.complete();
      }
    },
    onError: (Object error, StackTrace? stackTrace) {
      stream.removeListener(listener);
      if (!completer.isCompleted) {
        completer.completeError(error, stackTrace);
      }
    },
  );
  stream.addListener(listener);
  return completer.future;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const TileCoordinates coords = TileCoordinates(6500, 3600, 13);

  test('phục vụ tile từ MemCacheStore khi ngoại tuyến (0 gọi mạng thất bại)', () async {
    final MemCacheStore store = MemCacheStore();
    final _FakeTileHttpAdapter onlineAdapter =
        _FakeTileHttpAdapter(failAllRequests: false);
    final Dio onlineDio = Dio()..httpClientAdapter = onlineAdapter;

    final OfflineTileProvider onlineProvider = OfflineTileProvider(
      store: store,
      dio: onlineDio,
    );
    final TileLayer options = TileLayer(
      urlTemplate: TrackingDefaults.defaultMapTileUrl,
      tileProvider: onlineProvider,
    );

    // Nạp tile vào cache lần 1
    await _resolveImage(
      onlineProvider.getImageWithCancelLoadingSupport(
        coords,
        options,
        Completer<void>().future,
      ),
    );
    expect(onlineAdapter.requestCount, 1);

    // Chuyển sang môi trường ngoại tuyến hoàn toàn với cùng MemCacheStore
    final _FakeTileHttpAdapter offlineAdapter =
        _FakeTileHttpAdapter(failAllRequests: true);
    final Dio offlineDio = Dio()..httpClientAdapter = offlineAdapter;
    final OfflineTileProvider offlineProvider = OfflineTileProvider(
      store: store,
      dio: offlineDio,
    );

    await _resolveImage(
      offlineProvider.getImageWithCancelLoadingSupport(
        coords,
        options,
        Completer<void>().future,
      ),
    );
    expect(offlineAdapter.requestCount, 0);

    // dispose() không đóng shared CacheStore
    offlineProvider.dispose();
    final String cacheKey = CacheOptions.defaultCacheKeyBuilder(
      url: Uri.parse('https://tile.openstreetmap.org/13/6500/3600.png'),
    );
    expect(await store.exists(cacheKey), isTrue);
    await store.close();
  });

  test('FileCacheStore lưu tile bền vững trên đĩa qua phiên OfflineTileProvider mới', () async {
    final Directory tempDir = await Directory.systemTemp.createTemp(
      'fiber_patrol_tile_cache_',
    );
    addTearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    final FileCacheStore store1 = FileCacheStore(p.join(tempDir.path, 'tiles'));
    final Dio onlineDio = Dio()
      ..httpClientAdapter = _FakeTileHttpAdapter(failAllRequests: false);
    final OfflineTileProvider provider1 = OfflineTileProvider(
      store: store1,
      dio: onlineDio,
    );
    final TileLayer options = TileLayer(
      urlTemplate: TrackingDefaults.defaultMapTileUrl,
      tileProvider: provider1,
    );

    await _resolveImage(
      provider1.getImageWithCancelLoadingSupport(
        coords,
        options,
        Completer<void>().future,
      ),
    );
    provider1.dispose();

    // Tạo instance FileCacheStore & OfflineTileProvider mới hoàn toàn nhưng ngoại tuyến
    final FileCacheStore store2 = FileCacheStore(p.join(tempDir.path, 'tiles'));
    final _FakeTileHttpAdapter offlineAdapter =
        _FakeTileHttpAdapter(failAllRequests: true);
    final Dio offlineDio = Dio()..httpClientAdapter = offlineAdapter;
    final OfflineTileProvider provider2 = OfflineTileProvider(
      store: store2,
      dio: offlineDio,
    );

    await _resolveImage(
      provider2.getImageWithCancelLoadingSupport(
        coords,
        options,
        Completer<void>().future,
      ),
    );
    expect(offlineAdapter.requestCount, 0);
  });

  test('cache miss ngoại tuyến báo lỗi qua ImageStreamListener.onError mà không throw đồng bộ', () async {
    final OfflineTileProvider provider = OfflineTileProvider.forTesting(
      dio: Dio()..httpClientAdapter = _FakeTileHttpAdapter(failAllRequests: true),
    );
    final TileLayer options = TileLayer(
      urlTemplate: TrackingDefaults.defaultMapTileUrl,
      tileProvider: provider,
    );

    final ImageProvider<Object> imgProvider =
        provider.getImageWithCancelLoadingSupport(
      coords,
      options,
      Completer<void>().future,
    );

    await expectLater(_resolveImage(imgProvider), throwsA(anything));
  });

  test('urlTemplate rỗng hoặc placeholder lạ rơi về template mặc định an toàn', () {
    final OfflineTileProvider provider = OfflineTileProvider.forTesting();

    final TileLayer emptyTemplateOptions = TileLayer(
      urlTemplate: '   ',
      tileProvider: provider,
    );
    expect(
      provider.getTileUrl(coords, emptyTemplateOptions),
      'https://tile.openstreetmap.org/13/6500/3600.png',
    );

    final TileLayer badPlaceholderOptions = TileLayer(
      urlTemplate: 'https://example.com/{unknown}/{z}/{x}/{y}.png',
      tileProvider: provider,
    );
    expect(
      provider.getTileUrl(coords, badPlaceholderOptions),
      'https://tile.openstreetmap.org/13/6500/3600.png',
    );
  });

  test('LazyTileCacheStore fallback về MemCacheStore khi directoryPathProvider lỗi', () async {
    final LazyTileCacheStore store = LazyTileCacheStore(
      directoryPathProvider: () async {
        throw StateError('No platform directory in unit test');
      },
    );

    final CacheResponse sample = CacheResponse(
      cacheControl: CacheControl(),
      content: TileProvider.transparentImage,
      date: null,
      eTag: null,
      expires: null,
      headers: null,
      key: 'tile_k1',
      lastModified: null,
      maxStale: null,
      priority: CachePriority.normal,
      requestDate: DateTime.utc(2026, 12, 1),
      responseDate: DateTime.utc(2026, 12, 1),
      url: 'https://tile.openstreetmap.org/13/6500/3600.png',
      statusCode: 200,
    );

    await store.set(sample);
    expect(await store.exists('tile_k1'), isTrue);
    expect((await store.get('tile_k1'))?.key, 'tile_k1');
    await store.close();
  });
}
