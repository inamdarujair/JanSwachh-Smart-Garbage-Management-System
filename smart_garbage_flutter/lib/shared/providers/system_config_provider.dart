import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/system_config_model.dart';
import '../api/system_config_api.dart';

final systemConfigProvider = StateNotifierProvider<SystemConfigNotifier, AsyncValue<SystemConfigModel>>((ref) {
  return SystemConfigNotifier(ref.watch(systemConfigApiProvider));
});

class SystemConfigNotifier extends StateNotifier<AsyncValue<SystemConfigModel>> {
  final SystemConfigApi _api;

  SystemConfigNotifier(this._api) : super(const AsyncValue.loading()) {
    fetchConfig();
  }

  Future<void> fetchConfig() async {
    state = const AsyncValue.loading();
    try {
      final config = await _api.getConfig();
      state = AsyncValue.data(config);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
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
      state = AsyncValue.data(updated);
    } catch (e) {
      rethrow;
    }
  }
}
