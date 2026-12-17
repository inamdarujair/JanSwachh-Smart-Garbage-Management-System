import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/verification_model.dart';
import '../../core/api_client.dart';
import '../../core/constants.dart';

class VerificationApi {
  final Dio _dio;

  VerificationApi(this._dio);

  String _formatDioError(DioException e, String fallback) {
    final statusCode = e.response?.statusCode ?? 0;
    final serverData = e.response?.data;
    String? serverErr;
    if (serverData is Map) {
      final err = serverData['error'] ?? serverData['message'] ?? serverData['detail'];
      if (err != null && err.toString().trim().isNotEmpty) {
        serverErr = err.toString().trim();
      }
    }
    if (statusCode == 503 || statusCode == 502 ||
        (serverErr != null && (serverErr.contains('unreachable') || serverErr.contains('AI service')))) {
      return 'AI verification is currently unavailable because the AI service is not deployed yet. Your Before/After photos are saved.';
    }
    if (serverErr != null) {
      return serverErr;
    }
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
        return 'Connection to server timed out. Please check your internet connection and try again.';
      case DioExceptionType.receiveTimeout:
        return 'Server timed out while processing the request. Please try again.';
      case DioExceptionType.connectionError:
        return 'Cannot reach JANSwachh server (${AppConstants.apiBaseUrl}). Please check your internet connection.';
      default:
        return e.message ?? fallback;
    }
  }

  Future<VerificationModel> uploadBeforeImage({
    required String complaintId,
    required String imagePath,
  }) async {
    try {
      final formData = FormData.fromMap({
        'complaintId': complaintId,
        'image': await MultipartFile.fromFile(imagePath, filename: 'before_image.jpg'),
      });
      final response = await _dio.post(
        '/api/verification/before',
        data: formData,
        options: Options(receiveTimeout: const Duration(seconds: 45)),
      );
      return VerificationModel.fromJson(response.data['data']);
    } on DioException catch (e) {
      throw Exception(_formatDioError(e, 'Failed to upload before image'));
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
      final response = await _dio.post(
        '/api/verification/after',
        data: formData,
        options: Options(receiveTimeout: const Duration(seconds: 45)),
      );
      return VerificationModel.fromJson(response.data['data']);
    } on DioException catch (e) {
      throw Exception(_formatDioError(e, 'Failed to upload after image'));
    }
  }

  Future<VerificationModel> analyzeVerification(String complaintId) async {
    try {
      final response = await _dio.post(
        '/api/verification/analyze',
        data: {'complaintId': complaintId},
        options: Options(receiveTimeout: const Duration(seconds: 60)),
      );
      return VerificationModel.fromJson(response.data['data']);
    } on DioException catch (e) {
      throw Exception(_formatDioError(e, 'AI verification failed'));
    }
  }

  Future<VerificationModel> manualReview({
    required String verificationId,
    required String decision,
    String? note,
  }) async {
    try {
      final response = await _dio.put(
        '/api/verification/$verificationId/manual-review',
        data: {
          'decision': decision,
          if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
        },
      );
      return VerificationModel.fromJson(response.data['data']);
    } on DioException catch (e) {
      throw Exception(_formatDioError(e, 'Failed to submit manual review'));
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
      throw Exception(_formatDioError(e, 'Failed to fetch verification'));
    }
  }
}

final verificationApiProvider = Provider<VerificationApi>((ref) {
  return VerificationApi(ref.watch(apiClientProvider));
});
