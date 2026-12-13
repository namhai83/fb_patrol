import 'package:fiber_patrol/core/security/secure_storage_service.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SecureStorageService service;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
    service = SecureStorageService();
  });

  test('lưu, đọc và xóa các token xác thực độc lập với bearer token server nội bộ', () async {
    await service.saveAuthTokens(
      accessToken: 'at_123',
      refreshToken: 'rt_456',
    );
    await service.saveDirectServerBearerToken('direct_789');

    expect(await service.readAccessToken(), 'at_123');
    expect(await service.readRefreshToken(), 'rt_456');
    expect(await service.readDirectServerBearerToken(), 'direct_789');

    // clearAuthTokens chỉ xóa access/refresh, giữ direct_server_bearer_token
    await service.clearAuthTokens();
    expect(await service.readAccessToken(), isNull);
    expect(await service.readRefreshToken(), isNull);
    expect(await service.readDirectServerBearerToken(), 'direct_789');

    // clearAllTokens xóa toàn bộ 3 khóa
    await service.saveAuthTokens(accessToken: 'at_new', refreshToken: 'rt_new');
    await service.clearAllTokens();
    expect(await service.readAccessToken(), isNull);
    expect(await service.readRefreshToken(), isNull);
    expect(await service.readDirectServerBearerToken(), isNull);
  });
}
