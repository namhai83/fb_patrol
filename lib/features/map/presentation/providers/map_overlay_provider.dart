import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio_cache_interceptor/dio_cache_interceptor.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../../core/config/sync_config_provider.dart';
import '../../../../core/constants/tracking_defaults.dart';
import '../../data/offline_tile_provider.dart';
import '../../domain/entities/map_viewport_state.dart';

final Provider<CacheStore> mapTileCacheStoreProvider = Provider<CacheStore>(
  (Ref ref) {
    final LazyTileCacheStore store = LazyTileCacheStore(
      directoryPathProvider: () async {
        final Directory cacheDir = await getApplicationCacheDirectory();
        return p.join(cacheDir.path, 'map_tiles');
      },
    );
    ref.onDispose(() {
      unawaited(store.close());
    });
    return store;
  },
);

final Provider<Dio> mapTileDioProvider = Provider<Dio>((Ref ref) {
  final Dio dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 5),
      receiveTimeout: const Duration(seconds: 10),
    ),
  );
  ref.onDispose(dio.close);
  return dio;
});

final Provider<TileProvider> offlineTileProviderProvider =
    Provider<TileProvider>((Ref ref) {
  final CacheStore store = ref.watch(mapTileCacheStoreProvider);
  final Dio dio = ref.watch(mapTileDioProvider);
  return OfflineTileProvider(store: store, dio: dio);
});

final Provider<String> effectiveMapTileUrlTemplateProvider = Provider<String>(
  (Ref ref) {
    final String configured = ref.watch(
      syncConfigProvider.select(
        (SyncConfigState s) => s.mapTileUrlTemplate,
      ),
    );
    final String trimmed = configured.trim();
    return trimmed.isEmpty ? TrackingDefaults.defaultMapTileUrl : trimmed;
  },
);

class MapViewportController extends Notifier<MapViewportState> {
  @override
  MapViewportState build() => const MapViewportState();

  void updateCamera({
    required double centerLat,
    required double centerLng,
    required double zoom,
  }) {
    state = state.copyWith(
      centerLat: centerLat,
      centerLng: centerLng,
      zoom: zoom,
    );
  }

  void toggleLegend() {
    state = state.copyWith(showLegend: !state.showLegend);
  }

  void setShowLegend(bool show) {
    state = state.copyWith(showLegend: show);
  }

  void setFollowCurrentLocation(bool follow) {
    state = state.copyWith(followCurrentLocation: follow);
  }

  void selectWaypoint(String? waypointId) {
    state = state.copyWith(
      selectedWaypointId: waypointId,
      clearSelectedWaypoint: waypointId == null,
      clearSelectedPhotoPin: true,
    );
  }

  void selectPhotoPin(String? photoPinId) {
    state = state.copyWith(
      selectedPhotoPinId: photoPinId,
      clearSelectedPhotoPin: photoPinId == null,
      clearSelectedWaypoint: true,
    );
  }

  void clearSelection() {
    state = state.copyWith(
      clearSelectedWaypoint: true,
      clearSelectedPhotoPin: true,
    );
  }
}

final NotifierProvider<MapViewportController, MapViewportState>
    mapViewportControllerProvider =
    NotifierProvider<MapViewportController, MapViewportState>(
  MapViewportController.new,
);
