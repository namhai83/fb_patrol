import '../entities/reference_route_entity.dart';
import '../repositories/i_route_reference_repository.dart';

/// Use case nạp tệp tuyến cáp tham chiếu từ đường dẫn, bytes hoặc nội dung văn bản.
class ImportRouteFileUseCase {
  const ImportRouteFileUseCase(this._repository);

  final IRouteReferenceRepository _repository;

  Future<ReferenceRouteEntity> fromFilePath(String filePath) {
    return _repository.importRouteFile(filePath);
  }

  Future<ReferenceRouteEntity> fromBytes({
    required String fileName,
    required List<int> bytes,
  }) {
    return _repository.importRouteBytes(fileName: fileName, bytes: bytes);
  }

  Future<ReferenceRouteEntity> fromContent({
    required String fileName,
    required String content,
  }) {
    return _repository.importRouteContent(fileName: fileName, content: content);
  }
}
