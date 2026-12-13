import 'package:drift/drift.dart';

import 'daos/app_settings_dao.dart';
import 'daos/gps_point_dao.dart';
import 'daos/patrol_photo_dao.dart';
import 'daos/patrol_report_dao.dart';
import 'daos/patrol_session_dao.dart';
import 'daos/reference_route_dao.dart';
import 'daos/sync_outbox_dao.dart';
import 'daos/technician_session_dao.dart';
import 'tables/app_settings_table.dart';
import 'tables/gps_points_table.dart';
import 'tables/patrol_photos_table.dart';
import 'tables/patrol_reports_table.dart';
import 'tables/patrol_sessions_table.dart';
import 'tables/reference_routes_table.dart';
import 'tables/reference_waypoints_table.dart';
import 'tables/sync_outbox_table.dart';
import 'tables/technician_sessions_table.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: <Type>[
    TechnicianSessions,
    AppSettings,
    ReferenceRoutes,
    ReferenceWaypoints,
    PatrolSessions,
    GpsPoints,
    PatrolPhotos,
    PatrolReports,
    SyncOutbox,
  ],
  daos: <Type>[
    TechnicianSessionDao,
    AppSettingsDao,
    ReferenceRouteDao,
    PatrolSessionDao,
    GpsPointDao,
    PatrolPhotoDao,
    PatrolReportDao,
    SyncOutboxDao,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  factory AppDatabase.forTesting(QueryExecutor executor) {
    return AppDatabase(executor);
  }

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await m.createAll();
          await customStatement('''
            INSERT OR IGNORE INTO app_settings (
              id, sync_adapter_mode, gps_interval_sec, gps_distance_filter_m,
              photo_sync_mode, updated_at
            ) VALUES (
              1, 'supabase_staging', 10, 15.0, 'auto',
              strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
            );
          ''');
        },
        onUpgrade: (Migrator m, int from, int to) async {},
        beforeOpen: (OpeningDetails details) async {
          await applyStandardPragmas();
        },
      );

  /// Áp dụng các PRAGMA SQLite bắt buộc cho chế độ WAL và toàn vẹn khóa ngoại.
  Future<void> applyStandardPragmas() async {
    await customStatement('PRAGMA busy_timeout = 5000;');
    await customStatement('PRAGMA foreign_keys = ON;');
    await customStatement('PRAGMA journal_mode = WAL;');
    await customStatement('PRAGMA synchronous = NORMAL;');
    await customStatement('PRAGMA temp_store = MEMORY;');
  }

  /// Bước 1 khôi phục sau Crash / OS Kill: đưa các bản ghi kẹt `'syncing'` / `'in_progress'`
  /// trở về `'pending'` để đồng bộ an toàn mà không mất dữ liệu.
  Future<void> resetAllStuckSyncStates({String? updatedAt}) async {
    final String now = updatedAt ?? DateTime.now().toUtc().toIso8601String();
    await transaction(() async {
      await gpsPointDao.resetStuckSyncingToPending();
      await patrolPhotoDao.resetStuckSyncingToPending();
      await patrolReportDao.resetStuckSyncingToPending();
      await patrolSessionDao.resetStuckSyncingToPending(updatedAt: now);
      await syncOutboxDao.resetStuckInProgressToPending(updatedAt: now);
    });
  }
}
