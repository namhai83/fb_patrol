// ignore_for_file: recursive_getters

import 'package:drift/drift.dart';

@DataClassName('AppSettingsRow')
class AppSettings extends Table {
  IntColumn get id =>
      integer().withDefault(const Constant(1)).check(id.equals(1))();
  TextColumn get syncAdapterMode => text()
      .withDefault(const Constant('supabase_staging'))
      .check(
        syncAdapterMode.isIn(const <String>[
          'supabase_staging',
          'direct_server',
        ]),
      )();
  TextColumn get directServerBaseUrl => text().nullable()();
  IntColumn get gpsIntervalSec => integer()
      .withDefault(const Constant(10))
      .check(gpsIntervalSec.isBiggerOrEqualValue(1))();
  RealColumn get gpsDistanceFilterM => real()
      .withDefault(const Constant(15.0))
      .check(gpsDistanceFilterM.isBiggerOrEqualValue(0.0))();
  TextColumn get photoSyncMode => text()
      .withDefault(const Constant('auto'))
      .check(photoSyncMode.isIn(const <String>['auto', 'manual']))();
  TextColumn get updatedAt => text()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}
