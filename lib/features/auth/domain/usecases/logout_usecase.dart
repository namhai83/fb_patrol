import '../../../../core/constants/app_strings_vi.dart';
import '../entities/technician_entity.dart';
import '../repositories/i_auth_repository.dart';

class LogoutUseCase {
  LogoutUseCase(this._repository);

  final IAuthRepository _repository;

  Future<void> call({bool force = false}) async {
    if (!force) {
      final bool hasUnsynced = await _repository.hasUnsyncedData();
      if (hasUnsynced) {
        throw const AuthExceptionDomain(
          messageVi: AppStringsVi.switchAccountBlockedWarning,
          isLogoutBlockedPendingData: true,
        );
      }
    }
    await _repository.logout(force: force);
  }
}
