import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import '../../shared/models/route_model.dart';
import '../constants.dart';
import '../secure_storage.dart';

class RouteServiceResponse<T> {
  final bool success;
  final String message;
  final T? data;

  RouteServiceResponse({
    required this.success,
    required this.message,
    this.data,
  });
}

class RouteService {
  final FlutterSecureStorage _storage;

  RouteService(this._storage);

  Future<Map<String, String>> _getHeaders() async {
    final token = await getAccessToken(_storage);
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  /// Optimize route preview calculation (without saving)
  Future<RouteServiceResponse<RouteOptimizationResult>> optimizeRoute({
    required String workerId,
    required List<String> gvpIds,
    List<double>? startLocation,
  }) async {
    try {
      final headers = await _getHeaders();
      final body = jsonEncode({
        'workerId': workerId,
        'gvpIds': gvpIds,
        if (startLocation != null) 'startLocation': startLocation,
      });

      final res = await http.post(
        Uri.parse('${AppConstants.apiBaseUrl}/api/routes/optimize'),
        headers: headers,
        body: body,
      );

      final json = jsonDecode(res.body);
      if (res.statusCode == 200 && json['success'] == true) {
        final result = RouteOptimizationResult.fromJson(json['data']);
        return RouteServiceResponse(success: true, message: 'Optimization calculated', data: result);
      }
      return RouteServiceResponse(
        success: false,
        message: json['error'] ?? json['message'] ?? 'Failed to calculate optimization',
      );
    } catch (e) {
      return RouteServiceResponse(success: false, message: 'Network error: $e');
    }
  }

  /// Create & assign persistent route in MongoDB
  Future<RouteServiceResponse<RouteModel>> createRoute({
    required String workerId,
    required List<String> gvpIds,
    List<double>? startLocation,
    String notes = '',
  }) async {
    try {
      final headers = await _getHeaders();
      final body = jsonEncode({
        'workerId': workerId,
        'gvpIds': gvpIds,
        if (startLocation != null) 'startLocation': startLocation,
        'notes': notes,
      });

      final res = await http.post(
        Uri.parse('${AppConstants.apiBaseUrl}/api/routes'),
        headers: headers,
        body: body,
      );

      final json = jsonDecode(res.body);
      if (res.statusCode == 201 && json['success'] == true) {
        final route = RouteModel.fromJson(json['data']);
        return RouteServiceResponse(success: true, message: json['message'] ?? 'Route created', data: route);
      }
      return RouteServiceResponse(
        success: false,
        message: json['error'] ?? json['message'] ?? 'Failed to create route',
      );
    } catch (e) {
      return RouteServiceResponse(success: false, message: 'Network error: $e');
    }
  }

  /// Get list of routes (Admin / Worker)
  Future<RouteServiceResponse<List<RouteModel>>> getRoutes({String? status, String? workerId}) async {
    try {
      final headers = await _getHeaders();
      final queryParams = <String, String>{};
      if (status != null && status.isNotEmpty) queryParams['status'] = status;
      if (workerId != null && workerId.isNotEmpty) queryParams['workerId'] = workerId;

      final uri = Uri.parse('${AppConstants.apiBaseUrl}/api/routes').replace(queryParameters: queryParams);
      final res = await http.get(uri, headers: headers);

      final json = jsonDecode(res.body);
      if (res.statusCode == 200 && json['success'] == true) {
        final list = <RouteModel>[];
        if (json['data'] is List) {
          for (var item in json['data']) {
            if (item is Map<String, dynamic>) {
              list.add(RouteModel.fromJson(item));
            }
          }
        }
        return RouteServiceResponse(success: true, message: 'Routes loaded', data: list);
      }
      return RouteServiceResponse(
        success: false,
        message: json['error'] ?? json['message'] ?? 'Failed to load routes',
      );
    } catch (e) {
      return RouteServiceResponse(success: false, message: 'Network error: $e');
    }
  }

  /// Get active route for logged in worker
  Future<RouteServiceResponse<RouteModel?>> getWorkerActiveRoute() async {
    try {
      final headers = await _getHeaders();
      final res = await http.get(
        Uri.parse('${AppConstants.apiBaseUrl}/api/routes/worker/active'),
        headers: headers,
      );

      final json = jsonDecode(res.body);
      if (res.statusCode == 200 && json['success'] == true) {
        if (json['data'] != null) {
          final route = RouteModel.fromJson(json['data']);
          return RouteServiceResponse(success: true, message: 'Active route loaded', data: route);
        }
        return RouteServiceResponse(success: true, message: 'No active route', data: null);
      }
      return RouteServiceResponse(
        success: false,
        message: json['error'] ?? json['message'] ?? 'Failed to load active route',
      );
    } catch (e) {
      return RouteServiceResponse(success: false, message: 'Network error: $e');
    }
  }

  /// Worker starts active route
  Future<RouteServiceResponse<RouteModel>> startRoute(String routeId) async {
    try {
      final headers = await _getHeaders();
      final res = await http.post(
        Uri.parse('${AppConstants.apiBaseUrl}/api/routes/$routeId/start'),
        headers: headers,
      );

      final json = jsonDecode(res.body);
      if (res.statusCode == 200 && json['success'] == true) {
        final route = RouteModel.fromJson(json['data']);
        return RouteServiceResponse(success: true, message: 'Route started', data: route);
      }
      return RouteServiceResponse(
        success: false,
        message: json['error'] ?? json['message'] ?? 'Failed to start route',
      );
    } catch (e) {
      return RouteServiceResponse(success: false, message: 'Network error: $e');
    }
  }

  /// Update GVP stop status (PENDING -> IN_PROGRESS -> COMPLETED)
  Future<RouteServiceResponse<RouteModel>> updateStopStatus({
    required String routeId,
    required String gvpId,
    required String status,
    String notes = '',
  }) async {
    try {
      final headers = await _getHeaders();
      final body = jsonEncode({
        'status': status,
        'notes': notes,
      });

      final res = await http.post(
        Uri.parse('${AppConstants.apiBaseUrl}/api/routes/$routeId/stops/$gvpId/status'),
        headers: headers,
        body: body,
      );

      final json = jsonDecode(res.body);
      if (res.statusCode == 200 && json['success'] == true) {
        final route = RouteModel.fromJson(json['data']);
        return RouteServiceResponse(success: true, message: 'Stop status updated', data: route);
      }
      return RouteServiceResponse(
        success: false,
        message: json['error'] ?? json['message'] ?? 'Failed to update stop status',
      );
    } catch (e) {
      return RouteServiceResponse(success: false, message: 'Network error: $e');
    }
  }

  /// Reassign route to new worker
  Future<RouteServiceResponse<RouteModel>> reassignRoute(String routeId, String newWorkerId) async {
    try {
      final headers = await _getHeaders();
      final body = jsonEncode({'workerId': newWorkerId});

      final res = await http.put(
        Uri.parse('${AppConstants.apiBaseUrl}/api/routes/$routeId/reassign'),
        headers: headers,
        body: body,
      );

      final json = jsonDecode(res.body);
      if (res.statusCode == 200 && json['success'] == true) {
        final route = RouteModel.fromJson(json['data']);
        return RouteServiceResponse(success: true, message: 'Route reassigned', data: route);
      }
      return RouteServiceResponse(
        success: false,
        message: json['error'] ?? json['message'] ?? 'Failed to reassign route',
      );
    } catch (e) {
      return RouteServiceResponse(success: false, message: 'Network error: $e');
    }
  }

  /// Cancel route
  Future<RouteServiceResponse<bool>> cancelRoute(String routeId) async {
    try {
      final headers = await _getHeaders();
      final res = await http.put(
        Uri.parse('${AppConstants.apiBaseUrl}/api/routes/$routeId/cancel'),
        headers: headers,
      );

      final json = jsonDecode(res.body);
      if (res.statusCode == 200 && json['success'] == true) {
        return RouteServiceResponse(success: true, message: 'Route cancelled', data: true);
      }
      return RouteServiceResponse(
        success: false,
        message: json['error'] ?? json['message'] ?? 'Failed to cancel route',
      );
    } catch (e) {
      return RouteServiceResponse(success: false, message: 'Network error: $e');
    }
  }
}
