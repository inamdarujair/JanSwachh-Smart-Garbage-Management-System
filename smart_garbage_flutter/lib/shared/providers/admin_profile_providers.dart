import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api_client.dart';
import '../../core/auth_provider.dart';
import '../models/admin_stats_model.dart';

class AdminActivityItem {
  final String id;
  final String type;
  final String title;
  final String description;
  final DateTime timestamp;
  final String icon;

  AdminActivityItem({
    required this.id,
    required this.type,
    required this.title,
    required this.description,
    required this.timestamp,
    required this.icon,
  });

  factory AdminActivityItem.fromJson(Map<String, dynamic> json) {
    return AdminActivityItem(
      id: json['id'] ?? '',
      type: json['type'] ?? 'info',
      title: json['title'] ?? '',
      description: json['description'] ?? '',
      timestamp: json['timestamp'] != null ? DateTime.parse(json['timestamp']) : DateTime.now(),
      icon: json['icon'] ?? 'info',
    );
  }
}

class SystemHealthItem {
  final String status;
  final String details;

  SystemHealthItem({required this.status, required this.details});

  factory SystemHealthItem.fromJson(Map<String, dynamic> json) {
    return SystemHealthItem(
      status: json['status'] ?? 'Offline',
      details: json['details'] ?? '',
    );
  }
}

class SystemHealthModel {
  final SystemHealthItem backendApi;
  final SystemHealthItem mongoDb;
  final SystemHealthItem aiService;
  final SystemHealthItem gemini;
  final SystemHealthItem cloudinary;

  SystemHealthModel({
    required this.backendApi,
    required this.mongoDb,
    required this.aiService,
    required this.gemini,
    required this.cloudinary,
  });

  factory SystemHealthModel.fromJson(Map<String, dynamic> json) {
    return SystemHealthModel(
      backendApi: SystemHealthItem.fromJson(json['backendApi'] ?? {}),
      mongoDb: SystemHealthItem.fromJson(json['mongoDb'] ?? {}),
      aiService: SystemHealthItem.fromJson(json['aiService'] ?? {}),
      gemini: SystemHealthItem.fromJson(json['gemini'] ?? {}),
      cloudinary: SystemHealthItem.fromJson(json['cloudinary'] ?? {}),
    );
  }
}

final adminStatsProvider = FutureProvider<AdminStatsModel>((ref) async {
  final authState = ref.watch(authProvider);
  if (!authState.isAuthenticated || authState.role != 'admin') {
    return AdminStatsModel.fromJson({});
  }
  final dio = ref.watch(apiClientProvider);
  final response = await dio.get('/api/admin/stats');
  return AdminStatsModel.fromJson(response.data['data']);
});

final adminActivityProvider = FutureProvider<List<AdminActivityItem>>((ref) async {
  final authState = ref.watch(authProvider);
  if (!authState.isAuthenticated || authState.role != 'admin') {
    return [];
  }
  final dio = ref.watch(apiClientProvider);
  final response = await dio.get('/api/admin/activity');
  final List data = response.data['data'] ?? [];
  return data.map((json) => AdminActivityItem.fromJson(json)).toList();
});

final adminHealthProvider = FutureProvider<SystemHealthModel>((ref) async {
  final authState = ref.watch(authProvider);
  if (!authState.isAuthenticated || authState.role != 'admin') {
    return SystemHealthModel.fromJson({});
  }
  final dio = ref.watch(apiClientProvider);
  final response = await dio.get('/api/admin/system-health');
  return SystemHealthModel.fromJson(response.data['data']);
});
