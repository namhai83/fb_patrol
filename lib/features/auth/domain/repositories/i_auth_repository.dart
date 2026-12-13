import '../entities/technician_entity.dart';

/// Giao diện kho lưu trữ xác thực Offline-First (Pure Dart).
abstract interface class IAuthRepository {
  Future<TechnicianEntity> login({
    required String email,
    required String password,
  });

  Future<TechnicianEntity?> restoreOfflineSession();

  Future<bool> refreshSession();

  Future<bool> hasUnsyncedData();

  Future<void> logout({bool force = false});

  Stream<TechnicianEntity?> watchActiveTechnician();
}
