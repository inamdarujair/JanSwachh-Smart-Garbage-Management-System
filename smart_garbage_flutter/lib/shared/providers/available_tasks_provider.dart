import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/complaint_model.dart';
import '../models/gvp_model.dart';
import '../api/complaint_api.dart';
import '../api/gvp_api.dart';

final availableComplaintsProvider = StateNotifierProvider<AvailableComplaintsNotifier, AsyncValue<List<ComplaintModel>>>((ref) {
  return AvailableComplaintsNotifier(ref.watch(complaintApiProvider));
});

class AvailableComplaintsNotifier extends StateNotifier<AsyncValue<List<ComplaintModel>>> {
  final ComplaintApi _api;

  AvailableComplaintsNotifier(this._api) : super(const AsyncValue.loading()) {
    fetchAvailableComplaints();
  }

  Future<void> fetchAvailableComplaints({
    String? category,
    String? priority,
    double? lat,
    double? lng,
    String? sort,
  }) async {
    state = const AsyncValue.loading();
    try {
      final complaints = await _api.getAvailableComplaints(
        category: category,
        priority: priority,
        lat: lat,
        lng: lng,
        sort: sort,
      );
      state = AsyncValue.data(complaints);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> claimComplaint(String complaintId) async {
    try {
      await _api.claimComplaint(complaintId);
      await fetchAvailableComplaints();
    } catch (e) {
      rethrow;
    }
  }
}

final availableGvpsProvider = StateNotifierProvider<AvailableGvpsNotifier, AsyncValue<List<GVPModel>>>((ref) {
  return AvailableGvpsNotifier(ref.watch(gvpApiProvider));
});

class AvailableGvpsNotifier extends StateNotifier<AsyncValue<List<GVPModel>>> {
  final GVPApi _api;

  AvailableGvpsNotifier(this._api) : super(const AsyncValue.loading()) {
    fetchAvailableGVPs();
  }

  Future<void> fetchAvailableGVPs() async {
    state = const AsyncValue.loading();
    try {
      final gvps = await _api.getAvailableGVPs();
      state = AsyncValue.data(gvps);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> claimGVP(String gvpId) async {
    try {
      await _api.claimGVP(gvpId);
      await fetchAvailableGVPs();
    } catch (e) {
      rethrow;
    }
  }
}

final assignmentStatsProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  final api = ref.watch(complaintApiProvider);
  return api.getAssignmentStats();
});
