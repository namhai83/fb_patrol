import 'package:drift/drift.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/security/secure_storage_service.dart';
import '../../domain/entities/technician_entity.dart';

class AuthLocalDatasource {
  AuthLocalDatasource({
    required AppDatabase database,
    required this._secureStorage,
  }) : _db = database;

  final AppDatabase _db;
  final SecureStorageService _secureStorage;

  Future<TechnicianEntity?> getActiveSession() async {
    final TechnicianSessionRow? row =
        await _db.technicianSessionDao.getActiveSession();
    return row != null ? _mapRow(row) : null;
  }

  Stream<TechnicianEntity?> watchActiveSession() {
    return _db.technicianSessionDao
        .watchActiveSession()
        .map((TechnicianSessionRow? row) => row != null ? _mapRow(row) : null);
  }

  Future<void> saveActiveSession(
    TechnicianEntity entity, {
    required String accessToken,
    String? refreshToken,
  }) async {
    await _secureStorage.saveAuthTokens(
      accessToken: accessToken,
      refreshToken: refreshToken,
    );
    if (entity.authProvider == 'direct') {
      await _secureStorage.saveDirectServerBearerToken(accessToken);
    }

    await _db.technicianSessionDao.upsertActiveSession(
      TechnicianSessionsCompanion.insert(
        technicianId: entity.technicianId,
        technicianEmail: entity.technicianEmail,
        technicianName: entity.technicianName,
        authProvider: Value<String>(entity.authProvider),
        tokenExpiresAt: Value<String?>(
          entity.tokenExpiresAt?.toUtc().toIso8601String(),
        ),
        lastOnlineAuthAt: entity.lastOnlineAuthAt.toUtc().toIso8601String(),
        isActive: const Value<int>(1),
        createdAt: entity.createdAt.toUtc().toIso8601String(),
        updatedAt: entity.updatedAt.toUtc().toIso8601String(),
      ),
    );
  }

  Future<void> updateTokensAfterRefresh({
    required String technicianId,
    required String authProvider,
    required String accessToken,
    String? refreshToken,
    DateTime? expiresAt,
  }) async {
    await _secureStorage.saveAuthTokens(
      accessToken: accessToken,
      refreshToken: refreshToken,
    );
    if (authProvider == 'direct') {
      await _secureStorage.saveDirectServerBearerToken(accessToken);
    }
    final String now = DateTime.now().toUtc().toIso8601String();
    await _db.technicianSessionDao.updateTokenExpiry(
      technicianId: technicianId,
      tokenExpiresAt: expiresAt?.toUtc().toIso8601String(),
      lastOnlineAuthAt: now,
      updatedAt: now,
    );
  }

  Future<String?> readRefreshToken() => _secureStorage.readRefreshToken();

  Future<String?> readAccessToken() => _secureStorage.readAccessToken();

  Future<bool> hasUnsyncedData() async {
    final int pendingSessions =
        await _db.patrolSessionDao.countAllPendingOrFailed();
    if (pendingSessions > 0) return true;
    final int pendingGps = await _db.gpsPointDao.countAllPendingOrFailed();
    if (pendingGps > 0) return true;
    final int pendingPhotos =
        await _db.patrolPhotoDao.countAllPendingOrFailed();
    if (pendingPhotos > 0) return true;
    final int pendingReports =
        await _db.patrolReportDao.countAllPendingOrFailed();
    if (pendingReports > 0) return true;
    final int pendingOutbox = await _db.syncOutboxDao.countActiveOutboxTasks();
    return pendingOutbox > 0;
  }

  Future<void> clearActiveSession() async {
    final TechnicianSessionRow? current =
        await _db.technicianSessionDao.getActiveSession();
    final String? currentAccess = await _secureStorage.readAccessToken();
    final String? currentDirect =
        await _secureStorage.readDirectServerBearerToken();

    await _db.technicianSessionDao.deactivateAllSessions(
      updatedAt: DateTime.now().toUtc().toIso8601String(),
    );
    await _secureStorage.clearAuthTokens();
    if (current?.authProvider == 'direct' &&
        currentAccess != null &&
        currentDirect == currentAccess) {
      await _secureStorage.saveDirectServerBearerToken(null);
    }
  }

  TechnicianEntity _mapRow(TechnicianSessionRow row) {
    final DateTime now = DateTime.now().toUtc();
    return TechnicianEntity(
      technicianId: row.technicianId,
      technicianEmail: row.technicianEmail,
      technicianName: row.technicianName,
      authProvider: row.authProvider,
      tokenExpiresAt: row.tokenExpiresAt != null
          ? DateTime.tryParse(row.tokenExpiresAt!)?.toUtc()
          : null,
      lastOnlineAuthAt:
          DateTime.tryParse(row.lastOnlineAuthAt)?.toUtc() ?? now,
      isActive: row.isActive == 1,
      createdAt: DateTime.tryParse(row.createdAt)?.toUtc() ?? now,
      updatedAt: DateTime.tryParse(row.updatedAt)?.toUtc() ?? now,
    );
  }
}
