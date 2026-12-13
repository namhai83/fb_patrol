/// Thực thể định danh kỹ thuật viên ngoại tuyến (Pure Dart).
class TechnicianEntity {
  const TechnicianEntity({
    required this.technicianId,
    required this.technicianEmail,
    required this.technicianName,
    required this.authProvider,
    this.tokenExpiresAt,
    required this.lastOnlineAuthAt,
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
  });

  final String technicianId;
  final String technicianEmail;
  final String technicianName;
  final String authProvider;
  final DateTime? tokenExpiresAt;
  final DateTime lastOnlineAuthAt;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isTokenExpired {
    final DateTime? exp = tokenExpiresAt;
    if (exp == null) return false;
    return exp.toUtc().isBefore(DateTime.now().toUtc());
  }
}

/// Ngoại lệ chuẩn hóa cho luồng xác thực kỹ thuật viên (Pure Dart).
class AuthExceptionDomain implements Exception {
  const AuthExceptionDomain({
    required this.messageVi,
    this.isInvalidCredentials = false,
    this.isNetworkError = false,
    this.isLogoutBlockedPendingData = false,
    this.isConfigurationError = false,
  });

  final String messageVi;
  final bool isInvalidCredentials;
  final bool isNetworkError;
  final bool isLogoutBlockedPendingData;
  final bool isConfigurationError;

  @override
  String toString() => 'AuthExceptionDomain($messageVi)';
}
