import '../../../../core/constants/app_strings_vi.dart';
import '../entities/technician_entity.dart';
import '../repositories/i_auth_repository.dart';

class LoginUseCase {
  LoginUseCase(this._repository);

  final IAuthRepository _repository;

  static final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  Future<TechnicianEntity> call({
    required String email,
    required String password,
  }) async {
    final String normalizedEmail = email.trim();
    if (normalizedEmail.isEmpty) {
      throw const AuthExceptionDomain(
        messageVi: AppStringsVi.emailRequiredError,
      );
    }
    if (!_emailRegex.hasMatch(normalizedEmail)) {
      throw const AuthExceptionDomain(
        messageVi: AppStringsVi.emailInvalidError,
      );
    }
    if (password.isEmpty) {
      throw const AuthExceptionDomain(
        messageVi: AppStringsVi.passwordRequiredError,
      );
    }

    return _repository.login(
      email: normalizedEmail,
      password: password,
    );
  }
}
