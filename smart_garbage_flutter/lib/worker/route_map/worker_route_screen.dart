import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/map/sgms_map_config.dart';
import '../../core/map/jan_swachh_gvp_marker.dart';
import '../../core/map/sgms_map_utils.dart';
import '../../core/providers/route_providers.dart';
import '../../core/theme.dart';
import '../cleaning_proof/cleaning_proof_screen.dart';

class WorkerRouteScreen extends ConsumerStatefulWidget {
  const WorkerRouteScreen({super.key});

  @override
  ConsumerState<WorkerRouteScreen> createState() => _WorkerRouteScreenState();
}

class _WorkerRouteScreenState extends ConsumerState<WorkerRouteScreen> {
  final MapController _mapController = MapController();
  bool _actionLoading = false;

  Future<void> _launchMapNavigation(double lat, double lng, String address) async {
    final googleMapsUrl = Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lng');
    try {
      if (await canLaunchUrl(googleMapsUrl)) {
        await launchUrl(googleMapsUrl, mode: LaunchMode.externalApplication);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Navigating to $address ($lat, $lng)')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Navigating to $address ($lat, $lng)')),
        );
      }
    }
  }

  Future<void> _startRoute(String routeId) async {
    setState(() => _actionLoading = true);
    final routeService = ref.read(routeServiceProvider);
    final res = await routeService.startRoute(routeId);
    if (mounted) {
      setState(() => _actionLoading = false);
      if (res.success) {
        ref.invalidate(workerActiveRouteProvider);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('🟢 Route Started! Follow ordered stops.'), backgroundColor: AppTheme.success),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(res.message), backgroundColor: AppTheme.error),
        );
      }
    }
  }

  Future<void> _updateStopStatus(String routeId, String gvpId, String status) async {
    setState(() => _actionLoading = true);
    final routeService = ref.read(routeServiceProvider);
    final res = await routeService.updateStopStatus(
      routeId: routeId,
      gvpId: gvpId,
      status: status,
    );
    if (mounted) {
      setState(() => _actionLoading = false);
      if (res.success) {
        ref.invalidate(workerActiveRouteProvider);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(status == 'COMPLETED' ? '✓ Stop Completed! Next stop highlighted.' : 'Work Started on Stop.'),
            backgroundColor: AppTheme.success,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(res.message), backgroundColor: AppTheme.error),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeRouteAsync = ref.watch(workerActiveRouteProvider);

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.surface,
        elevation: 0,
        scrolledUnderElevation: 1,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('My Assigned Route', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: AppTheme.onBackground)),
            Text('Thane District Waste Collection Path', style: TextStyle(fontSize: 11, color: AppTheme.onSurface.withValues(alpha: 0.7))),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: AppTheme.primary),
            tooltip: 'Refresh Route',
            onPressed: () => ref.invalidate(workerActiveRouteProvider),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: activeRouteAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(child: Text('Error loading route: $err')),
        data: (route) {
          if (route == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: AppTheme.primary.withValues(alpha: 0.08),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.alt_route_rounded, size: 56, color: AppTheme.primary),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'No Active Route Assigned',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.onBackground),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Your supervisor has not assigned an active route today.\nCheck Available Tasks or contact Admin.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: AppTheme.onSurface.withValues(alpha: 0.7)),
                    ),
                  ],
                ),
              ),
            );
          }

          final points = route.gvpStops
              .map((s) => LatLng(s.gvp.location.latitude, s.gvp.location.longitude))
              .toList();

          final currentStop = route.currentStop;
          final isRouteStarted = route.status == 'IN_PROGRESS';
          final isRouteCompleted = route.status == 'COMPLETED';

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
                            Text('Progress: ${route.completedStopsCount} of ${route.totalStops} Stops', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                          ],
                        ),
                        if (!isRouteStarted && !isRouteCompleted)
                          ElevatedButton.icon(
                            onPressed: _actionLoading ? null : () => _startRoute(route.id),
                            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primary, foregroundColor: Colors.white),
                            icon: const Icon(Icons.play_arrow_rounded, size: 18),
                            label: const Text('Start Route', style: TextStyle(fontWeight: FontWeight.bold)),
                          )
                        else
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: isRouteCompleted ? AppTheme.success.withValues(alpha: 0.12) : const Color(0xFF2563EB).withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              route.status,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: isRouteCompleted ? AppTheme.success : const Color(0xFF2563EB),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildMetric('${route.totalStops}', 'Stops', Icons.place_rounded),
                        _buildMetric('${route.totalDistance.toStringAsFixed(1)} km', 'Distance', Icons.straighten_rounded),
                        _buildMetric('${route.estimatedDuration} min', 'Est. Time', Icons.schedule_rounded),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: route.progressPercentage,
                        backgroundColor: AppTheme.surfaceVariant,
                        valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.primary),
                        minHeight: 6,
                      ),
                    ),
                  ],
                ),
              ),

              // NEXT STOP HERO CARD
              if (currentStop != null && !isRouteCompleted)
                Container(
                  margin: const EdgeInsets.all(12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppTheme.primary.withValues(alpha: 0.3), width: 1.5),
                    boxShadow: [
                      BoxShadow(color: AppTheme.primary.withValues(alpha: 0.08), blurRadius: 12, offset: const Offset(0, 4)),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(color: AppTheme.primary, borderRadius: BorderRadius.circular(12)),
                            child: Text(
                              'NEXT STOP #${currentStop.sequence}',
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: currentStop.gvp.severity == 'Critical' || currentStop.gvp.severity == 'High'
                                  ? AppTheme.error.withValues(alpha: 0.1)
                                  : AppTheme.warning.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              currentStop.gvp.severity.toUpperCase(),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: currentStop.gvp.severity == 'Critical' || currentStop.gvp.severity == 'High'
                                    ? AppTheme.error
                                    : AppTheme.warning,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(currentStop.gvp.address, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.onBackground)),
                      const SizedBox(height: 4),
                      Text('Ward ${currentStop.gvp.ward} • ${currentStop.gvp.prabhagSamiti}', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                      const SizedBox(height: 14),

                      // Action Buttons Bar
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _launchMapNavigation(
                                currentStop.gvp.location.latitude,
                                currentStop.gvp.location.longitude,
                                currentStop.gvp.address,
                              ),
                              icon: const Icon(Icons.navigation_rounded, size: 16),
                              label: const Text('Navigate'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (currentStop.status == 'PENDING')
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: _actionLoading
                                    ? null
                                    : () => _updateStopStatus(route.id, currentStop.gvp.id, 'IN_PROGRESS'),
                                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2563EB), foregroundColor: Colors.white),
                                icon: const Icon(Icons.play_arrow_rounded, size: 16),
                                label: const Text('Start Work'),
                              ),
                            )
                          else
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(builder: (ctx) => const CleaningProofScreen()),
                                  );
                                },
                                style: ElevatedButton.styleFrom(backgroundColor: AppTheme.warning, foregroundColor: Colors.white),
                                icon: const Icon(Icons.camera_alt_rounded, size: 16),
                                label: const Text('Proof'),
                              ),
                            ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: _actionLoading
                                  ? null
                                  : () => _updateStopStatus(route.id, currentStop.gvp.id, 'COMPLETED'),
                              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.success, foregroundColor: Colors.white),
                              icon: const Icon(Icons.check_circle_rounded, size: 16),
                              label: const Text('Complete'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

              // Interactive Route FlutterMap
              Expanded(
                child: FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: SgmsMapConfig.thaneCenter,
                    initialZoom: 12.8,
                    minZoom: SgmsMapConfig.minZoom,
                    maxZoom: SgmsMapConfig.maxZoom,
                    onMapReady: () {
                      if (points.isNotEmpty) {
                        SgmsMapUtils.fitMapCamera(_mapController, points, screenName: 'WorkerRouteScreen');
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
                          Polyline(points: points, color: AppTheme.primary, strokeWidth: 4.0),
                        ],
                      ),
                    MarkerLayer(
                      markers: List.generate(route.gvpStops.length, (i) {
                        final stop = route.gvpStops[i];
                        final isCurrent = currentStop?.id == stop.id;

                        return JanSwachhGvpMarker.buildMarker(
                          point: LatLng(stop.gvp.location.latitude, stop.gvp.location.longitude),
                          isSelected: isCurrent,
                        );
                      }),
                    ),
                  ],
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