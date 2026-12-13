import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_strings_vi.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/database/connection/database_connection.dart';
import '../../data/parsers/route_parser_factory.dart';
import '../../data/repositories/route_reference_repository_impl.dart';
import '../../domain/entities/reference_route_entity.dart';
import '../../domain/entities/reference_waypoint_entity.dart';
import '../../domain/entities/route_parse_exception.dart';
import '../../domain/repositories/i_route_reference_repository.dart';
import '../../domain/services/i_route_file_parser.dart';
import '../../domain/usecases/delete_reference_route_usecase.dart';
import '../../domain/usecases/import_route_file_usecase.dart';
import '../../domain/usecases/select_active_route_usecase.dart';

final Provider<IRouteFileParser> routeParserFactoryProvider =
    Provider<IRouteFileParser>((Ref ref) => const RouteParserFactory());

final Provider<IRouteReferenceRepository> routeReferenceRepositoryProvider =
    Provider<IRouteReferenceRepository>((Ref ref) {
  final AppDatabase db = ref.watch(appDatabaseProvider);
  final IRouteFileParser parser = ref.watch(routeParserFactoryProvider);
  return RouteReferenceRepositoryImpl(
    dao: db.referenceRouteDao,
    parser: parser,
  );
});

final StreamProvider<List<ReferenceRouteEntity>> referenceRoutesListProvider =
    StreamProvider<List<ReferenceRouteEntity>>((Ref ref) {
  return ref.watch(routeReferenceRepositoryProvider).watchAllRoutes();
});

final routeWaypointsProvider =
    StreamProvider.autoDispose.family<List<ReferenceWaypointEntity>, String>(
  (Ref ref, String routeId) {
    return ref
        .watch(routeReferenceRepositoryProvider)
        .watchWaypointsForRoute(routeId);
  },
);

class ActiveReferenceRouteIdNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String? routeId) => state = routeId;

  void clear() => state = null;
}

final NotifierProvider<ActiveReferenceRouteIdNotifier, String?>
    activeReferenceRouteIdProvider =
    NotifierProvider<ActiveReferenceRouteIdNotifier, String?>(
  ActiveReferenceRouteIdNotifier.new,
);

final Provider<ReferenceRouteEntity?> activeReferenceRouteProvider =
    Provider<ReferenceRouteEntity?>((Ref ref) {
  final String? activeId = ref.watch(activeReferenceRouteIdProvider);
  if (activeId == null) return null;
  final List<ReferenceRouteEntity>? routes =
      ref.watch(referenceRoutesListProvider).value;
  if (routes == null) return null;
  for (final ReferenceRouteEntity route in routes) {
    if (route.id == activeId) return route;
  }
  return null;
});

final Provider<List<ReferenceWaypointEntity>> activeReferenceWaypointsProvider =
    Provider<List<ReferenceWaypointEntity>>((Ref ref) {
  final ReferenceRouteEntity? activeRoute =
      ref.watch(activeReferenceRouteProvider);
  if (activeRoute == null) return const <ReferenceWaypointEntity>[];
  return ref.watch(routeWaypointsProvider(activeRoute.id)).value ??
      const <ReferenceWaypointEntity>[];
});

class RouteImportState {
  const RouteImportState({
    this.isImporting = false,
    this.errorMessageVi,
    this.lastImportedRoute,
  });

  final bool isImporting;
  final String? errorMessageVi;
  final ReferenceRouteEntity? lastImportedRoute;

  RouteImportState copyWith({
    bool? isImporting,
    String? errorMessageVi,
    bool clearError = false,
    ReferenceRouteEntity? lastImportedRoute,
    bool clearLastImportedRoute = false,
  }) {
    return RouteImportState(
      isImporting: isImporting ?? this.isImporting,
      errorMessageVi: clearError ? null : (errorMessageVi ?? this.errorMessageVi),
      lastImportedRoute: clearLastImportedRoute
          ? null
          : (lastImportedRoute ?? this.lastImportedRoute),
    );
  }
}

class RouteImportController extends Notifier<RouteImportState> {
  @override
  RouteImportState build() => const RouteImportState();

  Future<ReferenceRouteEntity?> importFromFilePath(String filePath) {
    return _runImport(
      () => ImportRouteFileUseCase(ref.read(routeReferenceRepositoryProvider))
          .fromFilePath(filePath),
    );
  }

  Future<ReferenceRouteEntity?> importFromBytes({
    required String fileName,
    required List<int> bytes,
  }) {
    return _runImport(
      () => ImportRouteFileUseCase(ref.read(routeReferenceRepositoryProvider))
          .fromBytes(fileName: fileName, bytes: bytes),
    );
  }

  Future<ReferenceRouteEntity?> importFromContent({
    required String fileName,
    required String content,
  }) {
    return _runImport(
      () => ImportRouteFileUseCase(ref.read(routeReferenceRepositoryProvider))
          .fromContent(fileName: fileName, content: content),
    );
  }

  Future<void> selectActiveRoute(String? routeId) async {
    final ReferenceRouteEntity? selected = await SelectActiveRouteUseCase(
      ref.read(routeReferenceRepositoryProvider),
    )(routeId);
    if (!ref.mounted) return;
    ref.read(activeReferenceRouteIdProvider.notifier).select(selected?.id);
  }

  Future<void> deleteRoute(String routeId) async {
    await DeleteReferenceRouteUseCase(
      ref.read(routeReferenceRepositoryProvider),
    )(routeId);
    if (!ref.mounted) return;
    final String? activeId = ref.read(activeReferenceRouteIdProvider);
    if (activeId == routeId) {
      ref.read(activeReferenceRouteIdProvider.notifier).clear();
    }
    if (state.lastImportedRoute?.id == routeId) {
      state = state.copyWith(clearLastImportedRoute: true);
    }
  }

  void clearError() {
    if (state.errorMessageVi != null) {
      state = state.copyWith(clearError: true);
    }
  }

  Future<ReferenceRouteEntity?> _runImport(
    Future<ReferenceRouteEntity> Function() action,
  ) async {
    state = state.copyWith(isImporting: true, clearError: true);
    try {
      final ReferenceRouteEntity imported = await action();
      if (!ref.mounted) return null;
      ref.read(activeReferenceRouteIdProvider.notifier).select(imported.id);
      state = state.copyWith(
        isImporting: false,
        lastImportedRoute: imported,
        clearError: true,
      );
      return imported;
    } on RouteParseException catch (e) {
      if (!ref.mounted) return null;
      state = state.copyWith(
        isImporting: false,
        errorMessageVi: e.messageVi,
      );
      return null;
    } catch (_) {
      if (!ref.mounted) return null;
      state = state.copyWith(
        isImporting: false,
        errorMessageVi: AppStringsVi.routeParseError,
      );
      return null;
    }
  }
}

final NotifierProvider<RouteImportController, RouteImportState>
    routeImportControllerProvider =
    NotifierProvider<RouteImportController, RouteImportState>(
  RouteImportController.new,
);
