import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../core/constants/app_strings_vi.dart';
import '../features/auth/presentation/providers/auth_provider.dart';
import '../features/auth/presentation/screens/login_screen.dart';
import '../features/camera/presentation/screens/in_app_camera_screen.dart';
import '../features/camera/presentation/screens/photo_manager_screen.dart';
import '../features/patrol/presentation/providers/patrol_session_provider.dart';
import '../features/patrol/presentation/screens/active_patrol_screen.dart';
import '../features/patrol/presentation/screens/patrol_home_screen.dart';
import '../features/report/presentation/screens/patrol_history_screen.dart';
import '../features/report/presentation/screens/patrol_summary_screen.dart';
import '../features/settings/presentation/screens/settings_screen.dart';

part 'app_router.g.dart';

/// Danh sách 8 tuyến đường chuẩn của ứng dụng FiberPatrol.
abstract final class AppRoutes {
  static const String login = '/login';
  static const String home = '/home';
  static const String patrolActive = '/patrol/active';
  static const String patrolCamera = '/patrol/camera';
  static const String patrolPhotos = '/patrol/photos';
  static const String patrolSummary = '/patrol/summary';
  static const String settings = '/settings';
  static const String history = '/history';
}

@Riverpod(keepAlive: true)
GoRouter appRouter(Ref ref) {
  final AuthRouterListenable listenable =
      ref.watch(authRouterListenableProvider);

  final GoRouter router = GoRouter(
    initialLocation: AppRoutes.login,
    refreshListenable: listenable,
    redirect: (BuildContext context, GoRouterState state) {
      final AuthViewState authState = ref.read(authControllerProvider);
      if (authState.status == AuthStatus.restoring) {
        return null;
      }

      final bool isLoggedIn = authState.status == AuthStatus.authenticated;
      final String path = state.uri.path;

      if (state.error != null || path == '/' || path.isEmpty) {
        return isLoggedIn ? AppRoutes.home : AppRoutes.login;
      }
      if (!isLoggedIn && path != AppRoutes.login) {
        return AppRoutes.login;
      }
      if (isLoggedIn && path == AppRoutes.login) {
        return AppRoutes.home;
      }
      return null;
    },
    errorBuilder: (BuildContext context, GoRouterState state) {
      final bool isLoggedIn =
          ref.read(authControllerProvider).status == AuthStatus.authenticated;
      return Scaffold(
        appBar: AppBar(title: const Text(AppStringsVi.appTitle)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Text(
                  AppStringsVi.routeNotFoundTitle,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () =>
                      context.go(isLoggedIn ? AppRoutes.home : AppRoutes.login),
                  child: Text(
                    isLoggedIn
                        ? AppStringsVi.routeBackHomeButton
                        : AppStringsVi.routeBackLoginButton,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
    routes: <RouteBase>[
      GoRoute(
        path: AppRoutes.login,
        builder: (BuildContext context, GoRouterState state) =>
            const LoginScreen(),
      ),
      GoRoute(
        path: AppRoutes.home,
        builder: (BuildContext context, GoRouterState state) =>
            const PatrolHomeScreen(),
      ),
      GoRoute(
        path: AppRoutes.patrolActive,
        builder: (BuildContext context, GoRouterState state) =>
            const ActivePatrolScreen(),
      ),
      GoRoute(
        path: AppRoutes.patrolCamera,
        builder: (BuildContext context, GoRouterState state) {
          final String patrolId = state.uri.queryParameters['patrolId'] ??
              ref.read(ongoingPatrolStreamProvider).value?.id ??
              '';
          return InAppCameraScreen(patrolId: patrolId);
        },
      ),
      GoRoute(
        path: AppRoutes.patrolPhotos,
        builder: (BuildContext context, GoRouterState state) {
          final String patrolId = state.uri.queryParameters['patrolId'] ??
              ref.read(ongoingPatrolStreamProvider).value?.id ??
              '';
          return PhotoManagerScreen(patrolId: patrolId);
        },
      ),
      GoRoute(
        path: AppRoutes.patrolSummary,
        builder: (BuildContext context, GoRouterState state) {
          final String patrolId = state.uri.queryParameters['patrolId'] ??
              ref.read(ongoingPatrolStreamProvider).value?.id ??
              '';
          return PatrolSummaryScreen(patrolId: patrolId);
        },
      ),
      GoRoute(
        path: AppRoutes.settings,
        builder: (BuildContext context, GoRouterState state) =>
            const SettingsScreen(),
      ),
      GoRoute(
        path: AppRoutes.history,
        builder: (BuildContext context, GoRouterState state) =>
            const PatrolHistoryScreen(),
      ),
    ],
  );

  ref.onDispose(router.dispose);
  return router;
}
