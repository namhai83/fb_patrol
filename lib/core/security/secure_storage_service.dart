import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'secure_storage_service.g.dart';

/// Lưu trữ an toàn các token xác thực trong iOS Keychain / Android Keystore.
///
/// Tuyệt đối không lưu các token này vào SQLite.
class SecureStorageService {
  SecureStorageService({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(),
              iOptions: IOSOptions(
                accessibility: KeychainAccessibility.first_unlock_this_device,
              ),
            );

  static const String keyAuthAccessToken = 'auth_access_token';
  static const String keyAuthRefreshToken = 'auth_refresh_token';
  static const String keyDirectServerBearerToken = 'direct_server_bearer_token';

  final FlutterSecureStorage _storage;

  Future<void> saveAuthTokens({
    required String accessToken,
    String? refreshToken,
  }) async {
    await _storage.write(key: keyAuthAccessToken, value: accessToken);
    if (refreshToken != null) {
      await _storage.write(key: keyAuthRefreshToken, value: refreshToken);
    }
  }

  Future<String?> readAccessToken() {
    return _storage.read(key: keyAuthAccessToken);
  }

  Future<String?> readRefreshToken() {
    return _storage.read(key: keyAuthRefreshToken);
  }

  Future<void> saveDirectServerBearerToken(String? token) async {
    if (token == null || token.trim().isEmpty) {
      await _storage.delete(key: keyDirectServerBearerToken);
      return;
    }
    await _storage.write(
      key: keyDirectServerBearerToken,
      value: token.trim(),
    );
  }

  Future<String?> readDirectServerBearerToken() {
    return _storage.read(key: keyDirectServerBearerToken);
  }

  /// Xóa token phiên đăng nhập hiện tại (giữ `direct_server_bearer_token` nếu
  /// quản trị viên cấu hình token riêng cho Server nội bộ).
  Future<void> clearAuthTokens() async {
    await _storage.delete(key: keyAuthAccessToken);
    await _storage.delete(key: keyAuthRefreshToken);
  }

  /// Xóa toàn bộ token trong kho lưu trữ bảo mật.
  Future<void> clearAllTokens() async {
    await clearAuthTokens();
    await _storage.delete(key: keyDirectServerBearerToken);
  }
}

@Riverpod(keepAlive: true)
SecureStorageService secureStorageService(Ref ref) {
  return SecureStorageService();
}
