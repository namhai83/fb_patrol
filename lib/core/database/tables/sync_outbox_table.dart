// ignore_for_file: recursive_getters

import 'package:drift/drift.dart';

import 'patrol_sessions_table.dart';

@DataClassName('SyncOutboxRow')
@TableIndex(
  name: 'idx_outbox_dispatch',
  columns: <Object>{#status, #nextRetryAt, #createdAt},
)
@TableIndex(
  name: 'idx_outbox_patrol',
  columns: <Object>{#patrolId, #entityType, #status},
)
class SyncOutbox extends Table {
  TextColumn get id => text()();
  TextColumn get entityType => text().check(
        entityType.isIn(const <String>[
          'patrol_start',
          'gps_batch',
          'photo',
          'patrol_complete',
        ]),
      )();
  TextColumn get entityId => text()();
  TextColumn get patrolId => text()
      .references(PatrolSessions, #id, onDelete: KeyAction.cascade)();
  IntColumn get retryCount => integer()
      .withDefault(const Constant(0))
      .check(retryCount.isBiggerOrEqualValue(0))();
  TextColumn get nextRetryAt => text().nullable()();
  TextColumn get status => text()
      .withDefault(const Constant('pending'))
      .check(
        status.isIn(const <String>[
          'pending',
          'in_progress',
          'done',
          'failed',
        ]),
      )();
  TextColumn get lastError => text().nullable()();
  TextColumn get createdAt => text()();
  TextColumn get updatedAt => text()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}
