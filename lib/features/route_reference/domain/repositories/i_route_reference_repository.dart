import '../entities/reference_route_entity.dart';
import '../entities/reference_waypoint_entity.dart';

/// Kho lưu trữ cục bộ tuyến cáp tham chiếu (Single Source of Truth trên SQLite).
abstract interface class IRouteReferenceRepository {
  Stream<List<ReferenceRouteEntity>> watchAllRoutes();

  Future<List<ReferenceRouteEntity>> getAllRoutes();

  Future<ReferenceRouteEntity?> getRouteById(String routeId);

  Stream<ReferenceRouteEntity?> watchRouteById(String routeId);

  Stream<List<ReferenceWaypointEntity>> watchWaypointsForRoute(String routeId);

  Future<List<ReferenceWaypointEntity>> getWaypointsForRoute(String routeId);

  Future<ReferenceRouteEntity> importRouteFile(String filePath);

  Future<ReferenceRouteEntity> importRouteBytes({
    required String fileName,
    required List<int> bytes,
  });

  Future<ReferenceRouteEntity> importRouteContent({
    required String fileName,
    required String content,
  });

  Future<void> deleteRoute(String routeId);
}
