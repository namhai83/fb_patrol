import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_strings_vi.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/vi_formatters.dart';
import '../../../camera/domain/entities/patrol_photo_entity.dart';
import '../../../camera/presentation/providers/photo_queue_provider.dart';
import '../../../map/domain/entities/map_overlay_models.dart';
import '../../../map/presentation/widgets/patrol_map_view.dart';
import '../../../patrol/domain/entities/gps_point_entity.dart';
import '../../../patrol/presentation/providers/patrol_session_provider.dart';
import '../../../route_reference/domain/entities/reference_route_entity.dart';
import '../../../route_reference/domain/entities/reference_waypoint_entity.dart';
import '../../../route_reference/presentation/providers/route_reference_provider.dart';
import '../../domain/entities/patrol_summary_entity.dart';
import '../providers/report_provider.dart';

/// Màn hình 6: Tổng hợp kết quả tuần tra & Gửi báo cáo (`/patrol/summary`).
class PatrolSummaryScreen extends ConsumerStatefulWidget {
  const PatrolSummaryScreen({
    super.key,
    required this.patrolId,
  });

  final String patrolId;

  @override
  ConsumerState<PatrolSummaryScreen> createState() =>
      _PatrolSummaryScreenState();
}

class _PatrolSummaryScreenState extends ConsumerState<PatrolSummaryScreen> {
  final TextEditingController _summaryNoteCtrl = TextEditingController();
  bool _seededNote = false;

  Future<void> _showPhotoPreviewDialog(
    BuildContext context,
    PatrolPhotoEntity photo,
  ) async {
    final File file = File(photo.localFilePath);
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) => Dialog(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 380),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: !photo.localFileDeleted && file.existsSync()
                      ? Image.file(file, fit: BoxFit.contain)
                      : const Padding(
                          padding: EdgeInsets.all(32),
                          child: Icon(Icons.photo_outlined, size: 64),
                        ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                ViFormatters.formatDateTime(photo.capturedAt),
                style: Theme.of(dialogContext).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                '${photo.latitude.toStringAsFixed(6)}, ${photo.longitude.toStringAsFixed(6)}',
              ),
              if (photo.note != null && photo.note!.isNotEmpty) ...<Widget>[
                const SizedBox(height: 4),
                Text('Ghi chú: ${photo.note}'),
              ],
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text(AppStringsVi.close),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _summaryNoteCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitReport({bool forceSyncManualPhotos = false}) async {
    final ReportSubmissionResult? result = await ref
        .read(patrolReportControllerProvider.notifier)
        .submitReport(
          patrolId: widget.patrolId,
          summaryNote: _summaryNoteCtrl.text,
          forceSyncManualPhotos: forceSyncManualPhotos,
        );

    if (result == null || !mounted) return;

    switch (result.outcome) {
      case ReportSubmissionOutcome.requiresManualPhotoSyncConfirmation:
        final bool? confirmSync = await showDialog<bool>(
          context: context,
          builder: (BuildContext dialogContext) => AlertDialog(
            title: const Text(AppStringsVi.pendingPhotosDialogTitle),
            content: Text(
              'Hiện còn ${result.pendingPhotoCount} ảnh chưa đồng bộ lên máy chủ. Vui lòng đồng bộ toàn bộ ảnh trước khi hoàn tất báo cáo.',
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text(AppStringsVi.close),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text(AppStringsVi.syncPhotosAndSubmitButton),
              ),
            ],
          ),
        );
        if (confirmSync == true && mounted) {
          await _submitReport(forceSyncManualPhotos: true);
        }
      case ReportSubmissionOutcome.savedOfflinePendingSync:
        await showDialog<void>(
          context: context,
          builder: (BuildContext dialogContext) => AlertDialog(
            title: const Text(AppStringsVi.offlineSubmitDialogTitle),
            content: Text(
              result.messageVi ?? AppStringsVi.offlineSubmitSavedNotice,
            ),
            actions: <Widget>[
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text(AppStringsVi.understood),
              ),
            ],
          ),
        );
        if (mounted) {
          context.go('/home');
        }
      case ReportSubmissionOutcome.syncedOnline:
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.messageVi ?? 'Đã gửi báo cáo tuần tra thành công!',
            ),
          ),
        );
        ref.invalidate(patrolSummaryProvider(widget.patrolId));
        if (mounted) {
          context.go('/home');
        }
      case ReportSubmissionOutcome.syncFailedSavedLocally:
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.errorRed,
            content: Text(
              result.messageVi ?? AppStringsVi.syncErrorNetwork,
            ),
          ),
        );
        ref.invalidate(patrolSummaryProvider(widget.patrolId));
    }
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<PatrolSummaryEntity> summaryAsync =
        ref.watch(patrolSummaryProvider(widget.patrolId));
    final PatrolReportActionState actionState =
        ref.watch(patrolReportControllerProvider);
    final List<GpsPointEntity> gpsPoints =
        ref.watch(patrolGpsPointsStreamProvider(widget.patrolId)).value ??
            const <GpsPointEntity>[];
    final List<PatrolPhotoEntity> photos =
        ref.watch(patrolPhotosStreamProvider(widget.patrolId)).value ??
            const <PatrolPhotoEntity>[];
    final ReferenceRouteEntity? refRoute =
        ref.watch(activeReferenceRouteProvider);
    final List<ReferenceWaypointEntity> refWaypoints =
        ref.watch(activeReferenceWaypointsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStringsVi.screenSummaryTitle),
      ),
      body: summaryAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (Object error, StackTrace stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Text('Không thể tải dữ liệu tổng hợp tuần tra.'),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => context.go('/home'),
                  child: const Text(AppStringsVi.routeBackHomeButton),
                ),
              ],
            ),
          ),
        ),
        data: (PatrolSummaryEntity summary) {
          if (!_seededNote && summary.existingSummaryNote != null) {
            _summaryNoteCtrl.text = summary.existingSummaryNote!;
            _seededNote = true;
          }

          final List<MapTrackPoint> trackPoints = gpsPoints
              .map(
                (GpsPointEntity p) => MapTrackPoint(
                  latitude: p.latitude,
                  longitude: p.longitude,
                  segmentIndex: p.segmentIndex,
                  sequenceNo: p.sequenceNo,
                  timestamp: p.timestamp,
                  accuracyMeters: p.accuracy,
                ),
              )
              .toList(growable: false);

          final List<MapPhotoPin> photoPins = photos
              .map(
                (PatrolPhotoEntity ph) => MapPhotoPin(
                  id: ph.id,
                  latitude: ph.latitude,
                  longitude: ph.longitude,
                  capturedAt: ph.capturedAt,
                  note: ph.note,
                  localFilePath: ph.localFilePath,
                  syncStatus: ph.syncStatus.storageValue,
                ),
              )
              .toList(growable: false);

          return SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: <Widget>[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Tuyến: ${summary.routeCode}',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        if (summary.patrolName != null)
                          Text('Đợt tuần tra: ${summary.patrolName}'),
                        const SizedBox(height: 6),
                        Text('Kỹ thuật viên: ${summary.technicianName}'),
                        Text('Email: ${summary.technicianEmail}'),
                        Text(
                          'Bắt đầu: ${ViFormatters.formatIsoString(summary.startedAt)}',
                        ),
                        if (summary.endedAt != null)
                          Text(
                            'Kết thúc: ${ViFormatters.formatIsoString(summary.endedAt)}',
                          ),
                        const Divider(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            _SummaryMetric(
                              label: 'Quãng đường',
                              value: ViFormatters.formatDistance(
                                summary.totalDistanceM,
                              ),
                            ),
                            _SummaryMetric(
                              label: 'Thời gian',
                              value: ViFormatters.formatDuration(
                                summary.activeDurationSec,
                              ),
                            ),
                            _SummaryMetric(
                              label: 'Tọa độ GPS',
                              value: '${summary.gpsPointCount}',
                            ),
                            _SummaryMetric(
                              label: 'Ảnh chụp',
                              value: '${summary.photoCount}',
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 240,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: PatrolMapView(
                      referenceRoute: refRoute,
                      referenceWaypoints: refWaypoints,
                      trackPoints: trackPoints,
                      photoPins: photoPins,
                      showLegend: false,
                      smoothTrackPolyline: true,
                      onPhotoPinTap: (MapPhotoPin pin) {
                        for (final PatrolPhotoEntity ph in photos) {
                          if (ph.id == pin.id) {
                            _showPhotoPreviewDialog(context, ph);
                            break;
                          }
                        }
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Danh sách ảnh đã chụp (${photos.length})',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                if (photos.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(14),
                      child: Text('Không có ảnh chụp trong phiên tuần tra này.'),
                    ),
                  )
                else
                  ...photos.map((PatrolPhotoEntity photo) {
                    final File file = File(photo.localFilePath);
                    return Card(
                      child: ListTile(
                        onTap: () => _showPhotoPreviewDialog(context, photo),
                        leading: SizedBox(
                          width: 48,
                          height: 48,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: !photo.localFileDeleted && file.existsSync()
                                ? Image.file(file, fit: BoxFit.cover)
                                : const Icon(Icons.photo_outlined),
                          ),
                        ),
                        title: Text(
                          ViFormatters.formatDateTime(photo.capturedAt),
                        ),
                        subtitle: Text(
                          '${photo.latitude.toStringAsFixed(6)}, ${photo.longitude.toStringAsFixed(6)}'
                          '${photo.note != null ? ' • ${photo.note}' : ''}',
                        ),
                      ),
                    );
                  }),
                const SizedBox(height: 12),
                TextField(
                  controller: _summaryNoteCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: AppStringsVi.summaryNoteLabel,
                    hintText:
                        'Nhập tình trạng tuyến cáp, điểm bất thường hoặc ghi chú bàn giao...',
                  ),
                ),
                if (actionState.errorMessageVi != null) ...<Widget>[
                  const SizedBox(height: 10),
                  Text(
                    actionState.errorMessageVi!,
                    style: const TextStyle(
                      color: AppTheme.errorRed,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: actionState.isSubmitting ? null : _submitReport,
                  icon: actionState.isSubmitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.send_rounded),
                  label: Text(
                    actionState.isSubmitting
                        ? 'Đang gửi báo cáo...'
                        : AppStringsVi.submitReportButton,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: Theme.of(context).textTheme.bodyMedium),
        Text(
          value,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}
