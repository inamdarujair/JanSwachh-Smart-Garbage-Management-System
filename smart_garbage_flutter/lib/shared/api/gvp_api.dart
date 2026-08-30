import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/gvp_model.dart';
import '../../core/api_client.dart';
import '../../core/constants.dart';

class GVPApi {
  final Dio _dio;

  GVPApi(this._dio);

  /// Get all GVPs (filtered by role on backend)
  Future<List<GVPModel>> getGVPs({String? status}) async {
    try {
      final queryParams = <String, dynamic>{};
      if (status != null) queryParams['status'] = status;
      final response = await _dio.get(
        AppConstants.gvpEndpoint,
        queryParameters: queryParams.isNotEmpty ? queryParams : null,
      );
      final List data = response.data['data'];
      return data.map((json) => GVPModel.fromJson(json)).toList();
    } on DioException catch (e) {
      throw Exception(e.response?.data['error'] ?? 'Failed to fetch GVPs');
    }
  }

  /// Get available unassigned active GVPs
  Future<List<GVPModel>> getAvailableGVPs() async {
    try {
      final response = await _dio.get('${AppConstants.gvpEndpoint}/available');
      final List data = response.data['data'];
      return data.map((json) => GVPModel.fromJson(json)).toList();
    } on DioException catch (e) {
      throw Exception(e.response?.data['error'] ?? 'Failed to fetch available GVPs');
    }
  }

  /// Worker self-claim GVP
  Future<GVPModel> claimGVP(String gvpId) async {
    try {
      final response = await _dio.post('${AppConstants.gvpEndpoint}/$gvpId/claim');
      return GVPModel.fromJson(response.data['data']);
    } on DioException catch (e) {
      throw Exception(e.response?.data['error'] ?? 'Failed to claim GVP task');
    }
  }

  /// Worker release GVP
  Future<GVPModel> releaseGVP(String gvpId, {required String reason, String? details}) async {
    try {
      final body = <String, dynamic>{
        'reason': reason,
        if (details != null && details.trim().isNotEmpty) 'details': details.trim(),
      };
      final response = await _dio.post('${AppConstants.gvpEndpoint}/$gvpId/release', data: body);
      return GVPModel.fromJson(response.data['data']);
    } on DioException catch (e) {
      throw Exception(e.response?.data['error'] ?? 'Failed to release GVP assignment');
    }
  }

  /// Get single GVP
  Future<GVPModel> getGVPById(String id) async {
    try {
      final response = await _dio.get('${AppConstants.gvpEndpoint}/$id');
      return GVPModel.fromJson(response.data['data']);
    } on DioException catch (e) {
      throw Exception(e.response?.data['error'] ?? 'Failed to fetch GVP');
    }
  }

  /// Get detailed GVP work progress & complaint breakdown
  Future<Map<String, dynamic>> getGVPWorkProgress(String id) async {
    try {
      final response = await _dio.get('${AppConstants.gvpEndpoint}/$id/work-progress');
      return Map<String, dynamic>.from(response.data['data']);
    } on DioException catch (e) {
      throw Exception(e.response?.data['error'] ?? 'Failed to fetch GVP work progress');
    }
  }

  /// Trigger GVP detection (Admin only)
  Future<Map<String, dynamic>> detectGVPs() async {
    try {
      final response = await _dio.post(AppConstants.gvpDetectEndpoint);
      return {
        'detected': response.data['detected'] ?? 0,
        'message': response.data['message'] ?? '',
        'config': response.data['config'],
        'data': (response.data['data'] as List?)
                ?.map((json) => GVPModel.fromJson(json))
                .toList() ??
            [],
      };
    } on DioException catch (e) {
      throw Exception(e.response?.data['error'] ?? 'Failed to run GVP detection');
    }
  }

  /// Accept a recommended GVP (Admin only)
  Future<GVPModel> acceptGVP(String id, {String? notes}) async {
    try {
      final data = <String, dynamic>{};
      if (notes != null) data['notes'] = notes;
      final response = await _dio.put(
        '${AppConstants.gvpEndpoint}/$id/accept',
        data: data,
      );
      return GVPModel.fromJson(response.data['data']);
    } on DioException catch (e) {
      throw Exception(e.response?.data['error'] ?? 'Failed to accept GVP');
    }
  }

  /// Reject a recommended GVP (Admin only)
  Future<GVPModel> rejectGVP(String id, {String? notes}) async {
    try {
      final data = <String, dynamic>{};
      if (notes != null) data['notes'] = notes;
      final response = await _dio.put(
        '${AppConstants.gvpEndpoint}/$id/reject',
        data: data,
      );
      return GVPModel.fromJson(response.data['data']);
    } on DioException catch (e) {
      throw Exception(e.response?.data['error'] ?? 'Failed to reject GVP');
    }
  }

  /// Assign worker to GVP (Admin only)
  Future<GVPModel> assignWorker(String gvpId, String workerId) async {
    try {
      final response = await _dio.put(
        '${AppConstants.gvpEndpoint}/$gvpId/assign',
        data: {'workerId': workerId},
      );
      return GVPModel.fromJson(response.data['data']);
    } on DioException catch (e) {
      throw Exception(e.response?.data['error'] ?? 'Failed to assign worker');
    }
  }

  /// Get detection config (Admin only)
  Future<GVPConfig> getConfig() async {
    try {
      final response = await _dio.get(AppConstants.gvpConfigEndpoint);
      return GVPConfig.fromJson(response.data['config']);
    } on DioException catch (e) {
      throw Exception(e.response?.data['error'] ?? 'Failed to fetch config');
    }
  }
}

final gvpApiProvider = Provider<GVPApi>((ref) {
  return GVPApi(ref.watch(apiClientProvider));
});
