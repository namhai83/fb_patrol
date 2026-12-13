import '../entities/technician_entity.dart';
import '../repositories/i_auth_repository.dart';

class RestoreOfflineSessionUseCase {
  RestoreOfflineSessionUseCase(this._repository);

  final IAuthRepository _repository;

  /// Khôi phục phiên đăng nhập từ SQLite cục bộ ngay cả khi mất sóng
  /// hoặc khi `token_expires_at` đã quá hạn.
  Future<TechnicianEntity?> call() {
    return _repository.restoreOfflineSession();
  }
}
