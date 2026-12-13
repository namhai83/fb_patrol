import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/sync_modes.dart';
import '../../../../core/sync/presentation/providers/sync_providers.dart';
import '../../data/repositories/settings_repository_impl.dart';
import '../../domain/entities/app_settings_entity.dart';

class SettingsActionState {
  const SettingsActionState({
    this.isSaving = false,
    this.isTestingConnection = false,
    this.statusMessageVi,
    this.errorMessageVi,
    this.connectionOk,
  });

  final bool isSaving;
  final bool isTestingConnection;
  final String? statusMessageVi;
  final String? errorMessageVi;
  final bool? connectionOk;

  SettingsActionState copyWith({
    bool? isSaving,
    bool? isTestingConnection,
    String? statusMessageVi,
    bool clearStatus = false,
    String? errorMessageVi,
    bool clearError = false,
    bool? connectionOk,
    bool clearConnectionOk = false,
  }) {
    return SettingsActionState(
      isSaving: isSaving ?? this.isSaving,
      isTestingConnection: isTestingConnection ?? this.isTestingConnection,
      statusMessageVi:
          clearStatus ? null : (statusMessageVi ?? this.statusMessageVi),
      errorMessageVi:
          clearError ? null : (errorMessageVi ?? this.errorMessageVi),
      connectionOk:
          clearConnectionOk ? null : (connectionOk ?? this.connectionOk),
    );
  }
}

class SettingsController extends Notifier<SettingsActionState> {
  @override
  SettingsActionState build() => const SettingsActionState();

  Future<bool> saveGpsParams({
    required int gpsIntervalSec,
    required double gpsDistanceFilterM,
  }) async {
    state = state.copyWith(isSaving: true, clearError: true, clearStatus: true);
    try {
      await ref.read(settingsRepositoryProvider).updateGpsParams(
            gpsIntervalSec: gpsIntervalSec,
            gpsDistanceFilterM: gpsDistanceFilterM,
          );
      if (!ref.mounted) return true;
      state = state.copyWith(
        isSaving: false,
        statusMessageVi: 'Đã lưu cấu hình chu kỳ GPS.',
      );
      return true;
    } on ArgumentError catch (e) {
      if (!ref.mounted) return false;
      state = state.copyWith(
        isSaving: false,
        errorMessageVi: e.message?.toString() ?? 'Tham số GPS không hợp lệ.',
      );
      return false;
    } catch (_) {
      if (!ref.mounted) return false;
      state = state.copyWith(
        isSaving: false,
        errorMessageVi: 'Không thể lưu cấu hình GPS.',
      );
      return false;
    }
  }

  Future<void> setPhotoSyncMode(PhotoSyncMode mode) async {
    state = state.copyWith(isSaving: true, clearError: true, clearStatus: true);
    try {
      await ref.read(settingsRepositoryProvider).updatePhotoSyncMode(mode);
      if (!ref.mounted) return;
      state = state.copyWith(
        isSaving: false,
        statusMessageVi: mode == PhotoSyncMode.auto
            ? 'Đã chuyển sang chế độ đồng bộ ảnh tự động.'
            : 'Đã chuyển sang chế độ đồng bộ ảnh thủ công.',
      );
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isSaving: false,
        errorMessageVi: 'Không thể cập nhật chế độ đồng bộ ảnh.',
      );
    }
  }

  Future<bool> saveDirectServerConfig({
    required String baseUrl,
    String? bearerToken,
  }) async {
    state = state.copyWith(isSaving: true, clearError: true, clearStatus: true);
    try {
      await ref.read(settingsRepositoryProvider).updateDirectServerConfig(
            baseUrl: baseUrl,
            bearerToken: bearerToken,
          );
      if (!ref.mounted) return true;
      state = state.copyWith(
        isSaving: false,
        statusMessageVi: 'Đã lưu thông tin máy chủ nội bộ.',
      );
      return true;
    } catch (_) {
      if (!ref.mounted) return false;
      state = state.copyWith(
        isSaving: false,
        errorMessageVi: 'Không thể lưu cấu hình máy chủ nội bộ.',
      );
      return false;
    }
  }

  Future<AdapterSwitchCheckResult> switchAdapter(
    SyncAdapterMode targetAdapter,
  ) async {
    state = state.copyWith(isSaving: true, clearError: true, clearStatus: true);
    try {
      final AdapterSwitchCheckResult check =
          await ref.read(settingsRepositoryProvider).canSwitchAdapter(
                targetAdapter,
              );
      if (!check.allowed) {
        if (ref.mounted) {
          state = state.copyWith(
            isSaving: false,
            errorMessageVi: check.reasonVi,
          );
        }
        return check;
      }

      await ref.read(settingsRepositoryProvider).switchSyncAdapter(
            targetAdapter,
          );
      if (ref.mounted) {
        state = state.copyWith(
          isSaving: false,
          statusMessageVi: targetAdapter == SyncAdapterMode.supabaseStaging
              ? 'Đã chuyển sang Supabase Staging.'
              : 'Đã chuyển sang Server nội bộ trực tiếp.',
        );
      }
      return check;
    } on AdapterSwitchBlockedException catch (e) {
      if (ref.mounted) {
        state = state.copyWith(isSaving: false, errorMessageVi: e.messageVi);
      }
      return AdapterSwitchCheckResult(
        allowed: false,
        reasonVi: e.messageVi,
        pendingOutboxCount: 0,
        authProviderMismatch: false,
      );
    } catch (_) {
      if (ref.mounted) {
        state = state.copyWith(
          isSaving: false,
          errorMessageVi: 'Không thể chuyển đổi chế độ đồng bộ.',
        );
      }
      return const AdapterSwitchCheckResult(
        allowed: false,
        reasonVi: 'Không thể chuyển đổi chế độ đồng bộ.',
        pendingOutboxCount: 0,
        authProviderMismatch: false,
      );
    }
  }

  Future<bool> testConnection() async {
    state = state.copyWith(
      isTestingConnection: true,
      clearError: true,
      clearStatus: true,
      clearConnectionOk: true,
    );
    try {
      final bool ok = await ref.read(syncRepositoryProvider).pingServer();
      if (!ref.mounted) return ok;
      state = state.copyWith(
        isTestingConnection: false,
        connectionOk: ok,
        statusMessageVi: ok ? 'Kết nối máy chủ thành công.' : null,
        errorMessageVi:
            ok ? null : 'Máy chủ không phản hồi. Vui lòng kiểm tra cấu hình.',
      );
      return ok;
    } catch (_) {
      if (!ref.mounted) return false;
      state = state.copyWith(
        isTestingConnection: false,
        connectionOk: false,
        errorMessageVi: 'Kiểm tra kết nối thất bại.',
      );
      return false;
    }
  }
}

final NotifierProvider<SettingsController, SettingsActionState>
    settingsControllerProvider =
    NotifierProvider.autoDispose<SettingsController, SettingsActionState>(
  SettingsController.new,
);
