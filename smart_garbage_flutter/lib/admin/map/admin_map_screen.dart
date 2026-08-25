import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:intl/intl.dart';
import '../../core/theme.dart';
import '../../core/map/sgms_map_config.dart';
import '../../core/map/sgms_map_utils.dart';
import '../../core/map/sgms_base_map.dart';
import '../../core/map/sgms_heatmap_layer.dart';
import '../../shared/components/status_badge.dart';
import '../../shared/models/density_model.dart';
import '../../shared/models/gvp_model.dart';
import '../../shared/providers/density_provider.dart';
import '../../shared/providers/gvp_provider.dart';

class AdminMapScreen extends ConsumerStatefulWidget {
  const AdminMapScreen({super.key});

  @override
  ConsumerState<AdminMapScreen> createState() => _AdminMapScreenState();
}

class _AdminMapScreenState extends ConsumerState<AdminMapScreen> {
  final MapController _heatmapController = MapController();
  final MapController _gvpController = MapController();
  int _selectedView = 0; // 0 = Cleanliness Hotspots Heatmap, 1 = GVP Map

  @override
  void initState() {
    super.initState();
    debugPrint('[ADMIN-MAP] Initialized');
    debugPrint('[ADMIN-MAP] Center: 19.0760, 72.8777');
  }

  void _showZoneDetails(DensityZoneModel zone) {
    final color = SgmsMapUtils.getDensityColor(zone.densityLevel);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          decoration: const BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Zone Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'HOTSPOT ZONE ANALYTICS',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: color, letterSpacing: 1.1),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          zone.areaName,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Coordinates: ${zone.latitude.toStringAsFixed(4)}, ${zone.longitude.toStringAsFixed(4)}',
                          style: const TextStyle(color: Colors.grey, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: color, width: 1.5),
                    ),
                    child: Text(
                      zone.densityLevel,
                      style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ),
                ],
              ),
              const Divider(height: 28),

              // Status Breakdown Grid
              const Text('Complaint Status Breakdown', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              const SizedBox(height: 12),
              Row(
                children: [
                  _buildStatTile('Total', '${zone.complaintCount}', AppTheme.primary),
                  _buildStatTile('Pending', '${zone.pendingCount}', AppTheme.error),
                  _buildStatTile('Cleaning', '${zone.inProgressCount}', Colors.blue),
                  _buildStatTile('Resolved', '${zone.resolvedCount}', Colors.green),
                ],
              ),
              const SizedBox(height: 16),

              // Priority Breakdown Grid
              const Text('Priority Distribution', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              const SizedBox(height: 12),
              Row(
                children: [
                  _buildStatTile('Critical', '${zone.criticalCount}', const Color(0xFF900C3F)),
                  _buildStatTile('High', '${zone.highCount}', const Color(0xFFE67E22)),
                  _buildStatTile('Medium', '${zone.mediumCount}', const Color(0xFFF1C40F)),
                  _buildStatTile('Low', '${zone.lowCount}', const Color(0xFF2ECC71)),
                ],
              ),
              const SizedBox(height: 16),

              // Admin Operational Correlation Info
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.background,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppTheme.surfaceVariant),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.location_on_rounded, size: 16, color: Colors.orange),
                            SizedBox(width: 6),
                            Text('Nearby Active GVPs:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                          ],
                        ),
                        Text('${zone.nearbyGvpCount} Locations', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.assignment_ind_rounded, size: 16, color: AppTheme.primary),
                            SizedBox(width: 6),
                            Text('Assigned Workers:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                          ],
                        ),
                        Text('${zone.assignedWorkersCount} Workers', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.warning_amber_rounded, size: 16, color: AppTheme.error),
                            SizedBox(width: 6),
                            Text('Unassigned Issues:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                          ],
                        ),
                        Text('${zone.pendingCount} Issues',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.error)),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Close Analytics'),
                ),
              ),
            ],
          ),
        );
      },
    );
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
                    type: gvp.status.toLowerCase() == 'active' ? BadgeType.success : BadgeType.warning,
                  ),
                  StatusBadge(
                    text: gvp.severity,
                    type: gvp.severity.toLowerCase() == 'critical' ? BadgeType.error : BadgeType.info,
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

  Widget _buildStatTile(String label, String value, Color color) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Column(
          children: [
            Text(value, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: color)),
            const SizedBox(height: 2),
            Text(label, style: const TextStyle(fontSize: 10, color: Colors.grey), textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }

  void _handleMapTap(LatLng point, List<DensityZoneModel> zones) {
    if (zones.isEmpty) return;
    const Distance distance = Distance();
    DensityZoneModel? closestZone;
    double minDistanceMeters = double.infinity;

    for (var z in zones) {
      final zonePoint = LatLng(z.latitude, z.longitude);
      final d = distance.as(LengthUnit.Meter, point, zonePoint);
      if (d < minDistanceMeters) {
        minDistanceMeters = d;
        closestZone = z;
      }
    }

    if (closestZone != null && minDistanceMeters <= 1500.0) {
      _showZoneDetails(closestZone);
    }
  }

  @override
  Widget build(BuildContext context) {
    final densityAsync = ref.watch(densityDataProvider);
    final filter = ref.watch(densityFilterProvider);

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('GIS Intelligence', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.onBackground)),
            Text('Mumbai spatial density & GVP tracking', style: TextStyle(fontSize: 11, color: AppTheme.onSurface.withValues(alpha: 0.7), fontWeight: FontWeight.w500)),
          ],
        ),
        backgroundColor: AppTheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 1,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: AppTheme.onBackground),
            tooltip: 'Refresh Map Data',
            onPressed: () {
              // ignore: unused_result
              ref.refresh(densityDataProvider);
              if (_selectedView == 1) {
                ref.read(gvpListProvider.notifier).fetchGVPs();
              }
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          // Segment Control Tabs
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 6.0),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.surfaceVariant),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _selectedView = 0),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: _selectedView == 0 ? AppTheme.primary : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.local_fire_department_rounded,
                              size: 16,
                              color: _selectedView == 0 ? Colors.white : AppTheme.onSurface,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Cleanliness Hotspots',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: _selectedView == 0 ? Colors.white : AppTheme.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _selectedView = 1),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: _selectedView == 1 ? AppTheme.primary : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.location_on_rounded,
                              size: 16,
                              color: _selectedView == 1 ? Colors.white : AppTheme.onSurface,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'GVP Map',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: _selectedView == 1 ? Colors.white : AppTheme.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Main View Content
          Expanded(
            child: _selectedView == 0
                ? densityAsync.when(
                    loading: () => const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(),
                          SizedBox(height: 12),
                          Text('Loading GIS Intelligence...'),
                        ],
                      ),
                    ),
                    error: (err, stack) => Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.error_outline_rounded, size: 48, color: AppTheme.error),
                            const SizedBox(height: 12),
                            Text('Unable to load GIS heatmap: $err', textAlign: TextAlign.center),
                            const SizedBox(height: 16),
                            ElevatedButton.icon(
                              onPressed: () => ref.refresh(densityDataProvider),
                              icon: const Icon(Icons.refresh_rounded),
                              label: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    data: (data) {
                      String formattedLastUpdated = 'Just now';
                      try {
                        final dt = DateTime.parse(data.lastUpdated);
                        formattedLastUpdated = DateFormat('hh:mm:ss a').format(dt.toLocal());
                      } catch (_) {}

                      return Column(
                        children: [
                          // Admin Multi-Filter Control Bar
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  _buildFilterDropdown<String>(
                                    value: filter.status,
                                    items: const [
                                      DropdownMenuItem(value: 'all', child: Text('All Statuses')),
                                      DropdownMenuItem(value: 'pending', child: Text('Pending')),
                                      DropdownMenuItem(value: 'in_progress', child: Text('Cleaning / In Progress')),
                                      DropdownMenuItem(value: 'resolved', child: Text('Resolved')),
                                    ],
                                    onChanged: (val) {
                                      if (val != null) {
                                        ref.read(densityFilterProvider.notifier).state = filter.copyWith(status: val);
                                      }
                                    },
                                    icon: Icons.filter_alt_outlined,
                                  ),
                                  const SizedBox(width: 8),
                                  _buildFilterDropdown<String>(
                                    value: filter.priority,
                                    items: const [
                                      DropdownMenuItem(value: 'all', child: Text('All Priorities')),
                                      DropdownMenuItem(value: 'Critical', child: Text('Critical')),
                                      DropdownMenuItem(value: 'High', child: Text('High')),
                                      DropdownMenuItem(value: 'Medium', child: Text('Medium')),
                                      DropdownMenuItem(value: 'Low', child: Text('Low')),
                                    ],
                                    onChanged: (val) {
                                      if (val != null) {
                                        ref.read(densityFilterProvider.notifier).state = filter.copyWith(priority: val);
                                      }
                                    },
                                    icon: Icons.flag_outlined,
                                  ),
                                  const SizedBox(width: 8),
                                  _buildFilterDropdown<String>(
                                    value: filter.timeframe,
                                    items: const [
                                      DropdownMenuItem(value: 'all', child: Text('All Time')),
                                      DropdownMenuItem(value: 'today', child: Text('Today')),
                                      DropdownMenuItem(value: '7days', child: Text('This Week')),
                                      DropdownMenuItem(value: '30days', child: Text('This Month')),
                                    ],
                                    onChanged: (val) {
                                      if (val != null) {
                                        ref.read(densityFilterProvider.notifier).state = filter.copyWith(timeframe: val);
                                      }
                                    },
                                    icon: Icons.calendar_today_rounded,
                                  ),
                                ],
                              ),
                            ),
                          ),

                          // Admin Metrics Header
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                            child: Row(
                              children: [
                                _buildMetricSummaryCard('Total', '${data.totalComplaints}', AppTheme.primary),
                                _buildMetricSummaryCard('Critical', '${data.criticalHotspots}', const Color(0xFF900C3F)),
                                _buildMetricSummaryCard('High Density', '${data.highDensityAreas}', Colors.orange),
                                _buildMetricSummaryCard('Unresolved', '${data.unassignedComplaints}', AppTheme.error),
                              ],
                            ),
                          ),

                          // Shared Base Map Section
                          Expanded(
                            child: SgmsBaseMap(
                              mapController: _heatmapController,
                              initialCenter: SgmsMapConfig.mumbaiCenter,
                              initialZoom: SgmsMapConfig.defaultZoom,
                              onTap: (tapPos, point) => _handleMapTap(point, data.zones),
                              floatingOverlay: Stack(
                                children: [
                                  // Shared Heatmap Legend
                                  const Positioned(
                                    left: 16,
                                    right: 70,
                                    bottom: 16,
                                    child: SgmsHeatmapLegend(),
                                  ),
                                  // Last Updated Timestamp
                                  Positioned(
                                    top: 12,
                                    left: 12,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: AppTheme.surface.withValues(alpha: 0.9),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(Icons.access_time_rounded, size: 12, color: Colors.grey),
                                          const SizedBox(width: 4),
                                          Text('Updated $formattedLastUpdated',
                                              style: const TextStyle(fontSize: 10, color: Colors.grey)),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              children: [
                                // Shared GIS Heatmap Layer
                                SgmsHeatmapLayer(
                                  zones: data.zones,
                                  maxComplaintCount: data.maxComplaintCount,
                                  onZoneTap: _showZoneDetails,
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  )
                : Consumer(
                    builder: (context, ref, child) {
                      final gvpState = ref.watch(gvpListProvider);
                      List<Marker> gvpMarkers = [];
                      if (gvpState.hasValue && gvpState.value != null) {
                        for (var gvp in gvpState.value ?? []) {
                          final lat = gvp.location.latitude;
                          final lng = gvp.location.longitude;
                          if (SgmsMapUtils.isValidLatLng(lat, lng)) {
                            gvpMarkers.add(
                              Marker(
                                point: LatLng(lat, lng),
                                width: 48,
                                height: 48,
                                child: GestureDetector(
                                  onTap: () => _showGVPDetails(gvp),
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      Icon(
                                        Icons.location_on_rounded,
                                        color: gvp.severity.toLowerCase() == 'critical'
                                            ? Colors.red
                                            : (gvp.severity.toLowerCase() == 'high' ? Colors.orange : Colors.teal),
                                        size: 44,
                                      ),
                                      Positioned(
                                        top: 4,
                                        child: Container(
                                          padding: const EdgeInsets.all(3),
                                          decoration: const BoxDecoration(
                                            color: Colors.white,
                                            shape: BoxShape.circle,
                                          ),
                                          child: Text(
                                            '${gvp.complaintCount}',
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                              color: gvp.severity.toLowerCase() == 'critical'
                                                  ? Colors.red
                                                  : (gvp.severity.toLowerCase() == 'high' ? Colors.orange : Colors.teal),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }
                        }
                      }

                      return SgmsBaseMap(
                        mapController: _gvpController,
                        initialCenter: SgmsMapConfig.mumbaiCenter,
                        initialZoom: SgmsMapConfig.defaultZoom,
                        children: [
                          MarkerLayer(markers: gvpMarkers),
                        ],
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricSummaryCard(String title, String value, Color color) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.surfaceVariant),
        ),
        child: Column(
          children: [
            Text(value, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: color)),
            const SizedBox(height: 2),
            Text(title, style: const TextStyle(fontSize: 10, color: Colors.grey), textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterDropdown<T>({
    required T value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.surfaceVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppTheme.primary),
          const SizedBox(width: 6),
          DropdownButton<T>(
            value: value,
            items: items,
            onChanged: onChanged,
            underline: const SizedBox(),
            isDense: true,
            style: const TextStyle(fontSize: 12, color: AppTheme.onSurface, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
