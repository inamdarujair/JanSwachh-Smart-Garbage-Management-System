import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/map/sgms_map_config.dart';
import '../../core/map/jan_swachh_gvp_marker.dart';
import '../../core/map/sgms_map_utils.dart';
import '../../core/providers/route_providers.dart';
import '../../core/auth_provider.dart';
import '../../core/theme.dart';
import '../../shared/components/app_card.dart';
import '../../shared/components/status_badge.dart';
import '../gvp/gvp_work_details_screen.dart';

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

  String _formatTime(DateTime? dt) {
    if (dt == null) return 'N/A';
    final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final minute = dt.minute.toString().padLeft(2, '0');
    final ampm = dt.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$minute $ampm';
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final workerUser = authState.user;
    final activeRouteAsync = ref.watch(workerActiveRouteProvider);

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.surface,
        elevation: 0,
        scrolledUnderElevation: 1,
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: AppTheme.primary.withValues(alpha: 0.15),
              child: Text(
                workerUser?.name.isNotEmpty == true ? workerUser!.name[0].toUpperCase() : 'W',
                style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primary, fontSize: 16),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          workerUser?.name ?? 'Field Worker',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppTheme.onBackground),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppTheme.success.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppTheme.success.withValues(alpha: 0.3)),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.circle, size: 6, color: AppTheme.success),
                            SizedBox(width: 4),
                            Text('ON DUTY', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: AppTheme.success)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  Text(
                    'Thane Municipal Corporation',
                    style: TextStyle(fontSize: 11, color: AppTheme.onSurface.withValues(alpha: 0.6)),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: AppTheme.primary),
            tooltip: 'Refresh Route',
            onPressed: () => ref.invalidate(workerActiveRouteProvider),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: activeRouteAsync.when(
        loading: () => _buildLoadingSkeleton(),
        error: (err, stack) => _buildErrorState(err),
        data: (route) {
          if (route == null) {
            return _buildNoActiveRouteState();
          }

          final points = route.gvpStops
              .map((s) => LatLng(s.gvp.location.latitude, s.gvp.location.longitude))
              .toList();

          final currentStop = route.currentStop;
          final isRouteStarted = route.status == 'IN_PROGRESS';
          final isRouteCompleted = route.status == 'COMPLETED';

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 90), // Bottom padding for floating navigation
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // PAGE TITLE
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'My Assigned Route',
                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20, color: AppTheme.onBackground, letterSpacing: -0.3),
                        ),
                        Text(
                          'Thane District Waste Collection Path',
                          style: TextStyle(fontSize: 12, color: AppTheme.onSurface.withValues(alpha: 0.7), fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                    IconButton(
                      icon: const Icon(Icons.sync_rounded, color: AppTheme.primary, size: 22),
                      tooltip: 'Sync Route',
                      onPressed: () => ref.invalidate(workerActiveRouteProvider),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // ROUTE SUMMARY CARD
                _buildRouteSummaryCard(route, isRouteStarted, isRouteCompleted),
                const SizedBox(height: 16),

                // NEXT STOP HERO CARD
                if (currentStop != null && !isRouteCompleted) ...[
                  _buildNextStopHeroCard(currentStop),
                  const SizedBox(height: 16),
                ] else if (isRouteCompleted) ...[
                  _buildRouteCompletedCard(route),
                  const SizedBox(height: 16),
                ],

                // ROUTE MAP SECTION
                const Row(
                  children: [
                    Icon(Icons.map_rounded, size: 18, color: AppTheme.primary),
                    SizedBox(width: 6),
                    Text(
                      'ROUTE OVERVIEW MAP',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, letterSpacing: 0.5, color: AppTheme.onBackground),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _buildRouteMap(points, route, currentStop),
                const SizedBox(height: 20),

                // ROUTE STOPS LIST SECTION
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.format_list_numbered_rounded, size: 18, color: AppTheme.primary),
                        const SizedBox(width: 6),
                        Text(
                          'ROUTE STOPS (${route.gvpStops.length})',
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, letterSpacing: 0.5, color: AppTheme.onBackground),
                        ),
                      ],
                    ),
                    Text(
                      'Tap any stop for proof & details',
                      style: TextStyle(fontSize: 11, color: AppTheme.onSurface.withValues(alpha: 0.6), fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _buildStopsList(route, currentStop),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildLoadingSkeleton() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Container(
            height: 140,
            decoration: BoxDecoration(
              color: AppTheme.surfaceVariant.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            height: 160,
            decoration: BoxDecoration(
              color: AppTheme.surfaceVariant.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            height: 200,
            decoration: BoxDecoration(
              color: AppTheme.surfaceVariant.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(Object err) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline_rounded, size: 54, color: AppTheme.error),
            const SizedBox(height: 14),
            const Text('Unable to load your route', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.onBackground)),
            const SizedBox(height: 8),
            Text('$err', textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Colors.grey)),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () => ref.invalidate(workerActiveRouteProvider),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try Again'),
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primary, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoActiveRouteState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: AppTheme.primary.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.alt_route_rounded, size: 60, color: AppTheme.primary),
            ),
            const SizedBox(height: 20),
            const Text(
              'No Active Route Assigned',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppTheme.onBackground),
            ),
            const SizedBox(height: 10),
            Text(
              'Your supervisor has not assigned an active cleaning route today.\nCheck back later or contact Admin.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: AppTheme.onSurface.withValues(alpha: 0.7), height: 1.4),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () => ref.invalidate(workerActiveRouteProvider),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Refresh Route'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRouteSummaryCard(dynamic route, bool isRouteStarted, bool isRouteCompleted) {
    final startTimeStr = route.startedAt != null
        ? _formatTime(route.startedAt)
        : (route.assignedAt != null ? _formatTime(route.assignedAt) : '08:45 AM');

    final pct = (route.progressPercentage * 100).round();

    return AppCard(
      padding: const EdgeInsets.all(18),
      color: AppTheme.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    route.routeId,
                    style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: AppTheme.onBackground, letterSpacing: -0.2),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isRouteStarted ? 'Started: $startTimeStr' : 'Assigned: $startTimeStr',
                    style: TextStyle(fontSize: 12, color: AppTheme.onSurface.withValues(alpha: 0.6), fontWeight: FontWeight.w500),
                  ),
                ],
              ),
              if (!isRouteStarted && !isRouteCompleted)
                ElevatedButton.icon(
                  onPressed: _actionLoading ? null : () => _startRoute(route.id),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                  label: const Text('Start Route', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                )
              else
                StatusBadge(
                  text: route.status.toUpperCase(),
                  type: isRouteCompleted ? BadgeType.success : BadgeType.info,
                ),
            ],
          ),
          const SizedBox(height: 16),

          // 3 METRICS GRID
          Row(
            children: [
              Expanded(
                child: _buildMetricTile('${route.totalStops}', 'Stops', Icons.place_rounded, AppTheme.primary),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildMetricTile('${route.totalDistance.toStringAsFixed(1)} km', 'Distance', Icons.straighten_rounded, AppTheme.secondary),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildMetricTile('${route.estimatedDuration} min', 'Est. Time', Icons.schedule_rounded, AppTheme.warning),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // PROGRESS DISPLAY
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Progress: ${route.completedStopsCount} of ${route.totalStops} Stops Completed',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.onBackground),
              ),
              Text(
                '$pct%',
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppTheme.primary),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: route.progressPercentage,
              backgroundColor: AppTheme.surfaceVariant,
              valueColor: AlwaysStoppedAnimation<Color>(isRouteCompleted ? AppTheme.success : AppTheme.primary),
              minHeight: 8,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricTile(String value, String label, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.15)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(height: 4),
          Text(value, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: color)),
          Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Colors.grey)),
        ],
      ),
    );
  }

  Widget _buildNextStopHeroCard(dynamic currentStop) {
    final severity = currentStop.gvp.severity;
    final isCritical = severity == 'Critical' || severity == 'High';

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.primary.withValues(alpha: 0.4), width: 1.5),
        boxShadow: [
          BoxShadow(color: AppTheme.primary.withValues(alpha: 0.08), blurRadius: 16, offset: const Offset(0, 6)),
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
                decoration: BoxDecoration(
                  color: AppTheme.primary,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'NEXT STOP #${currentStop.sequence}',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 11, letterSpacing: 0.3),
                ),
              ),
              StatusBadge(
                text: severity.toUpperCase(),
                type: isCritical ? BadgeType.error : BadgeType.warning,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            currentStop.gvp.address,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppTheme.onBackground),
          ),
          const SizedBox(height: 4),
          Text(
            'Ward ${currentStop.gvp.ward} • ${currentStop.gvp.prabhagSamiti} • Thane',
            style: TextStyle(fontSize: 12, color: AppTheme.onSurface.withValues(alpha: 0.7), fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 16),

          // CTAS
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _launchMapNavigation(
                    currentStop.gvp.location.latitude,
                    currentStop.gvp.location.longitude,
                    currentStop.gvp.address,
                  ),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.navigation_rounded, size: 16),
                  label: const Text('Navigate'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => GVPWorkDetailsScreen(gvp: currentStop.gvp),
                      ),
                    ).then((_) {
                      ref.invalidate(workerActiveRouteProvider);
                    });
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.cleaning_services_rounded, size: 18),
                  label: const Text(
                    'Clean & Verify Stop →',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRouteCompletedCard(dynamic route) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.success.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.success.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(
              color: AppTheme.success,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.check_rounded, color: Colors.white, size: 28),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('🎉 All Route Stops Completed!', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppTheme.onBackground)),
                SizedBox(height: 4),
                Text('Great work! Your municipal route has been fully verified and closed.', style: TextStyle(fontSize: 12, color: Colors.grey)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRouteMap(List<LatLng> points, dynamic route, dynamic currentStop) {
    return Container(
      height: 210,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.surfaceVariant),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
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
    );
  }

  Widget _buildStopsList(dynamic route, dynamic currentStop) {
    return Column(
      children: List.generate(route.gvpStops.length, (i) {
        final stop = route.gvpStops[i];
        final isCompleted = stop.status == 'COMPLETED';
        final isCurrent = currentStop?.id == stop.id && !isCompleted;

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            color: isCompleted
                ? AppTheme.success.withValues(alpha: 0.05)
                : (isCurrent ? AppTheme.primary.withValues(alpha: 0.07) : AppTheme.surface),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isCurrent
                  ? AppTheme.primary
                  : (isCompleted ? AppTheme.success.withValues(alpha: 0.3) : AppTheme.surfaceVariant),
              width: isCurrent ? 1.5 : 1.0,
            ),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => GVPWorkDetailsScreen(gvp: stop.gvp),
                ),
              ).then((_) {
                ref.invalidate(workerActiveRouteProvider);
              });
            },
            leading: CircleAvatar(
              radius: 16,
              backgroundColor: isCompleted
                  ? AppTheme.success
                  : (isCurrent ? AppTheme.primary : Colors.grey.shade400),
              child: isCompleted
                  ? const Icon(Icons.check_rounded, color: Colors.white, size: 16)
                  : Text(
                      stop.sequence.toString().padLeft(2, '0'),
                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                    ),
            ),
            title: Text(
              stop.gvp.address,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppTheme.onBackground),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              'Ward ${stop.gvp.ward} • ${stop.gvp.prabhagSamiti}',
              style: TextStyle(fontSize: 11, color: AppTheme.onSurface.withValues(alpha: 0.6)),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                StatusBadge(
                  text: isCompleted ? '✓ COMPLETED' : (isCurrent ? '● NEXT STOP' : 'PENDING'),
                  type: isCompleted ? BadgeType.success : (isCurrent ? BadgeType.info : BadgeType.neutral),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.chevron_right_rounded, color: Colors.grey, size: 20),
              ],
            ),
          ),
        );
      }),
    );
  }
}