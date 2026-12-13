import 'dart:io';

import 'package:dio/dio.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/constants/app_strings_vi.dart';
import '../../../../core/network/dio_client_factory.dart';
import '../../domain/entities/technician_entity.dart';

class AuthRemoteLoginResult {
  const AuthRemoteLoginResult({
    required this.technician,
    required this.accessToken,
    this.refreshToken,
  });

  final TechnicianEntity technician;
  final String accessToken;
  final String? refreshToken;
}

class AuthRemoteRefreshResult {
  const AuthRemoteRefreshResult({
    required this.accessToken,
    this.refreshToken,
    this.expiresAt,
  });

  final String accessToken;
  final String? refreshToken;
  final DateTime? expiresAt;
}

class AuthRemoteDatasource {
  AuthRemoteDatasource({
    required this._supabaseClient,
    this._dioBuilder,
  });

  final SupabaseClient? _supabaseClient;
  final Dio Function(String baseUrl)? _dioBuilder;

  Future<AuthRemoteLoginResult> loginSupabase({
    required String email,
    required String password,
  }) async {
    final SupabaseClient? client = _supabaseClient;
    if (client == null) {
      throw const AuthExceptionDomain(
        messageVi: AppStringsVi.supabaseNotConfiguredError,
        isConfigurationError: true,
      );
    }

    try {
      final AuthResponse response = await client.auth.signInWithPassword(
        email: email,
        password: password,
      );
      final Session? session = response.session;
      final User? user = response.user ?? session?.user;
      if (session == null || user == null) {
        throw const AuthExceptionDomain(
          messageVi: AppStringsVi.invalidCredentialsError,
          isInvalidCredentials: true,
        );
      }

      final DateTime now = DateTime.now().toUtc();
      final DateTime? expiresAt = session.expiresAt != null
          ? DateTime.fromMillisecondsSinceEpoch(
              session.expiresAt! * 1000,
              isUtc: true,
            )
          : null;

      final Map<String, dynamic> meta =
          user.userMetadata ?? const <String, dynamic>{};
      final String? rawName = (meta['full_name'] as String?) ??
          (meta['name'] as String?) ??
          (meta['technician_name'] as String?);
      final String resolvedEmail = (user.email ?? email).trim();
      final String resolvedName = (rawName != null && rawName.trim().isNotEmpty)
          ? rawName.trim()
          : resolvedEmail.split('@').first;

      return AuthRemoteLoginResult(
        technician: TechnicianEntity(
          technicianId: user.id,
          technicianEmail: resolvedEmail,
          technicianName: resolvedName,
          authProvider: 'supabase',
          tokenExpiresAt: expiresAt,
          lastOnlineAuthAt: now,
          isActive: true,
          createdAt: now,
          updatedAt: now,
        ),
        accessToken: session.accessToken,
        refreshToken: session.refreshToken,
      );
    } on AuthRetryableFetchException {
      throw const AuthExceptionDomain(
        messageVi: AppStringsVi.authNetworkError,
        isNetworkError: true,
      );
    } on AuthException catch (e) {
      final int? status = int.tryParse(e.statusCode ?? '');
      final bool invalidCreds = status == 400 ||
          status == 401 ||
          e.message.toLowerCase().contains('invalid login credentials');
      throw AuthExceptionDomain(
        messageVi: invalidCreds
            ? AppStringsVi.invalidCredentialsError
            : AppStringsVi.authNetworkError,
        isInvalidCredentials: invalidCreds,
        isNetworkError: !invalidCreds,
      );
    } on SocketException {
      throw const AuthExceptionDomain(
        messageVi: AppStringsVi.authNetworkError,
        isNetworkError: true,
      );
    }
  }

  Future<AuthRemoteRefreshResult?> refreshSupabase({
    String? refreshToken,
  }) async {
    final SupabaseClient? client = _supabaseClient;
    if (client == null) return null;
    try {
      final AuthResponse response =
          await client.auth.refreshSession(refreshToken);
      final Session? session = response.session;
      if (session == null) return null;
      final DateTime? expiresAt = session.expiresAt != null
          ? DateTime.fromMillisecondsSinceEpoch(
              session.expiresAt! * 1000,
              isUtc: true,
            )
          : null;
      return AuthRemoteRefreshResult(
        accessToken: session.accessToken,
        refreshToken: session.refreshToken,
        expiresAt: expiresAt,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> logoutSupabase() async {
    final SupabaseClient? client = _supabaseClient;
    if (client == null) return;
    try {
      await client.auth.signOut();
    } catch (_) {
      // Bỏ qua lỗi mạng khi đăng xuất cục bộ.
    }
  }

  Future<AuthRemoteLoginResult> loginDirectServer({
    required String baseUrl,
    required String email,
    required String password,
  }) async {
    final String normalizedUrl = DioClientFactory.normalizeBaseUrl(baseUrl);
    if (normalizedUrl.isEmpty) {
      throw const AuthExceptionDomain(
        messageVi: AppStringsVi.directServerUrlInvalidError,
        isConfigurationError: true,
      );
    }

    final Dio dio = _createDio(normalizedUrl);
    final bool shouldClose = _dioBuilder == null;
    try {
      final Response<Map<String, dynamic>> response =
          await dio.post<Map<String, dynamic>>(
        '/auth/login',
        data: <String, dynamic>{
          'email': email,
          'password': password,
        },
      );
      final Map<String, dynamic> body =
          response.data ?? const <String, dynamic>{};
      final String? accessToken = body['access_token'] as String?;
      final String? refreshToken = body['refresh_token'] as String?;
      final String? expiresAtRaw = body['expires_at'] as String?;
      final Object? techObj = body['technician'];

      if (accessToken == null ||
          accessToken.isEmpty ||
          techObj is! Map<String, dynamic>) {
        throw const AuthExceptionDomain(
          messageVi: AppStringsVi.authNetworkError,
        );
      }

      final String techId = (techObj['technician_id'] as String?) ?? '';
      final String techEmail =
          (techObj['technician_email'] as String?) ?? email;
      final String techName =
          (techObj['technician_name'] as String?) ?? techEmail.split('@').first;
      final DateTime now = DateTime.now().toUtc();

      return AuthRemoteLoginResult(
        technician: TechnicianEntity(
          technicianId: techId,
          technicianEmail: techEmail,
          technicianName: techName,
          authProvider: 'direct',
          tokenExpiresAt: expiresAtRaw != null
              ? DateTime.tryParse(expiresAtRaw)?.toUtc()
              : null,
          lastOnlineAuthAt: now,
          isActive: true,
          createdAt: now,
          updatedAt: now,
        ),
        accessToken: accessToken,
        refreshToken: refreshToken,
      );
    } on DioException catch (e) {
      final int? status = e.response?.statusCode;
      if (status == 400 || status == 401) {
        throw const AuthExceptionDomain(
          messageVi: AppStringsVi.invalidCredentialsError,
          isInvalidCredentials: true,
        );
      }
      throw const AuthExceptionDomain(
        messageVi: AppStringsVi.authNetworkError,
        isNetworkError: true,
      );
    } finally {
      if (shouldClose) {
        dio.close();
      }
    }
  }

  Future<AuthRemoteRefreshResult?> refreshDirectServer({
    required String baseUrl,
    required String refreshToken,
  }) async {
    final String normalizedUrl = DioClientFactory.normalizeBaseUrl(baseUrl);
    if (normalizedUrl.isEmpty || refreshToken.trim().isEmpty) {
      return null;
    }

    final Dio dio = _createDio(normalizedUrl);
    final bool shouldClose = _dioBuilder == null;
    try {
      final Response<Map<String, dynamic>> response =
          await dio.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: <String, dynamic>{'refresh_token': refreshToken},
      );
      final Map<String, dynamic> body =
          response.data ?? const <String, dynamic>{};
      final String? accessToken = body['access_token'] as String?;
      if (accessToken == null || accessToken.isEmpty) {
        return null;
      }
      final String? newRefresh = body['refresh_token'] as String?;
      final String? expiresAtRaw = body['expires_at'] as String?;
      return AuthRemoteRefreshResult(
        accessToken: accessToken,
        refreshToken: newRefresh,
        expiresAt:
            expiresAtRaw != null ? DateTime.tryParse(expiresAtRaw)?.toUtc() : null,
      );
    } catch (_) {
      return null;
    } finally {
      if (shouldClose) {
        dio.close();
      }
    }
  }

  Dio _createDio(String baseUrl) {
    final Dio Function(String)? builder = _dioBuilder;
    if (builder != null) return builder(baseUrl);
    return Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: DioClientFactory.connectTimeout,
        receiveTimeout: DioClientFactory.receiveTimeout,
        sendTimeout: DioClientFactory.sendTimeout,
        headers: const <String, String>{
          'X-Client-App': 'FiberPatrol/1.0',
          'Accept': 'application/json',
        },
      ),
    );
  }
}
