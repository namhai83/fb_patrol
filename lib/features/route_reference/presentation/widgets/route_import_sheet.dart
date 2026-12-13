import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_strings_vi.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/entities/reference_route_entity.dart';
import '../providers/route_reference_provider.dart';

/// Bottom sheet cho phép chọn và nạp file tuyến cáp tham chiếu (.kml, .geojson, .csv).
class RouteImportSheet extends ConsumerWidget {
  const RouteImportSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (BuildContext sheetContext) => const RouteImportSheet(),
    );
  }

  Future<void> _pickAndImport(BuildContext context, WidgetRef ref) async {
    final List<PlatformFile> files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const <String>['kml', 'geojson', 'csv'],
    );
    if (files.isEmpty) return;

    final PlatformFile file = files.first;
    final RouteImportController controller =
        ref.read(routeImportControllerProvider.notifier);

    final String? path = file.path;
    ReferenceRouteEntity? imported;
    if (path != null && path.trim().isNotEmpty) {
      imported = await controller.importFromFilePath(path);
    }

    if (imported != null && context.mounted) {
      ref.read(activeReferenceRouteIdProvider.notifier).select(imported.id);
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final RouteImportState importState =
        ref.watch(routeImportControllerProvider);
    final AsyncValue<List<ReferenceRouteEntity>> routesAsync =
        ref.watch(referenceRoutesListProvider);
    final String? activeRouteId = ref.watch(activeReferenceRouteIdProvider);

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  AppStringsVi.routeImportTitle,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded),
                tooltip: AppStringsVi.close,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: importState.isImporting
                ? null
                : () => _pickAndImport(context, ref),
            icon: importState.isImporting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.upload_file_rounded),
            label: Text(
              importState.isImporting
                  ? 'Đang phân tích file tuyến...'
                  : AppStringsVi.pickRouteFileButton,
            ),
          ),
          if (importState.errorMessageVi != null) ...<Widget>[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.errorRed.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.errorRed),
              ),
              child: Text(
                importState.errorMessageVi!,
                style: const TextStyle(
                  color: AppTheme.errorRed,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(
                'Tuyến đã lưu trên máy',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (activeRouteId != null)
                TextButton(
                  onPressed: () =>
                      ref.read(activeReferenceRouteIdProvider.notifier).clear(),
                  child: const Text('Bỏ chọn tuyến'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 280),
            child: routesAsync.when(
              data: (List<ReferenceRouteEntity> routes) {
                if (routes.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Text(
                      'Chưa có tuyến tham chiếu nào được nạp. Bạn có thể chọn file .kml, .geojson hoặc .csv từ thiết bị.',
                      textAlign: TextAlign.center,
                    ),
                  );
                }
                return ListView.separated(
                  shrinkWrap: true,
                  itemCount: routes.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (BuildContext context, int index) {
                    final ReferenceRouteEntity route = routes[index];
                    final bool isSelected = route.id == activeRouteId;
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        isSelected
                            ? Icons.check_circle_rounded
                            : Icons.route_rounded,
                        color: isSelected
                            ? AppTheme.statusSyncedGreen
                            : AppTheme.primaryBlue,
                      ),
                      title: Text(
                        route.name,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        'Định dạng: .${route.sourceFormat.storageValue} • ${route.polylines.fold<int>(0, (int s, List<dynamic> l) => s + l.length)} đỉnh tuyến',
                      ),
                      onTap: () {
                        ref
                            .read(activeReferenceRouteIdProvider.notifier)
                            .select(route.id);
                        Navigator.of(context).pop();
                      },
                      trailing: IconButton(
                        tooltip: AppStringsVi.clearRouteButton,
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          color: AppTheme.errorRed,
                        ),
                        onPressed: () async {
                          await ref
                              .read(routeImportControllerProvider.notifier)
                              .deleteRoute(route.id);
                          if (activeRouteId == route.id) {
                            ref
                                .read(activeReferenceRouteIdProvider.notifier)
                                .clear();
                          }
                        },
                      ),
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (Object error, StackTrace stack) => const Text(
                'Không thể tải danh sách tuyến tham chiếu.',
                style: TextStyle(color: AppTheme.errorRed),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
