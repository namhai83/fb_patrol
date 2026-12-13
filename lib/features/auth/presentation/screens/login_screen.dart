import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_strings_vi.dart';
import '../../../../core/network/connectivity_monitor.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/entities/technician_entity.dart';
import '../providers/auth_provider.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    await ref.read(authControllerProvider.notifier).login(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
  }

  @override
  Widget build(BuildContext context) {
    final AuthViewState authState = ref.watch(authControllerProvider);
    final AsyncValue<bool> hasNetworkAsync = ref.watch(hasNetworkStreamProvider);
    final bool hasNetwork = hasNetworkAsync.asData?.value ?? true;
    final ColorScheme colors = Theme.of(context).colorScheme;
    final TechnicianEntity? cachedTech = authState.cachedOfflineTechnician;

    if (authState.status == AuthStatus.restoring) {
      return Scaffold(
        appBar: AppBar(title: const Text(AppStringsVi.screenLoginTitle)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStringsVi.screenLoginTitle),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Icon(
                      Icons.cable_rounded,
                      size: 64,
                      color: colors.primary,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      AppStringsVi.appTitle,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.center,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: (hasNetwork
                                  ? AppTheme.statusSyncedGreen
                                  : AppTheme.statusPendingAmber)
                              .withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              hasNetwork ? Icons.wifi_rounded : Icons.wifi_off_rounded,
                              size: 16,
                              color: hasNetwork
                                  ? AppTheme.statusSyncedGreen
                                  : AppTheme.statusPendingAmber,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              hasNetwork
                                  ? AppStringsVi.onlineBadge
                                  : AppStringsVi.noNetworkBadge,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: hasNetwork
                                    ? AppTheme.statusSyncedGreen
                                    : AppTheme.statusPendingAmber,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      enabled: !authState.isLoading,
                      decoration: const InputDecoration(
                        labelText: AppStringsVi.emailLabel,
                        prefixIcon: Icon(Icons.email_outlined),
                      ),
                      validator: (String? value) {
                        final String trimmed = (value ?? '').trim();
                        if (trimmed.isEmpty) {
                          return AppStringsVi.emailRequiredError;
                        }
                        if (!trimmed.contains('@') || !trimmed.contains('.')) {
                          return AppStringsVi.emailInvalidError;
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      textInputAction: TextInputAction.done,
                      enabled: !authState.isLoading,
                      onFieldSubmitted: (_) => _submit(),
                      decoration: InputDecoration(
                        labelText: AppStringsVi.passwordLabel,
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          tooltip: _obscurePassword
                              ? AppStringsVi.showPassword
                              : AppStringsVi.hidePassword,
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                          onPressed: () {
                            setState(() {
                              _obscurePassword = !_obscurePassword;
                            });
                          },
                        ),
                      ),
                      validator: (String? value) {
                        if (value == null || value.isEmpty) {
                          return AppStringsVi.passwordRequiredError;
                        }
                        return null;
                      },
                    ),
                    if (authState.errorMessageVi != null) ...<Widget>[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: colors.error.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: colors.error),
                        ),
                        child: Text(
                          authState.errorMessageVi!,
                          style: TextStyle(color: colors.error),
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: authState.isLoading ? null : _submit,
                      child: authState.isLoading
                          ? const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: <Widget>[
                                SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                ),
                                SizedBox(width: 10),
                                Text(AppStringsVi.authenticating),
                              ],
                            )
                          : const Text(AppStringsVi.loginButton),
                    ),
                    if (cachedTech != null) ...<Widget>[
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: authState.isLoading
                            ? null
                            : () => ref
                                .read(authControllerProvider.notifier)
                                .continueOffline(),
                        icon: const Icon(Icons.offline_bolt_outlined),
                        label: Text(
                          AppStringsVi.continueOfflineSession(
                            cachedTech.technicianName,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
