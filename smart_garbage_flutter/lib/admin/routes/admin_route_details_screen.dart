import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import '../../core/map/sgms_map_config.dart';
import '../../core/map/jan_swachh_gvp_marker.dart';
import '../../core/map/sgms_map_utils.dart';
import '../../core/providers/route_providers.dart';
import '../../core/theme.dart';

class AdminRouteDetailsScreen extends ConsumerStatefulWidget {
  final String routeId;
  const AdminRouteDetailsScreen({super.key, required this.routeId});

  @override
  ConsumerState<AdminRouteDetailsScreen> createState() => _AdminRouteDetailsScreenState();
}

class _AdminRouteDetailsScreenState extends ConsumerState<AdminRouteDetailsScreen> {
  final MapController _mapController = MapController();

  @override
  Widget build(BuildContext context) {
    final routeAsync = ref.watch(routeDetailProvider(widget.routeId));

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.surface,
        elevation: 0,
        scrolledUnderElevation: 1,
        title: const Text('Route Monitoring', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: AppTheme.primary),
            tooltip: 'Refresh Route',
            onPressed: () => ref.invalidate(routeDetailProvider(widget.routeId)),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: routeAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(child: Text('Error loading route: $err')),
        data: (route) {
          if (route == null) {
            return const Center(child: Text('Route details not found'));
          }

          final points = route.gvpStops
              .map((s) => LatLng(s.gvp.location.latitude, s.gvp.location.longitude))
              .toList();

          Color statusColor;
          switch (route.status) {
            case 'IN_PROGRESS':
              statusColor = const Color(0xFF2563EB);
              break;
            case 'COMPLETED':
              statusColor = const Color(0xFF16A34A);
              break;
            case 'CANCELLED':
              statusColor = const Color(0xFFDC2626);
              break;
            case 'ASSIGNED':
            default:
              statusColor = AppTheme.primary;
              break;
          }

          return Column(
            children: [
              // Header Summary Card
              Container(
                padding: const EdgeInsets.all(16),
                color: AppTheme.surface,
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(route.routeId, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                            Text('Assigned to ${route.workerName}', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(route.status, style: TextStyle(fontWeight: FontWeight.bold, color: statusColor, fontSize: 11)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildMetric('${route.completedStopsCount} / ${route.totalStops}', 'Stops Done', Icons.check_circle_outline_rounded),
                        _buildMetric('${route.totalDistance.toStringAsFixed(1)} km', 'Total Distance', Icons.straighten_rounded),
                        _buildMetric('${route.estimatedDuration} min', 'Est. Time', Icons.schedule_rounded),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: route.progressPercentage,
                        backgroundColor: AppTheme.surfaceVariant,
                        valueColor: AlwaysStoppedAnimation<Color>(statusColor),
                        minHeight: 6,
                      ),
                    ),
                  ],
                ),
              ),

              // Interactive Route FlutterMap
              Expanded(
                flex: 2,
                child: FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: SgmsMapConfig.thaneCenter,
                    initialZoom: 12.8,
                    minZoom: SgmsMapConfig.minZoom,
                    maxZoom: SgmsMapConfig.maxZoom,
                    onMapReady: () {
                      if (points.isNotEmpty) {
                        SgmsMapUtils.fitMapCamera(_mapController, points, screenName: 'AdminRouteDetailsScreen');
                      }
                    },
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: SgmsMapConfig.osmTileUrl,
                      userAgentPackageName: SgmsMapConfig.userAgentPackageName,
                    ),
                    if (points.length >= 2)
                      PolylineLayer(
                        polylines: [
                          Polyline(
                            points: points,
                            color: statusColor,
                            strokeWidth: 4.0,
                          ),
                        ],
                      ),
                    MarkerLayer(
                      markers: List.generate(route.gvpStops.length, (i) {
                        final stop = route.gvpStops[i];
                        final isInProgress = stop.status == 'IN_PROGRESS';

                        return JanSwachhGvpMarker.buildMarker(
                          point: LatLng(stop.gvp.location.latitude, stop.gvp.location.longitude),
                          isSelected: isInProgress,
                        );
                      }),
                    ),
                  ],
                ),
              ),

              // Stops List Timeline
              Expanded(
                flex: 2,
                child: Container(
                  color: AppTheme.surface,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: route.gvpStops.length,
                    itemBuilder: (ctx, i) {
                      final stop = route.gvpStops[i];
                      final isCompleted = stop.status == 'COMPLETED' || stop.status == 'SKIPPED';
                      final isInProgress = stop.status == 'IN_PROGRESS';

                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: isCompleted
                              ? AppTheme.success.withValues(alpha: 0.05)
                              : (isInProgress ? AppTheme.primary.withValues(alpha: 0.05) : AppTheme.surface),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.onSurface.withValues(alpha: 0.08)),
                        ),
                        child: ListTile(
                          leading: CircleAvatar(
                            radius: 14,
                            backgroundColor: isCompleted
                                ? AppTheme.success
                                : (isInProgress ? const Color(0xFF2563EB) : AppTheme.primary),
                            child: isCompleted
                                ? const Icon(Icons.check_rounded, color: Colors.white, size: 14)
                                : Text('${i + 1}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                          ),
                          title: Text(stop.gvp.address, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          subtitle: Text('Ward ${stop.gvp.ward} • ${stop.gvp.severity}'),
                          trailing: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: isCompleted
                                  ? AppTheme.success.withValues(alpha: 0.1)
                                  : (isInProgress ? const Color(0xFF2563EB).withValues(alpha: 0.1) : Colors.grey.withValues(alpha: 0.1)),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              stop.status,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: isCompleted ? AppTheme.success : (isInProgress ? const Color(0xFF2563EB) : Colors.grey),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildMetric(String value, String label, IconData icon) {
    return Column(
      children: [
        Icon(icon, size: 16, color: AppTheme.primary),
        const SizedBox(height: 2),
        Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
        Text(label, style: const TextStyle(fontSize: 10, color: Colors.grey)),
      ],
    );
  }
}
