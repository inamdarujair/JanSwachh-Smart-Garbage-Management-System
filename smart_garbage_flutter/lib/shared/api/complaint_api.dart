import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/complaint_model.dart';
import '../models/density_model.dart';
import '../../core/api_client.dart';

class ComplaintApi {
  final Dio _dio;

  ComplaintApi(this._dio);

  // Create complaint (Citizen)
  Future<ComplaintModel> createComplaint({
    required String category,
    required String description,
    required double latitude,
    required double longitude,
    String? address,
    required String imagePath,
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
      final formData = FormData.fromMap(formDataMap);

      final response = await _dio.post('/api/complaints', data: formData);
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

  // Get complaint density data (Admin only)
  Future<ComplaintDensityData> getComplaintDensity({
    String? status,
    String? priority,
    String? timeframe,
  }) async {
    try {
      final queryParams = <String, dynamic>{};
      if (status != null && status.isNotEmpty) queryParams['status'] = status;
      if (priority != null && priority.isNotEmpty) queryParams['priority'] = priority;
      if (timeframe != null && timeframe.isNotEmpty) queryParams['timeframe'] = timeframe;

      final response = await _dio.get('/api/complaints/density', queryParameters: queryParams);
      return ComplaintDensityData.fromJson(response.data['data']);
    } on DioException catch (e) {
      throw Exception(e.response?.data['error'] ?? 'Failed to fetch complaint density');
    }
  }

  // Get public complaint density data (Citizen safe)
  Future<ComplaintDensityData> getPublicComplaintDensity({
    String? status,
    String? timeframe,
  }) async {
    try {
      debugPrint('[CitizenHeatmap] API REQUEST STARTED: /api/complaints/public-density');
      final queryParams = <String, dynamic>{};
      if (status != null && status.isNotEmpty) queryParams['status'] = status;
      if (timeframe != null && timeframe.isNotEmpty) queryParams['timeframe'] = timeframe;

      final response = await _dio.get('/api/complaints/public-density', queryParameters: queryParams);
      debugPrint('[CitizenHeatmap] API RESPONSE RECEIVED');
      debugPrint('[CitizenHeatmap] HTTP STATUS: ${response.statusCode}');
      return ComplaintDensityData.fromJson(response.data['data']);
    } on DioException catch (e) {
      debugPrint('[CitizenHeatmap] API FAILURE: HTTP ${e.response?.statusCode} - ${e.response?.data}');
      throw Exception(e.response?.data['error'] ?? 'Failed to fetch public complaint density');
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

