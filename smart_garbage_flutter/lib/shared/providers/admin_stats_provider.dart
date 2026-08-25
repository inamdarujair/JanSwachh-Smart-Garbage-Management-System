import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api_client.dart';
import '../models/admin_stats_model.dart';

final adminStatsProvider = FutureProvider<AdminStatsModel>((ref) async {
  final dio = ref.watch(apiClientProvider);
  final response = await dio.get('/api/admin/stats');
  return AdminStatsModel.fromJson(response.data['data']);
});
