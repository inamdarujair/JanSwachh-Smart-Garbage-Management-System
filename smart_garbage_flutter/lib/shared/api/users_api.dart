import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/user_model.dart';
import '../../core/api_client.dart';

class UsersApi {
  final Dio _dio;

  UsersApi(this._dio);

  /// Get all users (Admin only) — used for worker selection dropdowns
  Future<List<UserModel>> getUsers() async {
    try {
      final response = await _dio.get('/api/users');
      final List data = response.data['users'];
      return data.map((json) => UserModel.fromJson(json)).toList();
    } on DioException catch (e) {
      throw Exception(e.response?.data['error'] ?? 'Failed to fetch users');
    }
  }

  /// Get only workers
  Future<List<UserModel>> getWorkers() async {
    final users = await getUsers();
    return users.where((u) => u.role == 'worker').toList();
  }
}

final usersApiProvider = Provider<UsersApi>((ref) {
  return UsersApi(ref.watch(apiClientProvider));
});

/// Provider for worker list (Admin panels)
final workerListProvider = FutureProvider<List<UserModel>>((ref) async {
  final api = ref.watch(usersApiProvider);
  return api.getWorkers();
});
