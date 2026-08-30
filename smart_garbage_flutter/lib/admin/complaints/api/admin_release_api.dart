import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api_client.dart';

final adminReleaseApiProvider = Provider<AdminReleaseApi>((ref) {
  final dio = ref.watch(apiClientProvider);
  return AdminReleaseApi(dio);
});

class AdminReleaseApi {
  final Dio _dio;

  AdminReleaseApi(this._dio);

  Future<Map<String, dynamic>> getReleasedAssignments({
    String? search,
    String? type,
    String? workerId,
    String? reason,
    String? reviewStatus,
  }) async {
    try {
      final queryParams = <String, dynamic>{};
      if (search != null && search.trim().isNotEmpty) queryParams['search'] = search.trim();
      if (type != null && type.isNotEmpty && type != 'ALL') queryParams['type'] = type;
      if (workerId != null && workerId.isNotEmpty && workerId != 'ALL') queryParams['workerId'] = workerId;
      if (reason != null && reason.isNotEmpty && reason != 'ALL') queryParams['reason'] = reason;
      if (reviewStatus != null && reviewStatus.isNotEmpty && reviewStatus != 'ALL') queryParams['reviewStatus'] = reviewStatus;

      final response = await _dio.get(
        '/api/admin/released-assignments',
        queryParameters: queryParams.isNotEmpty ? queryParams : null,
      );
      return Map<String, dynamic>.from(response.data);
    } on DioException catch (e) {
      throw Exception(e.response?.data['error'] ?? 'Failed to fetch released assignments');
    }
  }

  Future<Map<String, dynamic>> getReleasedAssignmentById(String id, String type) async {
    try {
      final response = await _dio.get(
        '/api/admin/released-assignments/$id',
        queryParameters: {'type': type},
      );
      return Map<String, dynamic>.from(response.data['data']);
    } on DioException catch (e) {
      throw Exception(e.response?.data['error'] ?? 'Failed to fetch assignment details');
    }
  }

  Future<void> reviewRelease(
    String id,
    String type, {
    required String action, // 'APPROVE' | 'REJECT'
    String? reason,
  }) async {
    try {
      final body = <String, dynamic>{
        'action': action,
        'type': type,
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      };
      await _dio.post('/api/admin/released-assignments/$id/review', data: body);
    } on DioException catch (e) {
      throw Exception(e.response?.data['error'] ?? 'Failed to process review');
    }
  }

  Future<void> reassignTask(
    String id,
    String type,
    String newWorkerId,
  ) async {
    try {
      final body = <String, dynamic>{
        'newWorkerId': newWorkerId,
        'type': type,
      };
      await _dio.post('/api/admin/released-assignments/$id/reassign', data: body);
    } on DioException catch (e) {
      throw Exception(e.response?.data['error'] ?? 'Failed to reassign task');
    }
  }
}
