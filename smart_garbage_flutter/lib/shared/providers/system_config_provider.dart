import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/system_config_model.dart';
import '../api/system_config_api.dart';
import '../../core/auth_provider.dart';

final systemConfigProvider = StateNotifierProvider<SystemConfigNotifier, AsyncValue<SystemConfigModel>>((ref) {
  return SystemConfigNotifier(ref.watch(systemConfigApiProvider), ref);
});

class SystemConfigNotifier extends StateNotifier<AsyncValue<SystemConfigModel>> {
  final SystemConfigApi _api;
  final Ref _ref;

  SystemConfigNotifier(this._api, this._ref) : super(const AsyncValue.loading()) {
    fetchConfig();
  }

  Future<void> fetchConfig() async {
    final authState = _ref.read(authProvider);
    if (!authState.isAuthenticated) {
      if (mounted) state = AsyncValue.data(SystemConfigModel.fromJson({}));
      return;
    }
    state = const AsyncValue.loading();
    try {
      final config = await _api.getConfig();
      if (mounted) state = AsyncValue.data(config);
    } catch (e, st) {
      if (mounted) state = AsyncValue.error(e, st);
    }
  }

  Future<void> updateConfig({
    bool? allowWorkerSelfAssignment,
    int? maxActiveTasksPerWorker,
  }) async {
    try {
      final updated = await _api.updateConfig(
        allowWorkerSelfAssignment: allowWorkerSelfAssignment,
        maxActiveTasksPerWorker: maxActiveTasksPerWorker,
      );
      if (mounted) state = AsyncValue.data(updated);
    } catch (e) {
      rethrow;
    }
  }
}
