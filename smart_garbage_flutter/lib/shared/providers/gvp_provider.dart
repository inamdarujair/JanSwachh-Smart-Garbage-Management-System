import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/gvp_model.dart';
import '../api/gvp_api.dart';
import '../../core/auth_provider.dart';

// ─── GVP List Provider ──────────────────────────────────────────────
final gvpListProvider =
    StateNotifierProvider<GVPListNotifier, AsyncValue<List<GVPModel>>>((ref) {
  return GVPListNotifier(ref.watch(gvpApiProvider), ref);
});

class GVPListNotifier extends StateNotifier<AsyncValue<List<GVPModel>>> {
  final GVPApi _api;
  final Ref _ref;

  GVPListNotifier(this._api, this._ref) : super(const AsyncValue.loading()) {
    fetchGVPs();
  }

  Future<void> fetchGVPs({String? status}) async {
    final authState = _ref.read(authProvider);
    if (!authState.isAuthenticated) {
      if (mounted) state = const AsyncValue.data([]);
      return;
    }
    state = const AsyncValue.loading();
    try {
      final gvps = await _api.getGVPs(status: status);
      if (mounted) state = AsyncValue.data(gvps);
    } catch (e, st) {
      if (mounted) state = AsyncValue.error(e, st);
    }
  }

  Future<Map<String, dynamic>> detectGVPs() async {
    try {
      final result = await _api.detectGVPs();
      // Refresh the list after detection
      await fetchGVPs();
      return result;
    } catch (e) {
      rethrow;
    }
  }

  Future<void> acceptGVP(String id, {String? notes}) async {
    try {
      final updated = await _api.acceptGVP(id, notes: notes);
      if (mounted && state.hasValue) {
        state = AsyncValue.data(
          state.value!.map((g) => g.id == id ? updated : g).toList(),
        );
      }
    } catch (e) {
      rethrow;
    }
  }

  Future<void> rejectGVP(String id, {String? notes}) async {
    try {
      final updated = await _api.rejectGVP(id, notes: notes);
      if (mounted && state.hasValue) {
        state = AsyncValue.data(
          state.value!.map((g) => g.id == id ? updated : g).toList(),
        );
      }
    } catch (e) {
      rethrow;
    }
  }

  Future<void> assignWorker(String gvpId, String workerId) async {
    try {
      final updated = await _api.assignWorker(gvpId, workerId);
      if (mounted && state.hasValue) {
        state = AsyncValue.data(
          state.value!.map((g) => g.id == gvpId ? updated : g).toList(),
        );
      }
    } catch (e) {
      rethrow;
    }
  }

  Future<void> releaseGVP(String gvpId, {required String reason, String? details}) async {
    try {
      await _api.releaseGVP(gvpId, reason: reason, details: details);
      await fetchGVPs();
    } catch (e) {
      rethrow;
    }
  }
}
