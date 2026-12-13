import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/sync/presentation/providers/sync_providers.dart';
import '../../data/repositories/auth_repository_impl.dart';
import '../../domain/entities/technician_entity.dart';
import '../../domain/repositories/i_auth_repository.dart';
import '../../domain/usecases/login_usecase.dart';
import '../../domain/usecases/logout_usecase.dart';
import '../../domain/usecases/restore_offline_session_usecase.dart';

part 'auth_provider.g.dart';

enum AuthStatus {
  restoring,
  unauthenticated,
  authenticated,
}

class AuthViewState {
  const AuthViewState({
    required this.status,
    this.technician,
    this.cachedOfflineTechnician,
    this.isLoading = false,
    this.isTokenExpiredOffline = false,
    this.errorMessageVi,
  });

  final AuthStatus status;
  final TechnicianEntity? technician;
  final TechnicianEntity? cachedOfflineTechnician;
  final bool isLoading;
  final bool isTokenExpiredOffline;
  final String? errorMessageVi;

  AuthViewState copyWith({
    AuthStatus? status,
    TechnicianEntity? technician,
    bool clearTechnician = false,
    TechnicianEntity? cachedOfflineTechnician,
    bool clearCachedOfflineTechnician = false,
    bool? isLoading,
    bool? isTokenExpiredOffline,
    String? errorMessageVi,
    bool clearError = false,
  }) {
    return AuthViewState(
      status: status ?? this.status,
      technician: clearTechnician ? null : (technician ?? this.technician),
      cachedOfflineTechnician: clearCachedOfflineTechnician
          ? null
          : (cachedOfflineTechnician ?? this.cachedOfflineTechnician),
      isLoading: isLoading ?? this.isLoading,
      isTokenExpiredOffline:
          isTokenExpiredOffline ?? this.isTokenExpiredOffline,
      errorMessageVi: clearError ? null : (errorMessageVi ?? this.errorMessageVi),
    );
  }
}

@Riverpod(keepAlive: true)
class AuthController extends _$AuthController {
  @override
  AuthViewState build() {
    ref.listen<int>(syncAuthExpiredSignalProvider, (int? prev, int next) {
      if (next > 0) {
        markSessionExpiredForSync();
      }
    });

    unawaited(Future<void>.microtask(_restoreInitialSession));
    return const AuthViewState(status: AuthStatus.restoring);
  }

  Future<void> _restoreInitialSession() async {
    final IAuthRepository repo = ref.read(authRepositoryProvider);
    final RestoreOfflineSessionUseCase restoreUseCase =
        RestoreOfflineSessionUseCase(repo);
    try {
      final TechnicianEntity? session = await restoreUseCase();
      if (!ref.mounted) return;
      if (session == null) {
        state = const AuthViewState(status: AuthStatus.unauthenticated);
        return;
      }
      state = AuthViewState(
        status: AuthStatus.authenticated,
        technician: session,
        cachedOfflineTechnician: session,
        isTokenExpiredOffline: session.isTokenExpired,
      );
    } catch (_) {
      if (!ref.mounted) return;
      state = const AuthViewState(status: AuthStatus.unauthenticated);
    }
  }

  Future<bool> login({
    required String email,
    required String password,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    final LoginUseCase useCase = LoginUseCase(ref.read(authRepositoryProvider));
    try {
      final TechnicianEntity technician = await useCase(
        email: email,
        password: password,
      );
      if (!ref.mounted) return false;
      state = AuthViewState(
        status: AuthStatus.authenticated,
        technician: technician,
        cachedOfflineTechnician: technician,
        isLoading: false,
        isTokenExpiredOffline: technician.isTokenExpired,
      );
      return true;
    } on AuthExceptionDomain catch (e) {
      if (!ref.mounted) return false;
      state = state.copyWith(
        isLoading: false,
        errorMessageVi: e.messageVi,
      );
      return false;
    } catch (_) {
      if (!ref.mounted) return false;
      state = state.copyWith(
        isLoading: false,
        errorMessageVi: 'Không thể đăng nhập lúc này. Vui lòng thử lại.',
      );
      return false;
    }
  }

  Future<bool> continueOffline() async {
    final TechnicianEntity? cached =
        state.cachedOfflineTechnician ??
        await RestoreOfflineSessionUseCase(ref.read(authRepositoryProvider))();
    if (!ref.mounted || cached == null) return false;
    state = AuthViewState(
      status: AuthStatus.authenticated,
      technician: cached,
      cachedOfflineTechnician: cached,
      isTokenExpiredOffline: cached.isTokenExpired,
    );
    return true;
  }

  Future<bool> refreshSession() async {
    final bool ok = await ref.read(authRepositoryProvider).refreshSession();
    if (!ref.mounted) return ok;
    if (ok) {
      final TechnicianEntity? updated =
          await ref.read(authRepositoryProvider).restoreOfflineSession();
      if (!ref.mounted) return true;
      state = state.copyWith(
        technician: updated,
        isTokenExpiredOffline: updated?.isTokenExpired ?? false,
      );
    } else {
      state = state.copyWith(isTokenExpiredOffline: true);
    }
    return ok;
  }

  Future<void> logout({bool force = false}) async {
    state = state.copyWith(isLoading: true, clearError: true);
    final LogoutUseCase useCase = LogoutUseCase(ref.read(authRepositoryProvider));
    try {
      await useCase(force: force);
      if (!ref.mounted) return;
      state = const AuthViewState(status: AuthStatus.unauthenticated);
    } on AuthExceptionDomain catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoading: false,
        errorMessageVi: e.messageVi,
      );
      rethrow;
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(isLoading: false);
      rethrow;
    }
  }

  void markSessionExpiredForSync() {
    if (state.status == AuthStatus.authenticated) {
      state = state.copyWith(isTokenExpiredOffline: true);
    }
  }

  void clearError() {
    if (state.errorMessageVi != null) {
      state = state.copyWith(clearError: true);
    }
  }
}

class AuthRouterListenable extends ChangeNotifier {
  void notify() => notifyListeners();
}

@Riverpod(keepAlive: true)
AuthRouterListenable authRouterListenable(Ref ref) {
  final AuthRouterListenable listenable = AuthRouterListenable();
  ref.listen<AuthViewState>(authControllerProvider, (
    AuthViewState? prev,
    AuthViewState next,
  ) {
    if (prev?.status != next.status) {
      listenable.notify();
    }
  });
  ref.onDispose(listenable.dispose);
  return listenable;
}
