import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../core/theme.dart';
import '../../core/map/sgms_map_config.dart';
import '../../core/map/sgms_heatmap_layer.dart';
import '../../shared/components/app_card.dart';
import '../../shared/components/section_header.dart';
import '../../shared/components/status_badge.dart';
import '../../shared/providers/gvp_provider.dart';
import '../../shared/providers/admin_stats_provider.dart';
import '../../shared/providers/density_provider.dart';
import '../../shared/models/gvp_model.dart';
import '../complaints/admin_complaints_screen.dart';
import '../complaints/complaint_density_map_screen.dart';

class AdminDashboardScreen extends ConsumerStatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  ConsumerState<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends ConsumerState<AdminDashboardScreen> {
  final MapController _mapController = MapController();
  final MapController _densityMapController = MapController();
  final LatLng _mumbaiCenter = SgmsMapConfig.mumbaiCenter;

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
    final lat = gvp.location.latitude;
    final lng = gvp.location.longitude;
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                gvp.title,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(Icons.location_on_outlined, size: 16, color: Colors.grey),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      gvp.address.isNotEmpty ? gvp.address : 'Mumbai',
                      style: const TextStyle(color: Colors.grey, fontSize: 13),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  StatusBadge(
                    text: gvp.status,
                    type: _getStatusBadgeType(gvp.status),
                  ),
                  StatusBadge(
                    text: gvp.severity,
                    type: _getSeverityBadgeType(gvp.severity),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  const Icon(Icons.report_rounded, color: AppTheme.onSurface, size: 20),
                  const SizedBox(width: 8),
                  Text('${gvp.complaintCount} Complaints Reported', style: const TextStyle(color: AppTheme.onSurface)),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.engineering_rounded, color: AppTheme.onSurface, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    gvp.workerName != null
                        ? 'Assigned Worker: ${gvp.workerName}'
                        : (gvp.hasWorker ? 'Worker Assigned' : 'No Worker Assigned'),
                    style: const TextStyle(color: AppTheme.onSurface),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.my_location_rounded, color: AppTheme.onSurface, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    'Coordinates: ${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}',
                    style: const TextStyle(color: AppTheme.onSurface, fontSize: 13),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Close'),
                ),
              ),
            ],
          ),
        );
      },
    );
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
                              initialCenter: _mumbaiCenter,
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
              subtitle: 'Garbage Vulnerable Points across Mumbai',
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
                    return FlutterMap(
                      mapController: _mapController,
                      options: MapOptions(
                        initialCenter: _mumbaiCenter,
                        initialZoom: 11,
                        minZoom: SgmsMapConfig.minZoom,
                        maxZoom: SgmsMapConfig.maxZoom,
                      ),
                      children: [
                        TileLayer(
                          urlTemplate: SgmsMapConfig.osmTileUrl,
                          userAgentPackageName: SgmsMapConfig.userAgentPackageName,
                        ),
                        MarkerLayer(
                          markers: validGvps.map((gvp) => Marker(
                            point: LatLng(gvp.location.latitude, gvp.location.longitude),
                            width: 36,
                            height: 36,
                            child: GestureDetector(
                              onTap: () => _showGVPDetails(gvp),
                              child: Icon(
                                Icons.location_on_rounded,
                                color: _getMarkerColor(gvp.severity),
                                size: 32,
                              ),
                            ),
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