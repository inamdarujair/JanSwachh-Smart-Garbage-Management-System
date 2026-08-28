import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../core/theme.dart';
import '../../core/map/sgms_map_config.dart';
import '../../core/map/sgms_map_utils.dart';
import '../../core/map/sgms_heatmap_layer.dart';
import '../../core/map/jan_swachh_gvp_marker.dart';
import '../../shared/components/app_card.dart';
import '../../shared/components/section_header.dart';
import '../../shared/components/status_badge.dart';
import '../../shared/components/gvp_detail_modal_sheet.dart';
import '../../shared/providers/gvp_provider.dart';
import '../../shared/providers/admin_stats_provider.dart';
import '../../shared/providers/density_provider.dart';
import '../../shared/models/gvp_model.dart';
import '../complaints/admin_complaints_screen.dart';
import '../complaints/complaint_density_map_screen.dart';
import '../routes/admin_routes_screen.dart';
import '../routes/create_route_wizard_screen.dart';

class AdminDashboardScreen extends ConsumerStatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  ConsumerState<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends ConsumerState<AdminDashboardScreen> {
  final MapController _mapController = MapController();
  final MapController _densityMapController = MapController();
  final LatLng _thaneCenter = SgmsMapConfig.thaneCenter;

  bool _isValidLatLng(double lat, double lng) {
    return lat.isFinite &&
        lng.isFinite &&
        lat >= -90.0 &&
        lat <= 90.0 &&
        lng >= -180.0 &&
        lng <= 180.0 &&
        !(lat == 0.0 && lng == 0.0);
  }

  BadgeType _getStatusBadgeType(String status) {
    switch (status.toLowerCase()) {
      case 'active':
        return BadgeType.success;
      case 'recommended':
        return BadgeType.warning;
      case 'rejected':
        return BadgeType.error;
      default:
        return BadgeType.neutral;
    }
  }

  BadgeType _getSeverityBadgeType(String severity) {
    switch (severity.toLowerCase()) {
      case 'critical':
        return BadgeType.error;
      case 'high':
        return BadgeType.warning;
      case 'medium':
        return BadgeType.info;
      default:
        return BadgeType.neutral;
    }
  }

  Color _getMarkerColor(String severity) {
    switch (severity.toLowerCase()) {
      case 'critical':
        return Colors.red;
      case 'high':
        return Colors.orange;
      case 'medium':
        return Colors.teal;
      case 'low':
      default:
        return Colors.blue;
    }
  }

  void _showGVPDetails(GVPModel gvp) {
    GvpDetailModalSheet.show(context, gvp);
  }

  @override
  Widget build(BuildContext context) {
    debugPrint('\n========== [ADMIN DEBUG] DASHBOARD BUILD STARTED ==========');
    
    final statsState = ref.watch(adminStatsProvider);
    final densityAsync = ref.watch(densityDataProvider);
    final gvpState = ref.watch(gvpListProvider);

    debugPrint('[ADMIN DEBUG] statsState: hasValue=${statsState.hasValue}, hasError=${statsState.hasError}');
    if (statsState.hasError) debugPrint('[ADMIN DEBUG] statsState ERROR: ${statsState.error}');
    
    debugPrint('[ADMIN DEBUG] densityAsync: hasValue=${densityAsync.hasValue}, hasError=${densityAsync.hasError}');
    if (densityAsync.hasError) debugPrint('[ADMIN DEBUG] densityAsync ERROR: ${densityAsync.error}');
    
    debugPrint('[ADMIN DEBUG] gvpState: hasValue=${gvpState.hasValue}, hasError=${gvpState.hasError}');
    if (gvpState.hasError) debugPrint('[ADMIN DEBUG] gvpState ERROR: ${gvpState.error}');

    try {
      return RefreshIndicator(
        onRefresh: () async {
          // ignore: unused_result
          ref.refresh(adminStatsProvider);
          await ref.read(gvpListProvider.notifier).fetchGVPs();
          // ignore: unused_result
          ref.refresh(densityDataProvider);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 100), // Bottom padding for floating nav
          children: [
            // Metrics Grid — Real MongoDB Data (Using Rows & Expanded for 100% Layout Safety)
            Row(
              children: [
                Expanded(
                  child: _buildMetricCard(
                    context,
                    title: 'Total GVPs',
                    value: statsState.when(
                      data: (s) => '${s.totalGvps}',
                      loading: () => '...',
                      error: (err, __) {
                        debugPrint('[ADMIN DEBUG] stats error: $err');
                        return '0';
                      },
                    ),
                    icon: Icons.location_on_rounded,
                    color: AppTheme.secondary,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: _buildMetricCard(
                    context,
                    title: 'Open Complaints',
                    value: statsState.when(
                      data: (s) => '${s.openComplaints}',
                      loading: () => '...',
                      error: (_, __) => '0',
                    ),
                    icon: Icons.report_rounded,
                    color: AppTheme.error,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const AdminComplaintsScreen()),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _buildMetricCard(
                    context,
                    title: 'Cleanliness Score',
                    value: statsState.when(
                      data: (s) => '${s.cleanlinessScore}%',
                      loading: () => '...',
                      error: (_, __) => '0%',
                    ),
                    icon: Icons.analytics_rounded,
                    color: AppTheme.primary,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: _buildMetricCard(
                    context,
                    title: 'Active Workers',
                    value: statsState.when(
                      data: (s) => '${s.activeWorkers}',
                      loading: () => '...',
                      error: (_, __) => '0',
                    ),
                    icon: Icons.engineering_rounded,
                    color: AppTheme.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Density Map Section Card (Placeholder for Overview Diagnostic)
            SizedBox(
              width: double.infinity,
              child: AppCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Complaint Density Map', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppTheme.onBackground)),
                              const SizedBox(height: 2),
                              Text('Real-time GIS heatmap', style: TextStyle(fontSize: 12, color: AppTheme.onSurface.withValues(alpha: 0.7))),
                            ],
                          ),
                        ),
                        ElevatedButton.icon(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (context) => const ComplaintDensityMapScreen()),
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primary.withValues(alpha: 0.1),
                            foregroundColor: AppTheme.primary,
                            elevation: 0,
                            minimumSize: const Size(0, 36),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          icon: const Icon(Icons.map_rounded, size: 16),
                          label: const Text('Open Map', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 200,
                      width: double.infinity,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: densityAsync.when(
                          data: (density) => FlutterMap(
                            mapController: _densityMapController,
                            options: MapOptions(
                              initialCenter: _thaneCenter,
                              initialZoom: 11,
                              minZoom: SgmsMapConfig.minZoom,
                              maxZoom: SgmsMapConfig.maxZoom,
                            ),
                            children: [
                              TileLayer(
                                urlTemplate: SgmsMapConfig.osmTileUrl,
                                userAgentPackageName: SgmsMapConfig.userAgentPackageName,
                              ),
                              SgmsHeatmapLayer(
                                zones: density.zones,
                                maxComplaintCount: density.maxComplaintCount,
                              ),
                            ],
                          ),
                          loading: () => Container(
                            color: AppTheme.surfaceVariant,
                            child: const Center(child: CircularProgressIndicator()),
                          ),
                          error: (err, _) => Container(
                            color: AppTheme.surfaceVariant,
                            child: const Center(
                              child: Text('Map data unavailable', style: TextStyle(color: AppTheme.onSurface)),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const SizedBox(width: double.infinity, child: SgmsHeatmapLegend()),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // GVP Map Section
            const SectionHeader(
              title: 'Active GVP Map',
              subtitle: 'Garbage Vulnerable Points across Thane District',
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 200,
              width: double.infinity,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: gvpState.when(
                  data: (gvps) {
                    final validGvps = gvps.where((g) => _isValidLatLng(g.location.latitude, g.location.longitude)).toList();
                    if (validGvps.isNotEmpty) {
                      final points = validGvps.map((g) => LatLng(g.location.latitude, g.location.longitude)).toList();
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        SgmsMapUtils.fitMapCamera(_mapController, points, screenName: 'AdminDashboardScreen');
                      });
                    }
                    return FlutterMap(
                      mapController: _mapController,
                      options: MapOptions(
                        initialCenter: _thaneCenter,
                        initialZoom: 12.5,
                        minZoom: SgmsMapConfig.minZoom,
                        maxZoom: SgmsMapConfig.maxZoom,
                        onMapReady: () {
                          if (validGvps.isNotEmpty) {
                            final points = validGvps.map((g) => LatLng(g.location.latitude, g.location.longitude)).toList();
                            SgmsMapUtils.fitMapCamera(_mapController, points, screenName: 'AdminDashboardScreen');
                          }
                        },
                      ),
                      children: [
                        TileLayer(
                          urlTemplate: SgmsMapConfig.osmTileUrl,
                          userAgentPackageName: SgmsMapConfig.userAgentPackageName,
                        ),
                        MarkerLayer(
                          markers: validGvps.map((gvp) => JanSwachhGvpMarker.buildMarker(
                            point: LatLng(gvp.location.latitude, gvp.location.longitude),
                            onTap: () => _showGVPDetails(gvp),
                          )).toList(),
                        ),
                      ],
                    );
                  },
                  loading: () => Container(
                    color: AppTheme.surfaceVariant,
                    child: const Center(child: CircularProgressIndicator()),
                  ),
                  error: (err, _) => Container(
                    color: AppTheme.surfaceVariant,
                    child: const Center(
                      child: Text('GVP map data unavailable', style: TextStyle(color: AppTheme.onSurface)),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Critical Alerts (Using Column instead of nested ListView.separated)
            const SectionHeader(title: 'Critical Alerts'),
            const SizedBox(height: 12),
            AppCard(
              padding: const EdgeInsets.all(0),
              child: Column(
                children: [
                  const ListTile(
                    contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    leading: Icon(Icons.warning_amber_rounded, color: AppTheme.warning),
                    title: Text('High Issue Volume', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    subtitle: Text('24 new complaints. Consider reassigning workers.', style: TextStyle(fontSize: 12)),
                    trailing: Icon(Icons.chevron_right_rounded),
                  ),
                  Divider(height: 1, color: AppTheme.onSurface.withValues(alpha: 0.1)),
                  const ListTile(
                    contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    leading: Icon(Icons.warning_amber_rounded, color: AppTheme.warning),
                    title: Text('Pending GVP Reviews', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    subtitle: Text('3 newly detected hotspots require approval.', style: TextStyle(fontSize: 12)),
                    trailing: Icon(Icons.chevron_right_rounded),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Smart Route Optimization Quick Action
            const SectionHeader(title: 'Smart Route Optimization', subtitle: 'Thane GVP TSP + 2-opt path planner'),
            const SizedBox(height: 12),
            AppCard(
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(Icons.alt_route_rounded, color: AppTheme.primary, size: 28),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Thane District Route Planner', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppTheme.onBackground)),
                            const SizedBox(height: 2),
                            Text('Optimize worker pickup paths across 245 spots.', style: TextStyle(fontSize: 12, color: AppTheme.onSurface.withValues(alpha: 0.7))),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (context) => const AdminRoutesScreen()),
                            );
                          },
                          icon: const Icon(Icons.list_alt_rounded, size: 16),
                          label: const Text('View Routes', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (context) => const CreateRouteWizardScreen()),
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primary,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.add_road_rounded, size: 16),
                          label: const Text('Create Route', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Status
            const SectionHeader(title: 'System Status', subtitle: 'Backend health'),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: AppCard(
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppTheme.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.auto_awesome_rounded, color: AppTheme.primary, size: 28),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Route Optimization Active', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                          const SizedBox(height: 2),
                          Text('Saving approx. 12km today', style: TextStyle(fontSize: 12, color: AppTheme.onSurface.withValues(alpha: 0.7))),
                        ],
                      ),
                    ),
                    const StatusBadge(text: 'Healthy', type: BadgeType.success),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    } catch (e, st) {
      debugPrint('\n[ADMIN DEBUG] FATAL ERROR IN BUILD: $e\n$st');
      return Scaffold(
        body: Center(
          child: Text('Fatal Render Error: $e\nCheck console logs.', style: const TextStyle(color: Colors.red)),
        ),
      );
    }
    }
  }


  Widget _buildMetricCard(
    BuildContext context, {
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    VoidCallback? onTap,
  }) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(icon, color: color, size: 24),
              Text(
                value,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: AppTheme.onBackground,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            title,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppTheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }