import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/models/route_model.dart';
import '../secure_storage.dart';
import '../services/route_service.dart';

final routeServiceProvider = Provider<RouteService>((ref) {
  final storage = ref.watch(secureStorageProvider);
  return RouteService(storage);
});

final adminRoutesProvider = FutureProvider.family<List<RouteModel>, String?>((ref, statusFilter) async {
  final service = ref.watch(routeServiceProvider);
  final res = await service.getRoutes(status: statusFilter);
  if (res.success && res.data != null) {
    return res.data!;
  }
  return [];
});

final workerActiveRouteProvider = FutureProvider<RouteModel?>((ref) async {
  final service = ref.watch(routeServiceProvider);
  final res = await service.getWorkerActiveRoute();
  if (res.success) {
    return res.data;
  }
  return null;
});

final routeDetailProvider = FutureProvider.family<RouteModel?, String>((ref, routeId) async {
  final service = ref.watch(routeServiceProvider);
  final res = await service.getRoutes();
  if (res.success && res.data != null) {
    try {
      return res.data!.firstWhere((r) => r.id == routeId || r.routeId == routeId);
    } catch (_) {}
  }
  return null;
});
