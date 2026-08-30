import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/models/route_model.dart';
import '../secure_storage.dart';
import '../services/route_service.dart';
import '../auth_provider.dart';

final routeServiceProvider = Provider<RouteService>((ref) {
  final storage = ref.watch(secureStorageProvider);
  return RouteService(storage);
});

final adminRoutesProvider = FutureProvider.family<List<RouteModel>, String?>((ref, statusFilter) async {
  final authState = ref.watch(authProvider);
  if (!authState.isAuthenticated) return [];
  final service = ref.watch(routeServiceProvider);
  final res = await service.getRoutes(status: statusFilter);
  if (res.success && res.data != null) {
    return res.data!;
  }
  return [];
});

final workerActiveRouteProvider = FutureProvider<RouteModel?>((ref) async {
  final authState = ref.watch(authProvider);
  if (!authState.isAuthenticated || authState.role != 'worker') {
    return null;
  }
  final service = ref.watch(routeServiceProvider);
  final res = await service.getWorkerActiveRoute();
  if (res.success) {
    return res.data;
  }
  throw Exception(res.message);
});

final routeDetailProvider = FutureProvider.family<RouteModel?, String>((ref, routeId) async {
  final authState = ref.watch(authProvider);
  if (!authState.isAuthenticated) return null;
  final service = ref.watch(routeServiceProvider);
  final res = await service.getRoutes();
  if (res.success && res.data != null) {
    try {
      return res.data!.firstWhere((r) => r.id == routeId || r.routeId == routeId);
    } catch (_) {}
  }
  return null;
});
