import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/density_model.dart';
import '../api/complaint_api.dart';
import '../../core/auth_provider.dart';

class DensityFilter {
  final String status;
  final String priority;
  final String timeframe;

  const DensityFilter({
    this.status = 'all',
    this.priority = 'all',
    this.timeframe = 'all',
  });

  DensityFilter copyWith({
    String? status,
    String? priority,
    String? timeframe,
  }) {
    return DensityFilter(
      status: status ?? this.status,
      priority: priority ?? this.priority,
      timeframe: timeframe ?? this.timeframe,
    );
  }
}

final densityFilterProvider = StateProvider<DensityFilter>((ref) => const DensityFilter());

final densityDataProvider = FutureProvider<ComplaintDensityData>((ref) async {
  final authState = ref.watch(authProvider);
  if (!authState.isAuthenticated || authState.role != 'admin') {
    return ComplaintDensityData.fromJson({});
  }
  final api = ref.watch(complaintApiProvider);
  final filter = ref.watch(densityFilterProvider);
  return api.getComplaintDensity(
    status: filter.status,
    priority: filter.priority,
    timeframe: filter.timeframe,
  );
});
