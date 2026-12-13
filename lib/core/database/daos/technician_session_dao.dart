import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables/technician_sessions_table.dart';

part 'technician_session_dao.g.dart';

@DriftAccessor(tables: <Type>[TechnicianSessions])
class TechnicianSessionDao extends DatabaseAccessor<AppDatabase>
    with _$TechnicianSessionDaoMixin {
  TechnicianSessionDao(super.attachedDatabase);

  Stream<TechnicianSessionRow?> watchActiveSession() {
    return (select(technicianSessions)
          ..where((TechnicianSessions t) => t.isActive.equals(1))
          ..limit(1))
        .watchSingleOrNull();
  }

  Future<TechnicianSessionRow?> getActiveSession() {
    return (select(technicianSessions)
          ..where((TechnicianSessions t) => t.isActive.equals(1))
          ..limit(1))
        .getSingleOrNull();
  }

  Future<TechnicianSessionRow?> findById(String technicianId) {
    return (select(technicianSessions)
          ..where((TechnicianSessions t) => t.technicianId.equals(technicianId))
          ..limit(1))
        .getSingleOrNull();
  }

  Future<void> upsertActiveSession(TechnicianSessionsCompanion companion) {
    return transaction(() async {
      final String updatedAt = companion.updatedAt.present
          ? companion.updatedAt.value
          : DateTime.now().toUtc().toIso8601String();
      await (update(technicianSessions)
            ..where((TechnicianSessions t) => t.isActive.equals(1)))
          .write(
        TechnicianSessionsCompanion(
          isActive: const Value<int>(0),
          updatedAt: Value<String>(updatedAt),
        ),
      );
      await into(technicianSessions).insertOnConflictUpdate(
        companion.copyWith(isActive: const Value<int>(1)),
      );
    });
  }

  Future<int> updateTokenExpiry({
    required String technicianId,
    required String? tokenExpiresAt,
    required String lastOnlineAuthAt,
    required String updatedAt,
  }) {
    return (update(technicianSessions)
          ..where((TechnicianSessions t) => t.technicianId.equals(technicianId)))
        .write(
      TechnicianSessionsCompanion(
        tokenExpiresAt: Value<String?>(tokenExpiresAt),
        lastOnlineAuthAt: Value<String>(lastOnlineAuthAt),
        updatedAt: Value<String>(updatedAt),
      ),
    );
  }

  Future<int> deactivateAllSessions({required String updatedAt}) {
    return (update(technicianSessions)
          ..where((TechnicianSessions t) => t.isActive.equals(1)))
        .write(
      TechnicianSessionsCompanion(
        isActive: const Value<int>(0),
        updatedAt: Value<String>(updatedAt),
      ),
    );
  }

  Future<int> deleteSession(String technicianId) {
    return (delete(technicianSessions)
          ..where((TechnicianSessions t) => t.technicianId.equals(technicianId)))
        .go();
  }
}
