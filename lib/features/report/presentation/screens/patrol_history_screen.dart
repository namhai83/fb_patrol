import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_strings_vi.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/vi_formatters.dart';
import '../../../patrol/domain/entities/patrol_session_entity.dart';
import '../../../patrol/presentation/providers/patrol_session_provider.dart';
import '../../domain/entities/patrol_summary_entity.dart';
import '../providers/report_provider.dart';

/// Màn hình 8: Lịch sử tuần tra (`/history`).
class PatrolHistoryScreen extends ConsumerWidget {
  const PatrolHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<PatrolSessionEntity>> sessionsAsync =
        ref.watch(patrolHistoryStreamProvider);
    final AsyncValue<List<PatrolReportEntity>> reportsAsync =
        ref.watch(patrolReportsHistoryStreamProvider);
    final PatrolReportActionState reportAction =
        ref.watch(patrolReportControllerProvider);

    final Map<String, PatrolReportEntity> reportByPatrolId =
        <String, PatrolReportEntity>{
      for (final PatrolReportEntity r
          in reportsAsync.value ?? const <PatrolReportEntity>[])
        r.patrolId: r,
    };

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStringsVi.screenHistoryTitle),
      ),
      body: SafeArea(
        child: sessionsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (Object error, StackTrace stack) => const Center(
            child: Text('Không thể tải lịch sử tuần tra.'),
          ),
          data: (List<PatrolSessionEntity> sessions) {
            if (sessions.isEmpty) {
              return const Center(
                child: Text('Chưa có phiên tuần tra nào được ghi nhận.'),
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: sessions.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (BuildContext context, int index) {
                final PatrolSessionEntity session = sessions[index];
                final PatrolReportEntity? report =
                    reportByPatrolId[session.id];
                final _HistoryBadge badge = _resolveBadge(session, report);

                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                session.routeCode,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: badge.color.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                badge.label,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: badge.color,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Bắt đầu: ${ViFormatters.formatDateTime(session.startedAt)}',
                        ),
                        Text(
                          'Quãng đường: ${ViFormatters.formatDistance(session.totalDistanceM)} • Thời gian: ${ViFormatters.formatDuration(session.activeDurationSec)}',
                        ),
                        if (report?.syncError != null &&
                            report!.syncStatus == 'failed') ...<Widget>[
                          const SizedBox(height: 4),
                          Text(
                            report.syncError!,
                            style: const TextStyle(
                              color: AppTheme.errorRed,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: <Widget>[
                            if (session.status == 'active' ||
                                session.status == 'paused')
                              FilledButton.tonal(
                                onPressed: () => context.push('/patrol/active'),
                                child: const Text('Tiếp tục tuần tra'),
                              )
                            else ...<Widget>[
                              OutlinedButton(
                                onPressed: () => context.push(
                                  '/patrol/summary?patrolId=${session.id}',
                                ),
                                child: const Text('Xem tổng hợp'),
                              ),
                              if (report != null &&
                                  report.syncStatus != 'synced') ...<Widget>[
                                const SizedBox(width: 8),
                                FilledButton(
                                  onPressed: reportAction.isSubmitting
                                      ? null
                                      : () => ref
                                          .read(
                                            patrolReportControllerProvider
                                                .notifier,
                                          )
                                          .retrySync(session.id),
                                  child: const Text('Gửi lại'),
                                ),
                              ],
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  static _HistoryBadge _resolveBadge(
    PatrolSessionEntity session,
    PatrolReportEntity? report,
  ) {
    if (session.status == 'active' || session.status == 'paused') {
      return const _HistoryBadge(
        label: AppStringsVi.historyStatusActive,
        color: AppTheme.primaryBlue,
      );
    }
    if (session.status == 'ended_local') {
      return const _HistoryBadge(
        label: AppStringsVi.historyStatusEndedLocal,
        color: AppTheme.statusPendingAmber,
      );
    }
    if (report != null) {
      if (report.syncStatus == 'synced') {
        return const _HistoryBadge(
          label: AppStringsVi.historyStatusSubmitted,
          color: AppTheme.statusSyncedGreen,
        );
      }
      if (report.syncStatus == 'failed') {
        return const _HistoryBadge(
          label: AppStringsVi.historyStatusSyncError,
          color: AppTheme.errorRed,
        );
      }
    }
    return const _HistoryBadge(
      label: AppStringsVi.historyStatusPendingSubmit,
      color: AppTheme.statusPendingAmber,
    );
  }
}

class _HistoryBadge {
  const _HistoryBadge({required this.label, required this.color});

  final String label;
  final Color color;
}
