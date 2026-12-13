import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:fiber_patrol/core/constants/app_strings_vi.dart';
import 'package:fiber_patrol/core/database/app_database.dart';
import 'package:fiber_patrol/core/database/connection/database_connection.dart';
import 'package:fiber_patrol/core/network/connectivity_monitor.dart';
import 'package:fiber_patrol/core/sync/application/sync_coordinator.dart';
import 'package:fiber_patrol/core/sync/domain/entities/sync_models.dart';
import 'package:fiber_patrol/core/sync/domain/repositories/i_sync_repository.dart';
import 'package:fiber_patrol/core/sync/presentation/providers/sync_providers.dart';
import 'package:fiber_patrol/core/theme/app_theme.dart';
import 'package:fiber_patrol/features/map/presentation/providers/map_overlay_provider.dart';
import 'package:fiber_patrol/features/report/data/repositories/report_repository_impl.dart';
import 'package:fiber_patrol/features/report/domain/entities/patrol_summary_entity.dart';
import 'package:fiber_patrol/features/report/presentation/screens/patrol_history_screen.dart';
import 'package:fiber_patrol/features/report/presentation/screens/patrol_summary_screen.dart';
import 'package:fiber_patrol/features/settings/presentation/screens/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeConnectivityMonitor extends ConnectivityMonitor {
  _FakeConnectivityMonitor(this.online);

  bool online;

  @override
  Future<bool> hasNetworkTransportNow() async => online;

  @override
  Stream<bool> watchHasNetworkTransport() => Stream<bool>.value(online);
}

class _FakeSyncRepository implements ISyncRepository {
  int submitCount = 0;
  int photoUploadCount = 0;

  @override
  Future<bool> pingServer() async => true;

  @override
  Future<void> upsertPatrolSession(PatrolSessionEntity session) async {}

  @override
  Future<SyncBatchResult> pushGpsPointsBatch({
    required String patrolId,
    required List<GpsPointEntity> points,
  }) async {
    return SyncBatchResult(
      patrolId: patrolId,
      acceptedIds: points.map((GpsPointEntity p) => p.id).toList(),
      duplicateIds: const <String>[],
    );
  }

  @override
  Future<String> uploadPhoto({
    required PatrolPhotoEntity photo,
    void Function(int sentBytes, int totalBytes)? onProgress,
  }) async {
    photoUploadCount++;
    return 'remote/${photo.id}.jpg';
  }

  @override
  Future<ReportSubmitResult> submitCompletedReport({
    required PatrolReportPayload payload,
  }) async {
    submitCount++;
    return ReportSubmitResult(
      patrolId: payload.patrolId,
      reportId: payload.id,
      status: 'completed',
      serverReportCode: 'RPT-${payload.patrolId}',
      ingestedAt: DateTime.now().toUtc(),
    );
  }
}

class _NoopTileProvider extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    return const AssetImage('assets/icons/marker_pole.png');
  }
}

Future<void> _seedPatrolWithPhoto(
  AppDatabase db, {
  required String patrolId,
  required String photoPath,
}) async {
  const String now = '2026-12-03T01:00:00.000Z';
  await db.patrolSessionDao.insertSession(
    PatrolSessionsCompanion.insert(
      id: patrolId,
      technicianId: 'tech-1',
      technicianEmail: 'ktv@vnpt.vn',
      technicianName: 'Nguyễn Văn A',
      routeCode: 'TUYEN-Q1-09',
      patrolName: 'Tuần tra sáng',
      status: const Value<String>('ended_local'),
      startedAt: now,
      endedAt: const Value<String>(now),
      activeDurationSec: const Value<int>(1800),
      totalDistanceM: const Value<double>(2500.0),
      createdAt: now,
      updatedAt: now,
    ),
  );
  await db.gpsPointDao.insertPointAndUpdatePatrol(
    point: GpsPointsCompanion.insert(
      id: 'pt-$patrolId-1',
      patrolId: patrolId,
      latitude: 10.776889,
      longitude: 106.700806,
      timestamp: now,
      sequenceNo: 1,
      createdAt: now,
    ),
    deltaDistanceM: 0,
    activeDurationSec: 1800,
    updatedAt: now,
  );
  await db.patrolPhotoDao.insertPhoto(
    PatrolPhotosCompanion.insert(
      id: 'ph-$patrolId-1',
      patrolId: patrolId,
      localFilePath: photoPath,
      fileName: 'ph-1.jpg',
      fileSizeBytes: 12,
      fileSha256: 'a' * 64,
      latitude: 10.776889,
      longitude: 106.700806,
      capturedAt: now,
      watermarkText: '10.776889, 106.700806',
      createdAt: now,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
  });

  test(
    'ReportRepositoryImpl: manual mode blocks online submit until confirmed, then syncs photos + report',
    () async {
      final AppDatabase db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);

      final Directory tempDir =
          await Directory.systemTemp.createTemp('fp_report_test_');
      addTearDown(() => tempDir.delete(recursive: true));
      final File photoFile = File('${tempDir.path}/ph-1.jpg')
        ..writeAsBytesSync(<int>[1, 2, 3, 4]);

      await db.appSettingsDao.updateSettings(
        photoSyncMode: 'manual',
        updatedAt: '2026-12-03T00:00:00Z',
      );
      await _seedPatrolWithPhoto(db, patrolId: 'p1', photoPath: photoFile.path);

      final _FakeConnectivityMonitor net = _FakeConnectivityMonitor(true);
      final _FakeSyncRepository syncRepo = _FakeSyncRepository();
      final SyncCoordinator coordinator = SyncCoordinator(
        database: db,
        syncRepositoryProvider: () => syncRepo,
        onRefreshSession: () async => true,
        connectivityMonitor: net,
      );
      final ReportRepositoryImpl repo = ReportRepositoryImpl(
        database: db,
        connectivityMonitor: net,
        syncCoordinator: coordinator,
      );

      final PatrolSummaryEntity summary =
          await repo.buildSummaryForPatrol('p1');
      expect(summary.gpsPointCount, 1);
      expect(summary.photoCount, 1);
      expect(summary.pendingPhotoCount, 1);

      final ReportSubmissionResult firstAttempt = await repo.submitReport(
        patrolId: 'p1',
        summaryNote: 'Tuyến ổn định',
      );
      expect(
        firstAttempt.outcome,
        ReportSubmissionOutcome.requiresManualPhotoSyncConfirmation,
      );
      expect(firstAttempt.pendingPhotoCount, 1);

      final ReportSubmissionResult secondAttempt = await repo.submitReport(
        patrolId: 'p1',
        summaryNote: 'Tuyến ổn định',
        forceSyncManualPhotos: true,
      );
      expect(secondAttempt.outcome, ReportSubmissionOutcome.syncedOnline);
      expect(syncRepo.photoUploadCount, 1);
      expect(syncRepo.submitCount, 1);
      expect(photoFile.existsSync(), isTrue);
    },
  );

  test(
    'ReportRepositoryImpl: offline submit saves report + outbox locally without dropping photos',
    () async {
      final AppDatabase db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);

      await db.appSettingsDao.updateSettings(
        photoSyncMode: 'manual',
        updatedAt: '2026-12-03T00:00:00Z',
      );
      await _seedPatrolWithPhoto(
        db,
        patrolId: 'p2',
        photoPath: '/tmp/nonexistent.jpg',
      );

      final _FakeConnectivityMonitor net = _FakeConnectivityMonitor(false);
      final _FakeSyncRepository syncRepo = _FakeSyncRepository();
      final SyncCoordinator coordinator = SyncCoordinator(
        database: db,
        syncRepositoryProvider: () => syncRepo,
        onRefreshSession: () async => true,
        connectivityMonitor: net,
      );
      final ReportRepositoryImpl repo = ReportRepositoryImpl(
        database: db,
        connectivityMonitor: net,
        syncCoordinator: coordinator,
      );

      final ReportSubmissionResult result = await repo.submitReport(
        patrolId: 'p2',
        summaryNote: 'Mất sóng khu vực đèo',
      );
      expect(result.outcome, ReportSubmissionOutcome.savedOfflinePendingSync);
      expect(result.report?.syncStatus, 'pending');
      expect(syncRepo.submitCount, 0);
    },
  );

  testWidgets(
    'M5 PatrolSummaryScreen renders Vietnamese summary and submit button',
    (WidgetTester tester) async {
      final AppDatabase db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await _seedPatrolWithPhoto(
        db,
        patrolId: 'p-ui-1',
        photoPath: '/tmp/missing_ui.jpg',
      );

      await tester.pumpWidget(
        ProviderScope(
          retry: (int _, Object _) => null,
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            connectivityMonitorProvider.overrideWithValue(
              _FakeConnectivityMonitor(true),
            ),
            syncRepositoryProvider.overrideWithValue(_FakeSyncRepository()),
            offlineTileProviderProvider.overrideWithValue(_NoopTileProvider()),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const PatrolSummaryScreen(patrolId: 'p-ui-1'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(AppStringsVi.screenSummaryTitle), findsOneWidget);
      expect(find.text('Tuyến: TUYEN-Q1-09'), findsOneWidget);
      await tester.dragFrom(const Offset(50, 120), const Offset(0, -500));
      await tester.pumpAndSettle();
      expect(find.text(AppStringsVi.submitReportButton), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
    },
  );

  testWidgets(
    'M5 SettingsScreen renders Vietnamese adapter and GPS settings',
    (WidgetTester tester) async {
      final AppDatabase db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);

      await tester.pumpWidget(
        ProviderScope(
          retry: (int _, Object _) => null,
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            connectivityMonitorProvider.overrideWithValue(
              _FakeConnectivityMonitor(true),
            ),
            syncRepositoryProvider.overrideWithValue(_FakeSyncRepository()),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const SettingsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(AppStringsVi.screenSettingsTitle), findsOneWidget);
      expect(find.text(AppStringsVi.adapterSupabaseLabel), findsOneWidget);
      expect(find.text(AppStringsVi.adapterDirectLabel), findsOneWidget);
      expect(find.text(AppStringsVi.testConnectionButton), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
    },
  );

  testWidgets(
    'M5 PatrolHistoryScreen renders Vietnamese history screen',
    (WidgetTester tester) async {
      final AppDatabase db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);

      await tester.pumpWidget(
        ProviderScope(
          retry: (int _, Object _) => null,
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            connectivityMonitorProvider.overrideWithValue(
              _FakeConnectivityMonitor(true),
            ),
            syncRepositoryProvider.overrideWithValue(_FakeSyncRepository()),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const PatrolHistoryScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(AppStringsVi.screenHistoryTitle), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
    },
  );
}
