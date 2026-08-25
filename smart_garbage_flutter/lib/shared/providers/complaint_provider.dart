import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/complaint_model.dart';
import '../api/complaint_api.dart';

final complaintListProvider = StateNotifierProvider<ComplaintListNotifier, AsyncValue<List<ComplaintModel>>>((ref) {
  return ComplaintListNotifier(ref.watch(complaintApiProvider));
});

class ComplaintListNotifier extends StateNotifier<AsyncValue<List<ComplaintModel>>> {
  final ComplaintApi _api;

  ComplaintListNotifier(this._api) : super(const AsyncValue.loading()) {
    fetchComplaints();
  }

  Future<void> fetchComplaints({String? status}) async {
    state = const AsyncValue.loading();
    try {
      final complaints = await _api.getComplaints(status: status);
      state = AsyncValue.data(complaints);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> createComplaint({
    required String category,
    required String description,
    required double latitude,
    required double longitude,
    String? address,
    required String imagePath,
  }) async {
    try {
      await _api.createComplaint(
        category: category,
        description: description,
        latitude: latitude,
        longitude: longitude,
        address: address,
        imagePath: imagePath,
      );
      await fetchComplaints();
    } catch (e) {
      rethrow;
    }
  }

  Future<void> updateStatus(String id, String newStatus) async {
    try {
      await _api.updateStatus(id, newStatus);
      await fetchComplaints();
    } catch (e) {
      rethrow;
    }
  }

  Future<void> assignWorker(String id, String workerId) async {
    try {
      await _api.assignWorker(id, workerId);
      await fetchComplaints();
    } catch (e) {
      rethrow;
    }
  }

  Future<ComplaintModel> updateComplaint({
    required String id,
    required String category,
    required String description,
    String? address,
    double? latitude,
    double? longitude,
  }) async {
    try {
      final updated = await _api.updateComplaint(
        id: id,
        category: category,
        description: description,
        address: address,
        latitude: latitude,
        longitude: longitude,
      );
      await fetchComplaints();
      return updated;
    } catch (e) {
      rethrow;
    }
  }

  Future<void> deleteComplaint(String id) async {
    try {
      await _api.deleteComplaint(id);
      await fetchComplaints();
    } catch (e) {
      rethrow;
    }
  }

  void refresh() {
    fetchComplaints();
  }
}

