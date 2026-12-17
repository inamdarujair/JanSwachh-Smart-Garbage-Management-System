import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/auth_provider.dart';
import '../models/verification_model.dart';
import '../api/verification_api.dart';
import 'complaint_provider.dart';

final verificationProvider = StateNotifierProvider.family<VerificationNotifier, AsyncValue<VerificationModel?>, String>((ref, complaintId) {
  return VerificationNotifier(ref.watch(verificationApiProvider), complaintId, ref);
});

class VerificationNotifier extends StateNotifier<AsyncValue<VerificationModel?>> {
  final VerificationApi _api;
  final String _complaintId;
  final Ref _ref;

  VerificationNotifier(this._api, this._complaintId, this._ref) : super(const AsyncValue.loading()) {
    fetchVerification();
  }

  Future<void> fetchVerification() async {
    final authState = _ref.read(authProvider);
    if (!authState.isAuthenticated) {
      if (mounted) state = const AsyncValue.data(null);
      return;
    }
    state = const AsyncValue.loading();
    try {
      final verification = await _api.getVerification(_complaintId);
      if (mounted) state = AsyncValue.data(verification);
    } catch (e, st) {
      if (mounted) state = AsyncValue.error(e, st);
    }
  }

  Future<VerificationModel> uploadBeforeImage(String imagePath) async {
    try {
      final verification = await _api.uploadBeforeImage(complaintId: _complaintId, imagePath: imagePath);
      if (mounted) state = AsyncValue.data(verification);
      // Refresh complaints so status reflects 'Cleaning'
      _ref.read(complaintListProvider.notifier).fetchComplaints();
      return verification;
    } catch (e) {
      rethrow;
    }
  }

  Future<VerificationModel> uploadAfterImage(String imagePath) async {
    try {
      final verification = await _api.uploadAfterImage(complaintId: _complaintId, imagePath: imagePath);
      if (mounted) state = AsyncValue.data(verification);
      return verification;
    } catch (e) {
      rethrow;
    }
  }

  Future<VerificationModel> analyzeVerification() async {
    try {
      final verification = await _api.analyzeVerification(_complaintId);
      if (mounted) state = AsyncValue.data(verification);
      // Refresh complaints so status reflects 'Resolved' if passed
      _ref.read(complaintListProvider.notifier).fetchComplaints();
      return verification;
    } catch (e) {
      rethrow;
    }
  }

  Future<VerificationModel> manualReview({
    required String verificationId,
    required String decision,
    String? note,
  }) async {
    try {
      final verification = await _api.manualReview(
        verificationId: verificationId,
        decision: decision,
        note: note,
      );
      if (mounted) state = AsyncValue.data(verification);
      _ref.read(complaintListProvider.notifier).fetchComplaints();
      return verification;
    } catch (e) {
      rethrow;
    }
  }
}
