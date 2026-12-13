import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables/sync_outbox_table.dart';

part 'sync_outbox_dao.g.dart';

@DriftAccessor(tables: <Type>[SyncOutbox])
class SyncOutboxDao extends DatabaseAccessor<AppDatabase>
    with _$SyncOutboxDaoMixin {
  SyncOutboxDao(super.attachedDatabase);

  Future<void> enqueueTask(SyncOutboxCompanion task) {
    return transaction(() async {
      final String patrolId = task.patrolId.value;
      final String entityType = task.entityType.value;
      final String entityId = task.entityId.value;
      final SyncOutboxRow? existing = await (select(syncOutbox)
            ..where(
              (SyncOutbox t) =>
                  t.patrolId.equals(patrolId) &
                  t.entityType.equals(entityType) &
                  t.entityId.equals(entityId) &
                  t.status.isIn(const <String>[
                    'pending',
                    'in_progress',
                    'failed',
                  ]),
            )
            ..limit(1))
          .getSingleOrNull();

      if (existing != null) {
        if (existing.status == 'failed') {
          await (update(syncOutbox)
                ..where((SyncOutbox t) => t.id.equals(existing.id)))
              .write(
            SyncOutboxCompanion(
              status: const Value<String>('pending'),
              retryCount: const Value<int>(0),
              lastError: const Value<String?>(null),
              nextRetryAt: const Value<String?>(null),
              updatedAt: task.updatedAt,
            ),
          );
        }
        return;
      }

      await into(syncOutbox).insert(task);
    });
  }

  Future<List<SyncOutboxRow>> getDispatchableTasks({
    required String nowUtcIso,
    bool includeFailed = false,
  }) {
    final List<String> allowedStatuses = includeFailed
        ? const <String>['pending', 'failed']
        : const <String>['pending'];
    return (select(syncOutbox)
          ..where(
            (SyncOutbox t) =>
                t.status.isIn(allowedStatuses) &
                (t.nextRetryAt.isNull() |
                    t.nextRetryAt.isSmallerOrEqualValue(nowUtcIso)),
          )
          ..orderBy(<OrderingTerm Function(SyncOutbox)>[
            (SyncOutbox t) => OrderingTerm.asc(t.createdAt),
          ]))
        .get();
  }

  Future<List<SyncOutboxRow>> getTasksForPatrol(String patrolId) {
    return (select(syncOutbox)
          ..where((SyncOutbox t) => t.patrolId.equals(patrolId))
          ..orderBy(<OrderingTerm Function(SyncOutbox)>[
            (SyncOutbox t) => OrderingTerm.asc(t.createdAt),
          ]))
        .get();
  }

  Stream<List<SyncOutboxRow>> watchActiveTasks() {
    return (select(syncOutbox)
          ..where(
            (SyncOutbox t) => t.status.isIn(const <String>[
              'pending',
              'in_progress',
              'failed',
            ]),
          )
          ..orderBy(<OrderingTerm Function(SyncOutbox)>[
            (SyncOutbox t) => OrderingTerm.asc(t.createdAt),
          ]))
        .watch();
  }

  Future<int> countActiveOutboxTasks() async {
    final Expression<int> countExp = syncOutbox.id.count();
    final TypedResult row = await (selectOnly(syncOutbox)
          ..addColumns(<Expression<Object>>[countExp])
          ..where(
            syncOutbox.status.isIn(const <String>[
              'pending',
              'in_progress',
              'failed',
            ]),
          ))
        .getSingle();
    return row.read(countExp) ?? 0;
  }

  Future<bool> hasOutboxEntityForPatrol({
    required String patrolId,
    required String entityType,
    bool includeFailed = true,
  }) async {
    final List<String> statuses = includeFailed
        ? const <String>['pending', 'in_progress', 'failed']
        : const <String>['pending', 'in_progress'];
    final SyncOutboxRow? row = await (select(syncOutbox)
          ..where(
            (SyncOutbox t) =>
                t.patrolId.equals(patrolId) &
                t.entityType.equals(entityType) &
                t.status.isIn(statuses),
          )
          ..limit(1))
        .getSingleOrNull();
    return row != null;
  }

  Future<SyncOutboxRow?> claimTask(
    String id, {
    required String updatedAt,
    bool includeFailed = false,
  }) {
    final List<String> statuses = includeFailed
        ? const <String>['pending', 'failed']
        : const <String>['pending'];
    return transaction(() async {
      final SyncOutboxRow? row = await (select(syncOutbox)
            ..where(
              (SyncOutbox t) =>
                  t.id.equals(id) & t.status.isIn(statuses),
            ))
          .getSingleOrNull();
      if (row == null) return null;

      await (update(syncOutbox)..where((SyncOutbox t) => t.id.equals(id)))
          .write(
        SyncOutboxCompanion(
          status: const Value<String>('in_progress'),
          updatedAt: Value<String>(updatedAt),
        ),
      );
      return row.copyWith(status: 'in_progress', updatedAt: updatedAt);
    });
  }

  Future<int> markDone(String id, {required String updatedAt}) {
    return (update(syncOutbox)..where((SyncOutbox t) => t.id.equals(id))).write(
      SyncOutboxCompanion(
        status: const Value<String>('done'),
        lastError: const Value<String?>(null),
        nextRetryAt: const Value<String?>(null),
        updatedAt: Value<String>(updatedAt),
      ),
    );
  }

  Future<int> markDoneForPatrolAndType({
    required String patrolId,
    required String entityType,
    required String updatedAt,
    String? entityId,
    bool includeFailed = true,
  }) {
    final List<String> statuses = includeFailed
        ? const <String>['pending', 'in_progress', 'failed']
        : const <String>['pending', 'in_progress'];
    return (update(syncOutbox)
          ..where((SyncOutbox t) {
            Expression<bool> predicate = t.patrolId.equals(patrolId) &
                t.entityType.equals(entityType) &
                t.status.isIn(statuses);
            if (entityId != null) {
              predicate = predicate & t.entityId.equals(entityId);
            }
            return predicate;
          }))
        .write(
      SyncOutboxCompanion(
        status: const Value<String>('done'),
        lastError: const Value<String?>(null),
        nextRetryAt: const Value<String?>(null),
        updatedAt: Value<String>(updatedAt),
      ),
    );
  }

  Future<int> markFailed({
    required String id,
    required int retryCount,
    required String? nextRetryAt,
    required String lastError,
    required String updatedAt,
  }) {
    return (update(syncOutbox)..where((SyncOutbox t) => t.id.equals(id))).write(
      SyncOutboxCompanion(
        status: const Value<String>('failed'),
        retryCount: Value<int>(retryCount),
        nextRetryAt: Value<String?>(nextRetryAt),
        lastError: Value<String?>(lastError),
        updatedAt: Value<String>(updatedAt),
      ),
    );
  }

  Future<int> markPendingRetry({
    required String id,
    required int retryCount,
    required String? nextRetryAt,
    required String? lastError,
    required String updatedAt,
  }) {
    return (update(syncOutbox)..where((SyncOutbox t) => t.id.equals(id))).write(
      SyncOutboxCompanion(
        status: const Value<String>('pending'),
        retryCount: Value<int>(retryCount),
        nextRetryAt: Value<String?>(nextRetryAt),
        lastError: Value<String?>(lastError),
        updatedAt: Value<String>(updatedAt),
      ),
    );
  }

  Future<int> resetStuckInProgressToPending({required String updatedAt}) {
    return (update(syncOutbox)
          ..where((SyncOutbox t) => t.status.equals('in_progress')))
        .write(
      SyncOutboxCompanion(
        status: const Value<String>('pending'),
        updatedAt: Value<String>(updatedAt),
      ),
    );
  }
}
