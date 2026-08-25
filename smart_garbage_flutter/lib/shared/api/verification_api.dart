import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/verification_model.dart';
import '../../core/api_client.dart';

class VerificationApi {
  final Dio _dio;

  VerificationApi(this._dio);

  Future<VerificationModel> uploadBeforeImage({
    required String complaintId,
    required String imagePath,
  }) async {
    try {
      final formData = FormData.fromMap({
        'complaintId': complaintId,
        'image': await MultipartFile.fromFile(imagePath, filename: 'before_image.jpg'),
      });
      final response = await _dio.post('/api/verification/before', data: formData);
      return VerificationModel.fromJson(response.data['data']);
    } on DioException catch (e) {
      throw Exception(e.response?.data['error'] ?? 'Failed to upload before image');
    }
  }

  Future<VerificationModel> uploadAfterImage({
    required String complaintId,
    required String imagePath,
  }) async {
    try {
      final formData = FormData.fromMap({
        'complaintId': complaintId,
        'image': await MultipartFile.fromFile(imagePath, filename: 'after_image.jpg'),
      });
      final response = await _dio.post('/api/verification/after', data: formData);
      return VerificationModel.fromJson(response.data['data']);
    } on DioException catch (e) {
      throw Exception(e.response?.data['error'] ?? 'Failed to upload after image');
    }
  }

  Future<VerificationModel> analyzeVerification(String complaintId) async {
    try {
      final response = await _dio.post('/api/verification/analyze', data: {'complaintId': complaintId});
      return VerificationModel.fromJson(response.data['data']);
    } on DioException catch (e) {
      throw Exception(e.response?.data['error'] ?? 'AI verification failed');
    }
  }

  Future<VerificationModel?> getVerification(String complaintId) async {
    try {
      final response = await _dio.get('/api/verification/$complaintId');
      return VerificationModel.fromJson(response.data['data']);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        return null;
      }
      throw Exception(e.response?.data['error'] ?? 'Failed to fetch verification');
    }
  }
}

final verificationApiProvider = Provider<VerificationApi>((ref) {
  return VerificationApi(ref.watch(apiClientProvider));
});
