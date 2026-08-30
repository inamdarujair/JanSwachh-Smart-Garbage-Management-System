import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../api/admin_release_api.dart';
import '../../../core/auth_provider.dart';

class AdminReleaseState {
  final Map<String, dynamic> summary;
  final List<dynamic> assignments;
  final String search;
  final String typeFilter;
  final String workerFilter;
  final String reasonFilter;
  final String reviewStatusFilter;

  const AdminReleaseState({
    this.summary = const {
      'totalReleased': 0,
      'pendingReview': 0,
      'complaintsReleased': 0,
      'gvpsReleased': 0,
    },
    this.assignments = const [],
    this.search = '',
    this.typeFilter = 'ALL',
    this.workerFilter = 'ALL',
    this.reasonFilter = 'ALL',
    this.reviewStatusFilter = 'ALL',
  });

  AdminReleaseState copyWith({
    Map<String, dynamic>? summary,
    List<dynamic>? assignments,
    String? search,
    String? typeFilter,
    String? workerFilter,
    String? reasonFilter,
    String? reviewStatusFilter,
  }) {
    return AdminReleaseState(
      summary: summary ?? this.summary,
      assignments: assignments ?? this.assignments,
      search: search ?? this.search,
      typeFilter: typeFilter ?? this.typeFilter,
      workerFilter: workerFilter ?? this.workerFilter,
      reasonFilter: reasonFilter ?? this.reasonFilter,
      reviewStatusFilter: reviewStatusFilter ?? this.reviewStatusFilter,
    );
  }
}

final adminReleaseProvider =
    StateNotifierProvider<AdminReleaseNotifier, AsyncValue<AdminReleaseState>>((ref) {
  return AdminReleaseNotifier(ref.watch(adminReleaseApiProvider), ref);
});

class AdminReleaseNotifier extends StateNotifier<AsyncValue<AdminReleaseState>> {
  final AdminReleaseApi _api;
  final Ref _ref;

  AdminReleaseNotifier(this._api, this._ref) : super(const AsyncValue.loading()) {
    fetchReleasedAssignments();
  }

  Future<void> fetchReleasedAssignments() async {
    final authState = _ref.read(authProvider);
    if (!authState.isAuthenticated || authState.user?.role != 'admin') {
      if (mounted) state = const AsyncValue.data(AdminReleaseState());
      return;
    }

    final currentState = state.value ?? const AdminReleaseState();
    state = const AsyncValue.loading();
    try {
      final res = await _api.getReleasedAssignments(
        search: currentState.search,
        type: currentState.typeFilter,
        workerId: currentState.workerFilter,
        reason: currentState.reasonFilter,
        reviewStatus: currentState.reviewStatusFilter,
      );

      final summary = Map<String, dynamic>.from(res['summary'] ?? {});
      final list = List<dynamic>.from(res['data'] ?? []);

      if (mounted) {
        state = AsyncValue.data(
          currentState.copyWith(
            summary: summary,
            assignments: list,
          ),
        );
      }
    } catch (e, st) {
      if (mounted) state = AsyncValue.error(e, st);
    }
  }

  void updateFilters({
    String? search,
    String? typeFilter,
    String? workerFilter,
    String? reasonFilter,
    String? reviewStatusFilter,
  }) {
    final current = state.value ?? const AdminReleaseState();
    state = AsyncValue.data(
      current.copyWith(
        search: search ?? current.search,
        typeFilter: typeFilter ?? current.typeFilter,
        workerFilter: workerFilter ?? current.workerFilter,
        reasonFilter: reasonFilter ?? current.reasonFilter,
        reviewStatusFilter: reviewStatusFilter ?? current.reviewStatusFilter,
      ),
    );
    fetchReleasedAssignments();
  }

  Future<void> reviewRelease(
    String id,
    String type, {
    required String action,
    String? reason,
  }) async {
    try {
      await _api.reviewRelease(id, type, action: action, reason: reason);
      await fetchReleasedAssignments();
    } catch (e) {
      rethrow;
    }
  }

  Future<void> reassignTask(
    String id,
    String type,
    String newWorkerId,
  ) async {
    try {
      await _api.reassignTask(id, type, newWorkerId);
      await fetchReleasedAssignments();
    } catch (e) {
      rethrow;
    }
  }
}
