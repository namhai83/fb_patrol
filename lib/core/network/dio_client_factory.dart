import 'package:dio/dio.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../security/secure_storage_service.dart';

part 'dio_client_factory.g.dart';

/// Tạo cấu hình [Dio] chuẩn cho `DirectServerSyncAdapter` và xác thực Server nội bộ.
abstract final class DioClientFactory {
  static const Duration connectTimeout = Duration(seconds: 15);
  static const Duration receiveTimeout = Duration(seconds: 30);
  static const Duration sendTimeout = Duration(seconds: 30);
  static const Duration photoUploadTimeout = Duration(seconds: 120);

  static final Map<Dio, int> _activeDioLeases = Map<Dio, int>.identity();
  static final Set<Dio> _deferredDisposeDios = Set<Dio>.identity();

  static void acquireDioLease(Dio dio) {
    _activeDioLeases[dio] = (_activeDioLeases[dio] ?? 0) + 1;
  }

  static void releaseDioLease(Dio dio, {bool closeIfOwned = false}) {
    final int current = _activeDioLeases[dio] ?? 0;
    if (current <= 1) {
      _activeDioLeases.remove(dio);
      final bool wasDeferred = _deferredDisposeDios.remove(dio);
      if (closeIfOwned || wasDeferred) {
        dio.close();
      }
    } else {
      _activeDioLeases[dio] = current - 1;
    }
  }

  static void disposeManagedDio(Dio dio) {
    final int active = _activeDioLeases[dio] ?? 0;
    if (active > 0) {
      _deferredDisposeDios.add(dio);
      return;
    }
    _deferredDisposeDios.remove(dio);
    dio.close();
  }

  static int activeLeaseCount(Dio dio) => _activeDioLeases[dio] ?? 0;

  static String normalizeBaseUrl(String baseUrl) {
    return baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
  }

  static Dio createDirectServerDio({
    required String baseUrl,
    required SecureStorageService secureStorage,
    HttpClientAdapter? httpClientAdapter,
  }) {
    final Dio dio = Dio(
      BaseOptions(
        baseUrl: normalizeBaseUrl(baseUrl),
        connectTimeout: connectTimeout,
        receiveTimeout: receiveTimeout,
        sendTimeout: sendTimeout,
        headers: const <String, String>{
          'X-Client-App': 'FiberPatrol/1.0',
          'Accept': 'application/json',
        },
      ),
    );

    if (httpClientAdapter != null) {
      dio.httpClientAdapter = httpClientAdapter;
    }

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (
          RequestOptions options,
          RequestInterceptorHandler handler,
        ) async {
          final String path = options.path;
          final bool skipAuth = _isPublicEndpoint(path);
          if (!skipAuth && !options.headers.containsKey('Authorization')) {
            final String? directToken =
                await secureStorage.readDirectServerBearerToken();
            final String? token = (directToken != null && directToken.isNotEmpty)
                ? directToken
                : await secureStorage.readAccessToken();
            if (token != null && token.isNotEmpty) {
              options.headers['Authorization'] = 'Bearer $token';
            }
          }
          handler.next(options);
        },
      ),
    );

    return dio;
  }

  static bool _isPublicEndpoint(String path) {
    final String normalized = path.startsWith('/') ? path : '/$path';
    return normalized == '/health' ||
        normalized.endsWith('/health') ||
        normalized == '/auth/login' ||
        normalized.endsWith('/auth/login') ||
        normalized == '/auth/refresh' ||
        normalized.endsWith('/auth/refresh');
  }
}

@riverpod
Dio directServerDio(Ref ref, String baseUrl) {
  final SecureStorageService secureStorage =
      ref.watch(secureStorageServiceProvider);
  final Dio dio = DioClientFactory.createDirectServerDio(
    baseUrl: baseUrl,
    secureStorage: secureStorage,
  );
  ref.onDispose(() => DioClientFactory.disposeManagedDio(dio));
  return dio;
}
