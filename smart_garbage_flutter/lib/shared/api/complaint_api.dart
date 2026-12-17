import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/complaint_model.dart';
import '../../core/api_client.dart';

class GarbageAnalysisResult {
  final bool wasteIdentified;
  final String garbageType;
  final String category;
  final String cleanlinessAssessment;
  final String severity;
  final String suggestedAction;
  final double confidence;
  final bool unclear;
  final String modelUsed;

  GarbageAnalysisResult({
    required this.wasteIdentified,
    required this.garbageType,
    required this.category,
    required this.cleanlinessAssessment,
    required this.severity,
    required this.suggestedAction,
    required this.confidence,
    required this.unclear,
    this.modelUsed = '',
  });

  factory GarbageAnalysisResult.fromJson(Map<String, dynamic> json) {
    return GarbageAnalysisResult(
      wasteIdentified: json['waste_identified'] == true,
      garbageType: json['garbage_type']?.toString() ?? 'Mixed Waste',
      category: json['category']?.toString() ?? 'General Waste',
      cleanlinessAssessment: json['cleanliness_assessment']?.toString() ?? '',
      severity: json['severity']?.toString() ?? 'Medium',
      suggestedAction: json['suggested_action']?.toString() ?? '',
      confidence: ((json['confidence'] ?? 0.0) as num).toDouble(),
      unclear: json['unclear'] == true,
      modelUsed: json['model_used']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'waste_identified': wasteIdentified,
        'garbage_type': garbageType,
        'category': category,
        'cleanliness_assessment': cleanlinessAssessment,
        'severity': severity,
        'suggested_action': suggestedAction,
        'confidence': confidence,
        'unclear': unclear,
        'model_used': modelUsed,
      };
}

class ComplaintApi {
  final Dio _dio;

  ComplaintApi(this._dio);

  Future<GarbageAnalysisResult> analyzeGarbageImage({
    required String imagePath,
    String? description,
  }) async {
    try {
      final formData = FormData.fromMap({
        'image': await MultipartFile.fromFile(imagePath, filename: 'garbage_photo.jpg'),
        if (description != null && description.trim().isNotEmpty) 'description': description.trim(),
      });
      final response = await _dio.post(
        '/api/complaints/analyze',
        data: formData,
        options: Options(receiveTimeout: const Duration(seconds: 60)),
      );
      return GarbageAnalysisResult.fromJson(
        Map<String, dynamic>.from(response.data['data'] as Map),
      );
    } on DioException catch (e) {
      final statusCode = e.response?.statusCode ?? 0;
      if (statusCode == 404 || statusCode == 502 || statusCode == 503) {
        throw Exception(
          'AI garbage analysis is currently unavailable (AI service not deployed). Please choose a category manually and submit your complaint.',
        );
      }
      final serverErr = e.response?.data is Map ? e.response?.data['error']?.toString() : null;
      throw Exception(serverErr ?? 'Failed to analyze garbage image');
    }
  }

  // Create complaint (Citizen)
  Future<ComplaintModel> createComplaint({
    required String category,
    required String description,
    required double latitude,
    required double longitude,
    String? address,
    required String imagePath,
    Map<String, dynamic>? aiAnalysis,
  }) async {
    try {
      final formDataMap = <String, dynamic>{
        'category': category,
        'description': description,
        'latitude': latitude,
        'longitude': longitude,
        'image': await MultipartFile.fromFile(imagePath, filename: 'complaint_image.jpg'),
      };
      if (address != null && address.isNotEmpty) {
        formDataMap['address'] = address;
      }
      if (aiAnalysis != null) {
        formDataMap['aiAnalysis'] = jsonEncode(aiAnalysis);
      }
      final formData = FormData.fromMap(formDataMap);

      final response = await _dio.post(
        '/api/complaints',
        data: formData,
        options: Options(receiveTimeout: const Duration(seconds: 45)),
      );
      return ComplaintModel.fromJson(response.data['data']);
    } on DioException catch (e) {
      throw Exception(e.response?.data['error'] ?? 'Failed to submit complaint');
    }
  }

  // Get single complaint by ID
  Future<ComplaintModel> getComplaintById(String id) async {
    try {
      final response = await _dio.get('/api/complaints/$id');
      return ComplaintModel.fromJson(response.data['data']);
    } on DioException catch (e) {
      throw Exception(e.response?.data['error'] ?? 'Failed to fetch complaint details');
    }
  }

  // Get complaints
  Future<List<ComplaintModel>> getComplaints({String? status}) async {
    try {
      final queryParams = status != null ? {'status': status} : null;
      final response = await _dio.get('/api/complaints', queryParameters: queryParams);
      final List data = response.data['data'];
      return data.map((json) => ComplaintModel.fromJson(json)).toList();
    } on DioException catch (e) {
      throw Exception(e.response?.data['error'] ?? 'Failed to fetch complaints');
    }
  }

  // Get available unassigned complaints for worker self-assignment
  Future<List<ComplaintModel>> getAvailableComplaints({
    String? category,
    String? priority,
    double? lat,
    double? lng,
    String? sort,
  }) async {
    try {
      final queryParams = <String, dynamic>{};
      if (category != null && category.isNotEmpty) queryParams['category'] = category;
      if (priority != null && priority.isNotEmpty) queryParams['priority'] = priority;
      if (lat != null) queryParams['lat'] = lat;
      if (lng != null) queryParams['lng'] = lng;
      if (sort != null && sort.isNotEmpty) queryParams['sort'] = sort;

      final response = await _dio.get('/api/complaints/available', queryParameters: queryParams);
      final List data = response.data['data'];
      return data.map((json) => ComplaintModel.fromJson(json)).toList();
    } on DioException catch (e) {
      throw Exception(e.response?.data['error'] ?? 'Failed to fetch available tasks');
    }
  }

  // Worker self-claim complaint
  Future<ComplaintModel> claimComplaint(String complaintId) async {
    try {
      final response = await _dio.post('/api/complaints/$complaintId/claim');
      return ComplaintModel.fromJson(response.data['data']);
    } on DioException catch (e) {
      throw Exception(e.response?.data['error'] ?? 'Failed to claim task');
    }
  }

  // Worker release complaint
  Future<ComplaintModel> releaseComplaint(String complaintId, {required String reason, String? details}) async {
    try {
      final body = <String, dynamic>{
        'reason': reason,
        if (details != null && details.trim().isNotEmpty) 'details': details.trim(),
      };
      final response = await _dio.post('/api/complaints/$complaintId/release', data: body);
      return ComplaintModel.fromJson(response.data['data']);
    } on DioException catch (e) {
      throw Exception(e.response?.data['error'] ?? 'Failed to release assignment');
    }
  }

  // Update status (Worker/Admin)
  Future<ComplaintModel> updateStatus(String complaintId, String status) async {
    try {
      final response = await _dio.put('/api/complaints/$complaintId/status', data: {'status': status});
      return ComplaintModel.fromJson(response.data['data']);
    } on DioException catch (e) {
      throw Exception(e.response?.data['error'] ?? 'Failed to update status');
    }
  }

  // Assign worker (Admin)
  Future<ComplaintModel> assignWorker(String complaintId, String workerId) async {
    try {
      final response = await _dio.put('/api/complaints/$complaintId/assign', data: {'workerId': workerId});
      return ComplaintModel.fromJson(response.data['data']);
    } on DioException catch (e) {
      throw Exception(e.response?.data['error'] ?? 'Failed to assign worker');
    }
  }

  // Get assignment statistics for Admin Dashboard
  Future<Map<String, dynamic>> getAssignmentStats() async {
    try {
      final response = await _dio.get('/api/complaints/assignment-stats');
      return Map<String, dynamic>.from(response.data['data']);
    } on DioException catch (e) {
      throw Exception(e.response?.data['error'] ?? 'Failed to fetch assignment stats');
    }
  }

  // Update complaint (Citizen edit own complaint)
  Future<ComplaintModel> updateComplaint({
    required String id,
    required String category,
    required String description,
    String? address,
    double? latitude,
    double? longitude,
  }) async {
    try {
      final body = <String, dynamic>{
        'category': category,
        'description': description,
      };
      if (address != null) body['address'] = address;
      if (latitude != null && longitude != null) {
        body['latitude'] = latitude;
        body['longitude'] = longitude;
      }

      final response = await _dio.put('/api/complaints/$id', data: body);
      return ComplaintModel.fromJson(response.data['data']);
    } on DioException catch (e) {
      throw Exception(e.response?.data['error'] ?? 'Failed to update complaint');
    }
  }

  // Delete complaint (Citizen delete own complaint)
  Future<void> deleteComplaint(String id) async {
    try {
      await _dio.delete('/api/complaints/$id');
    } on DioException catch (e) {
      throw Exception(e.response?.data['error'] ?? 'Failed to delete complaint');
    }
  }
}

final complaintApiProvider = Provider<ComplaintApi>((ref) {
  return ComplaintApi(ref.watch(apiClientProvider));
});

