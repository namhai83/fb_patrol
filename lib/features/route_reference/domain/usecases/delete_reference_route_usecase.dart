import '../repositories/i_route_reference_repository.dart';

/// Use case xóa tuyến cáp tham chiếu khỏi bộ nhớ đệm SQLite cục bộ.
class DeleteReferenceRouteUseCase {
  const DeleteReferenceRouteUseCase(this._repository);

  final IRouteReferenceRepository _repository;

  Future<void> call(String routeId) {
    return _repository.deleteRoute(routeId);
  }
}
