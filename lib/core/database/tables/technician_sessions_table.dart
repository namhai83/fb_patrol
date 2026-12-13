// ignore_for_file: recursive_getters

import 'package:drift/drift.dart';

@DataClassName('TechnicianSessionRow')
@TableIndex(name: 'idx_tech_sessions_active', columns: {#isActive})
class TechnicianSessions extends Table {
  TextColumn get technicianId => text()();
  TextColumn get technicianEmail => text()();
  TextColumn get technicianName => text()();
  TextColumn get authProvider => text()
      .withDefault(const Constant('supabase'))
      .check(authProvider.isIn(const <String>['supabase', 'direct']))();
  TextColumn get tokenExpiresAt => text().nullable()();
  TextColumn get lastOnlineAuthAt => text()();
  IntColumn get isActive => integer()
      .withDefault(const Constant(1))
      .check(isActive.isIn(const <int>[0, 1]))();
  TextColumn get createdAt => text()();
  TextColumn get updatedAt => text()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{technicianId};
}
