import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_strings_vi.dart';
import '../../../route_reference/domain/entities/reference_route_entity.dart';
import '../../../route_reference/presentation/providers/route_reference_provider.dart';
import '../../domain/entities/patrol_session_entity.dart';
import '../providers/patrol_session_provider.dart';

/// Hộp thoại nhập thông tin đợt tuần tra trước khi bấm "Bắt đầu tuần tra".
class StartPatrolDialog extends ConsumerStatefulWidget {
  const StartPatrolDialog({super.key});

  static Future<PatrolSessionEntity?> show(BuildContext context) {
    return showDialog<PatrolSessionEntity>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) => const StartPatrolDialog(),
    );
  }

  @override
  ConsumerState<StartPatrolDialog> createState() => _StartPatrolDialogState();
}

class _StartPatrolDialogState extends ConsumerState<StartPatrolDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _routeCodeCtrl;
  late final TextEditingController _patrolNameCtrl;
  late final TextEditingController _initialNoteCtrl;

  @override
  void initState() {
    super.initState();
    final ReferenceRouteEntity? activeRoute =
        ref.read(activeReferenceRouteProvider);
    _routeCodeCtrl = TextEditingController(
      text: activeRoute?.name ?? '',
    );
    _patrolNameCtrl = TextEditingController();
    _initialNoteCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _routeCodeCtrl.dispose();
    _patrolNameCtrl.dispose();
    _initialNoteCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final ReferenceRouteEntity? activeRoute =
        ref.read(activeReferenceRouteProvider);

    final PatrolSessionEntity? started =
        await ref.read(patrolControllerProvider.notifier).startPatrol(
              routeCode: _routeCodeCtrl.text.trim(),
              patrolName: _patrolNameCtrl.text.trim().isEmpty
                  ? null
                  : _patrolNameCtrl.text.trim(),
              initialNote: _initialNoteCtrl.text.trim().isEmpty
                  ? null
                  : _initialNoteCtrl.text.trim(),
              referenceRouteId: activeRoute?.id,
              referenceRouteName: activeRoute?.name,
            );

    if (started != null && mounted) {
      Navigator.of(context).pop(started);
    }
  }

  @override
  Widget build(BuildContext context) {
    final PatrolControllerState patrolState =
        ref.watch(patrolControllerProvider);
    final ReferenceRouteEntity? activeRoute =
        ref.watch(activeReferenceRouteProvider);

    return AlertDialog(
      title: const Text(AppStringsVi.startPatrolButton),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (activeRoute != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    'Tuyến tham chiếu: ${activeRoute.name}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              TextFormField(
                controller: _routeCodeCtrl,
                decoration: const InputDecoration(
                  labelText: AppStringsVi.routeCodeFieldLabel,
                  hintText: 'Ví dụ: TUYEN-Q1-09',
                ),
                validator: (String? value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Vui lòng nhập mã tuyến hoặc tên đợt tuần tra.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _patrolNameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Tên đợt tuần tra (tùy chọn)',
                  hintText: 'Ví dụ: Tuần tra định kỳ sáng',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _initialNoteCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: AppStringsVi.initialNoteFieldLabel,
                ),
              ),
              if (patrolState.errorMessageVi != null) ...<Widget>[
                const SizedBox(height: 10),
                Text(
                  patrolState.errorMessageVi!,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed:
              patrolState.isBusy ? null : () => Navigator.of(context).pop(),
          child: const Text(AppStringsVi.cancel),
        ),
        FilledButton(
          onPressed: patrolState.isBusy ? null : _submit,
          child: Text(
            patrolState.isBusy
                ? 'Đang khởi tạo...'
                : AppStringsVi.startPatrolButton,
          ),
        ),
      ],
    );
  }
}
