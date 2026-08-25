import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/system_config_model.dart';
import '../../core/api_client.dart';

class SystemConfigApi {
  final Dio _dio;

  SystemConfigApi(this._dio);

  Future<SystemConfigModel> getConfig() async {
    try {
      final response = await _dio.get('/api/config');
      return SystemConfigModel.fromJson(response.data['data']);
    } on DioException catch (e) {
      throw Exception(e.response?.data['error'] ?? 'Failed to fetch system config');
    }
  }

  Future<SystemConfigModel> updateConfig({
    bool? allowWorkerSelfAssignment,
    int? maxActiveTasksPerWorker,
  }) async {
    try {
      final data = <String, dynamic>{};
      if (allowWorkerSelfAssignment != null) {
        data['allowWorkerSelfAssignment'] = allowWorkerSelfAssignment;
      }
      if (maxActiveTasksPerWorker != null) {
        data['maxActiveTasksPerWorker'] = maxActiveTasksPerWorker;
      }

      final response = await _dio.put('/api/config', data: data);
      return SystemConfigModel.fromJson(response.data['data']);
    } on DioException catch (e) {
      throw Exception(e.response?.data['error'] ?? 'Failed to update system config');
    }
  }
}

final systemConfigApiProvider = Provider<SystemConfigApi>((ref) {
  return SystemConfigApi(ref.watch(apiClientProvider));
});
