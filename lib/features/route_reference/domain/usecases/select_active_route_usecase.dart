import '../entities/reference_route_entity.dart';
import '../repositories/i_route_reference_repository.dart';

/// Use case chọn tuyến cáp tham chiếu đang hoạt động (hoặc bỏ chọn khi `routeId == null`).
class SelectActiveRouteUseCase {
  const SelectActiveRouteUseCase(this._repository);

  final IRouteReferenceRepository _repository;

  Future<ReferenceRouteEntity?> call(String? routeId) async {
    if (routeId == null || routeId.trim().isEmpty) {
      return null;
    }
    return _repository.getRouteById(routeId);
  }
}
