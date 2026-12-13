import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables/app_settings_table.dart';

part 'app_settings_dao.g.dart';

@DriftAccessor(tables: <Type>[AppSettings])
class AppSettingsDao extends DatabaseAccessor<AppDatabase>
    with _$AppSettingsDaoMixin {
  AppSettingsDao(super.attachedDatabase);

  Future<void> ensureSeeded() async {
    final String now = DateTime.now().toUtc().toIso8601String();
    await into(appSettings).insert(
      AppSettingsCompanion.insert(
        id: const Value<int>(1),
        syncAdapterMode: const Value<String>('supabase_staging'),
        gpsIntervalSec: const Value<int>(10),
        gpsDistanceFilterM: const Value<double>(15.0),
        photoSyncMode: const Value<String>('auto'),
        updatedAt: now,
      ),
      mode: InsertMode.insertOrIgnore,
    );
  }

  Future<AppSettingsRow> getSettings() async {
    final AppSettingsRow? existing = await (select(appSettings)
          ..where((AppSettings t) => t.id.equals(1)))
        .getSingleOrNull();
    if (existing != null) {
      return existing;
    }
    await ensureSeeded();
    return (select(appSettings)..where((AppSettings t) => t.id.equals(1)))
        .getSingle();
  }

  Stream<AppSettingsRow> watchSettings() {
    return (select(appSettings)..where((AppSettings t) => t.id.equals(1)))
        .watchSingleOrNull()
        .asyncMap((AppSettingsRow? row) async {
          if (row != null) return row;
          return getSettings();
        });
  }

  Future<AppSettingsRow> updateSettings({
    String? syncAdapterMode,
    String? directServerBaseUrl,
    bool clearDirectServerBaseUrl = false,
    int? gpsIntervalSec,
    double? gpsDistanceFilterM,
    String? photoSyncMode,
    required String updatedAt,
  }) async {
    await ensureSeeded();
    await (update(appSettings)..where((AppSettings t) => t.id.equals(1))).write(
      AppSettingsCompanion(
        syncAdapterMode: syncAdapterMode != null
            ? Value<String>(syncAdapterMode)
            : const Value<String>.absent(),
        directServerBaseUrl: clearDirectServerBaseUrl
            ? const Value<String?>(null)
            : (directServerBaseUrl != null
                  ? Value<String?>(directServerBaseUrl)
                  : const Value<String?>.absent()),
        gpsIntervalSec: gpsIntervalSec != null
            ? Value<int>(gpsIntervalSec)
            : const Value<int>.absent(),
        gpsDistanceFilterM: gpsDistanceFilterM != null
            ? Value<double>(gpsDistanceFilterM)
            : const Value<double>.absent(),
        photoSyncMode: photoSyncMode != null
            ? Value<String>(photoSyncMode)
            : const Value<String>.absent(),
        updatedAt: Value<String>(updatedAt),
      ),
    );
    return getSettings();
  }
}
