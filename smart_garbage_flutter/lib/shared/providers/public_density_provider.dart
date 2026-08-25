import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/density_model.dart';
import '../api/complaint_api.dart';

class PublicDensityFilter {
  final String status;
  final String timeframe;

  const PublicDensityFilter({
    this.status = 'all',
    this.timeframe = 'all',
  });

  PublicDensityFilter copyWith({
    String? status,
    String? timeframe,
  }) {
    return PublicDensityFilter(
      status: status ?? this.status,
      timeframe: timeframe ?? this.timeframe,
    );
  }
}

final publicDensityFilterProvider = StateProvider<PublicDensityFilter>((ref) => const PublicDensityFilter());

final publicDensityDataProvider = FutureProvider<ComplaintDensityData>((ref) async {
  final api = ref.watch(complaintApiProvider);
  final filter = ref.watch(publicDensityFilterProvider);
  return api.getPublicComplaintDensity(
    status: filter.status,
    timeframe: filter.timeframe,
  );
});
