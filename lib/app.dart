import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/constants/app_strings_vi.dart';
import 'core/theme/app_theme.dart';
import 'routing/app_router.dart';

/// Widget gốc của ứng dụng FiberPatrol (Tuần tra cáp quang).
class FiberPatrolApp extends ConsumerWidget {
  const FiberPatrolApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final GoRouter router = ref.watch(appRouterProvider);
    return MaterialApp.router(
      title: AppStringsVi.appTitle,
      debugShowCheckedModeBanner: false,
      locale: const Locale('vi', 'VN'),
      supportedLocales: const <Locale>[Locale('vi', 'VN')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: AppTheme.lightTheme,
      routerConfig: router,
    );
  }
}
