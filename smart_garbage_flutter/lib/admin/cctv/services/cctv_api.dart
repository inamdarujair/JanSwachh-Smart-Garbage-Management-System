import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api_client.dart';
import '../models/cctv_models.dart';

final cctvApiProvider = Provider<CctvApi>((ref) {
  final dio = ref.watch(apiClientProvider);
  return CctvApi(dio);
});

class CctvApi {
  final Dio _dio;

  CctvApi(this._dio);

  String _extractErrorMessage(DioException e, String fallback) {
    if (e.response?.data is Map) {
      final map = e.response!.data as Map;
      if (map['error'] != null && map['error'].toString().trim().isNotEmpty) {
        return map['error'].toString().trim();
      }
      if (map['message'] != null && map['message'].toString().trim().isNotEmpty) {
        return map['message'].toString().trim();
      }
    }
    return e.message ?? fallback;
  }

  Future<CctvSummaryStats> fetchStats() async {
    try {
      final response = await _dio.get('/api/cctv/stats');
      if (response.data != null && response.data['data'] != null) {
        return CctvSummaryStats.fromJson(Map<String, dynamic>.from(response.data['data']));
      }
      return CctvSummaryStats.zero;
    } on DioException catch (e) {
      throw Exception(_extractErrorMessage(e, 'Failed to fetch CCTV stats'));
    }
  }

  Future<List<CctvVideoItem>> fetchVideos({String? status, String? cameraSource, String? gvpId}) async {
    try {
      final queryParams = <String, dynamic>{};
      if (status != null && status.isNotEmpty && status != 'all') queryParams['status'] = status;
      if (cameraSource != null && cameraSource.isNotEmpty) queryParams['cameraSource'] = cameraSource;
      if (gvpId != null && gvpId.isNotEmpty) queryParams['associatedGvp'] = gvpId;

      final response = await _dio.get('/api/cctv/videos', queryParameters: queryParams.isNotEmpty ? queryParams : null);
      final list = (response.data?['data'] as List?) ?? [];
      return list.map((item) => CctvVideoItem.fromJson(Map<String, dynamic>.from(item))).toList();
    } on DioException catch (e) {
      throw Exception(_extractErrorMessage(e, 'Failed to fetch CCTV videos'));
    }
  }

  Future<CctvVideoItem> fetchVideoById(String id) async {
    try {
      final response = await _dio.get('/api/cctv/videos/$id');
      return CctvVideoItem.fromJson(Map<String, dynamic>.from(response.data['data']));
    } on DioException catch (e) {
      throw Exception(_extractErrorMessage(e, 'Failed to fetch video details'));
    }
  }

  Future<CctvVideoItem> uploadVideo({
    required File videoFile,
    required String cameraSource,
    String? description,
    String? associatedGvpId,
    bool triggerAnalyze = false,
  }) async {
    try {
      final fileName = videoFile.path.split(Platform.pathSeparator).last;
      final formData = FormData.fromMap({
        'video': await MultipartFile.fromFile(videoFile.path, filename: fileName),
        'cameraSource': cameraSource,
        if (description != null && description.isNotEmpty) 'description': description,
        if (associatedGvpId != null && associatedGvpId.isNotEmpty) 'associatedGvpId': associatedGvpId,
        'triggerAnalyze': triggerAnalyze.toString(),
      });

      final response = await _dio.post('/api/cctv/upload', data: formData);
      return CctvVideoItem.fromJson(Map<String, dynamic>.from(response.data['data']));
    } on DioException catch (e) {
      throw Exception(_extractErrorMessage(e, 'Failed to upload CCTV video'));
    }
  }

  Future<void> triggerAnalysis(String id) async {
    try {
      await _dio.post('/api/cctv/videos/$id/analyze');
    } on DioException catch (e) {
      throw Exception(_extractErrorMessage(e, 'Failed to trigger video analysis'));
    }
  }

  Future<void> deleteVideo(String id) async {
    try {
      await _dio.delete('/api/cctv/videos/$id');
    } on DioException catch (e) {
      throw Exception(_extractErrorMessage(e, 'Failed to delete video'));
    }
  }

  Future<List<CctvDetectionItem>> fetchDetections({
    String? category,
    String? reviewStatus,
    String? complaintStatus,
    String? videoId,
  }) async {
    try {
      final queryParams = <String, dynamic>{};
      if (category != null && category.isNotEmpty) queryParams['category'] = category;
      if (reviewStatus != null && reviewStatus.isNotEmpty) queryParams['reviewStatus'] = reviewStatus;
      if (complaintStatus != null && complaintStatus.isNotEmpty) queryParams['complaintStatus'] = complaintStatus;
      if (videoId != null && videoId.isNotEmpty) queryParams['videoId'] = videoId;

      final response = await _dio.get('/api/cctv/detections', queryParameters: queryParams.isNotEmpty ? queryParams : null);
      final list = (response.data?['data'] as List?) ?? [];
      return list.map((item) => CctvDetectionItem.fromJson(Map<String, dynamic>.from(item))).toList();
    } on DioException catch (e) {
      throw Exception(_extractErrorMessage(e, 'Failed to fetch detections'));
    }
  }

  Future<List<CctvIncidentItem>> fetchIncidents({
    String? category,
    String? reviewStatus,
    String? videoId,
    String? search,
    int? page,
    int? limit,
  }) async {
    try {
      final queryParams = <String, dynamic>{};
      if (category != null && category.isNotEmpty) queryParams['category'] = category;
      if (reviewStatus != null && reviewStatus.isNotEmpty) queryParams['reviewStatus'] = reviewStatus;
      if (videoId != null && videoId.isNotEmpty) queryParams['videoId'] = videoId;
      if (search != null && search.isNotEmpty) queryParams['search'] = search;
      if (page != null) queryParams['page'] = page;
      if (limit != null) queryParams['limit'] = limit;

      final response = await _dio.get('/api/cctv/incidents', queryParameters: queryParams.isNotEmpty ? queryParams : null);
      final list = (response.data?['data'] as List?) ?? [];
      return list.map((item) => CctvIncidentItem.fromJson(Map<String, dynamic>.from(item))).toList();
    } on DioException catch (e) {
      throw Exception(_extractErrorMessage(e, 'Failed to fetch grouped incidents'));
    }
  }

  Future<CctvIncidentItem> fetchIncidentById(String groupId) async {
    try {
      final response = await _dio.get('/api/cctv/incidents/$groupId');
      return CctvIncidentItem.fromJson(Map<String, dynamic>.from(response.data['data']));
    } on DioException catch (e) {
      throw Exception(_extractErrorMessage(e, 'Failed to fetch incident details'));
    }
  }

  Future<void> reviewIncident(
    String groupId, {
    required String reviewStatus,
    String? notes,
    bool? createComplaint,
    Map<String, dynamic>? location,
    String? priority,
  }) async {
    try {
      await _dio.patch(
        '/api/cctv/incidents/$groupId/review',
        data: {
          'reviewStatus': reviewStatus,
          if (notes != null) 'reviewNotes': notes,
          if (createComplaint != null) 'createComplaint': createComplaint,
          if (location != null) 'location': location,
          if (priority != null) 'priority': priority,
        },
      );
    } on DioException catch (e) {
      throw Exception(_extractErrorMessage(e, 'Failed to review incident group'));
    }
  }

  Future<void> reviewDetection(
    String id, {
    required String reviewStatus,
    String? notes,
    bool? createComplaint,
    Map<String, dynamic>? location,
    String? priority,
  }) async {
    try {
      await _dio.patch(
        '/api/cctv/detections/$id/review',
        data: {
          'reviewStatus': reviewStatus,
          if (notes != null) 'reviewNotes': notes,
          if (createComplaint != null) 'createComplaint': createComplaint,
          if (location != null) 'location': location,
          if (priority != null) 'priority': priority,
        },
      );
    } on DioException catch (e) {
      throw Exception(_extractErrorMessage(e, 'Failed to submit detection review'));
    }
  }
}
