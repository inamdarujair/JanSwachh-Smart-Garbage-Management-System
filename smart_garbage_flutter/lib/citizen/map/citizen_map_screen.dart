import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../core/theme.dart';
import '../../core/map/sgms_map_config.dart';
import '../../core/map/sgms_map_utils.dart';
import '../../core/map/sgms_base_map.dart';
import '../../core/map/jan_swachh_gvp_marker.dart';
import '../../core/map/sgms_heatmap_layer.dart';
import '../../shared/components/gvp_detail_modal_sheet.dart';
import '../../shared/models/density_model.dart';
import '../../shared/models/gvp_model.dart';
import '../../shared/providers/gvp_provider.dart';
import '../../shared/providers/public_density_provider.dart';

class CitizenMapScreen extends ConsumerStatefulWidget {
  const CitizenMapScreen({super.key});

  @override
  ConsumerState<CitizenMapScreen> createState() => _CitizenMapScreenState();
}

class _CitizenMapScreenState extends ConsumerState<CitizenMapScreen> {
  final MapController _heatmapMapController = MapController();
  final MapController _gvpMapController = MapController();
  int _selectedView = 1; // 1 = GVP Map (Default so map opens on Thane GVP dataset), 0 = Cleanliness Hotspots
  bool _isGvpMapReady = false;

  @override
  void initState() {
    super.initState();
    debugPrint('[MAP DEBUG] CitizenMapScreen initState: Initial center: ${SgmsMapConfig.thaneCenter}, Initial zoom: 13.0');
  }

  void _checkAndFitGvpCamera(List<LatLng> points) {
    if (_isGvpMapReady && points.isNotEmpty) {
      debugPrint('[MAP DEBUG] CitizenMapScreen: Both Map Engine and GVP Points ready (${points.length} points). Executing camera fit.');
      SgmsMapUtils.fitMapCamera(_gvpMapController, points, screenName: 'CitizenMapScreen');
    } else {
      debugPrint('[MAP DEBUG] CitizenMapScreen: Waiting readiness -> MapEngineReady: $_isGvpMapReady, PointsCount: ${points.length}');
    }
  }

  void _showPublicZoneDetails(DensityZoneModel zone) {
    final color = SgmsMapUtils.getDensityColor(zone.densityLevel);
    showModalBottomSheet(
      context: context,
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
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Cleanliness Hotspot',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          zone.areaName,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(Icons.location_on_rounded, size: 14, color: AppTheme.primary),
                            const SizedBox(width: 4),
                            Text(
                              '${zone.latitude.toStringAsFixed(4)}, ${zone.longitude.toStringAsFixed(4)}',
                              style: const TextStyle(color: Colors.grey, fontSize: 12),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: color, width: 1.5),
                    ),
                    child: Text(
                      zone.densityLevel,
                      style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const Text('Complaint Statistics', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              const SizedBox(height: 12),
              Row(
                children: [
                  _buildCitizenMetricTile('Total', '${zone.complaintCount}', AppTheme.primary),
                  _buildCitizenMetricTile('Pending', '${zone.pendingCount}', AppTheme.error),
                  _buildCitizenMetricTile('In Progress', '${zone.inProgressCount}', AppTheme.secondary),
                  _buildCitizenMetricTile('Resolved', '${zone.resolvedCount}', AppTheme.success),
                ],
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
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

  Widget _buildCitizenMetricTile(String label, String value, Color color) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Column(
          children: [
            Text(value, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: color)),
            const SizedBox(height: 4),
            Text(label, style: TextStyle(fontSize: 10, color: AppTheme.onBackground.withValues(alpha: 0.7), fontWeight: FontWeight.w600), textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }

  void _showGVPDetails(GVPModel gvp) {
    GvpDetailModalSheet.show(context, gvp);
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
      _showPublicZoneDetails(closestZone);
    }
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(publicDensityFilterProvider);
    final publicDensityAsync = ref.watch(publicDensityDataProvider);

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Stack(
        children: [
          // 1. Map Layer
          Positioned.fill(
            child: _selectedView == 0
                ? publicDensityAsync.when(
                    loading: () => const Center(child: CircularProgressIndicator()),
                    error: (err, stack) => Center(child: Text('Error loading map: $err')),
                    data: (densityData) {
                      return SgmsBaseMap(
                        mapController: _heatmapMapController,
                        initialCenter: SgmsMapConfig.thaneCenter,
                        initialZoom: SgmsMapConfig.defaultZoom,
                        onTap: (tapPos, point) => _handleMapTap(point, densityData.zones),
                        children: [
                          SgmsHeatmapLayer(
                            zones: densityData.zones,
                            maxComplaintCount: densityData.maxComplaintCount,
                            onZoneTap: _showPublicZoneDetails,
                          ),
                        ],
                      );
                    },
                  )
                : Consumer(
                    builder: (context, ref, child) {
                      final gvpState = ref.watch(gvpListProvider);
                      List<Marker> gvpMarkers = [];
                      List<LatLng> gvpPoints = [];
                      if (gvpState.hasValue && gvpState.value != null) {
                        for (var gvp in gvpState.value!) {
                          final lat = gvp.location.latitude;
                          final lng = gvp.location.longitude;
                          if (SgmsMapUtils.isValidLatLng(lat, lng)) {
                            gvpPoints.add(LatLng(lat, lng));
                            gvpMarkers.add(
                              JanSwachhGvpMarker.buildMarker(
                                point: LatLng(lat, lng),
                                onTap: () => _showGVPDetails(gvp),
                              ),
                            );
                          }
                        }
                        if (gvpPoints.isNotEmpty) {
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            _checkAndFitGvpCamera(gvpPoints);
                          });
                        }
                      }

                      return SgmsBaseMap(
                        mapController: _gvpMapController,
                        initialCenter: SgmsMapConfig.thaneCenter,
                        initialZoom: 13.0,
                        onMapReady: () {
                          debugPrint('[MAP DEBUG] CitizenMapScreen onMapReady fired.');
                          _isGvpMapReady = true;
                          _checkAndFitGvpCamera(gvpPoints);
                        },
                        children: [MarkerLayer(markers: gvpMarkers)],
                      );
                    },
                  ),
          ),

          // 2. Floating App Bar & Filters Layer
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                child: Column(
                  children: [
                    // Floating App Bar
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: AppTheme.surface.withValues(alpha: 0.95),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.08),
                            blurRadius: 15,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          if (Navigator.canPop(context))
                            IconButton(
                              icon: const Icon(Icons.arrow_back_rounded),
                              onPressed: () => Navigator.pop(context),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                            ),
                          if (Navigator.canPop(context)) const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Cleanliness Hotspots', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                                Text('Real-time map view', style: TextStyle(fontSize: 11, color: Colors.grey)),
                              ],
                            ),
                          ),
                          Container(
                            decoration: BoxDecoration(color: AppTheme.primary.withValues(alpha: 0.1), shape: BoxShape.circle),
                            child: IconButton(
                              icon: const Icon(Icons.refresh_rounded, color: AppTheme.primary, size: 20),
                              onPressed: () {
                                ref.invalidate(publicDensityDataProvider);
                                if (_selectedView == 1) {
                                  ref.read(gvpListProvider.notifier).fetchGVPs();
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Floating Segmented Control
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: AppTheme.surface.withValues(alpha: 0.95),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.05),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              onTap: () => setState(() => _selectedView = 0),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                decoration: BoxDecoration(
                                  color: _selectedView == 0 ? AppTheme.primary : Colors.transparent,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  'Heatmap',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: _selectedView == 0 ? Colors.white : AppTheme.onSurface,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: GestureDetector(
                              onTap: () => setState(() => _selectedView = 1),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                decoration: BoxDecoration(
                                  color: _selectedView == 1 ? AppTheme.primary : Colors.transparent,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  'GVP Map',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: _selectedView == 1 ? Colors.white : AppTheme.onSurface,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Filter row if Heatmap
                    if (_selectedView == 0)
                      Row(
                        children: [
                          Expanded(
                            child: _buildFloatingDropdown<String>(
                              value: filter.status,
                              items: const [
                                DropdownMenuItem(value: 'all', child: Text('All Statuses')),
                                DropdownMenuItem(value: 'pending', child: Text('Pending')),
                                DropdownMenuItem(value: 'in_progress', child: Text('In Progress')),
                                DropdownMenuItem(value: 'resolved', child: Text('Resolved')),
                              ],
                              onChanged: (val) {
                                if (val != null) {
                                  ref.read(publicDensityFilterProvider.notifier).state = filter.copyWith(status: val);
                                }
                              },
                              icon: Icons.filter_alt_rounded,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _buildFloatingDropdown<String>(
                              value: filter.timeframe,
                              items: const [
                                DropdownMenuItem(value: 'all', child: Text('All Time')),
                                DropdownMenuItem(value: 'today', child: Text('Today')),
                                DropdownMenuItem(value: '7days', child: Text('7 Days')),
                                DropdownMenuItem(value: '30days', child: Text('30 Days')),
                              ],
                              onChanged: (val) {
                                if (val != null) {
                                  ref.read(publicDensityFilterProvider.notifier).state = filter.copyWith(timeframe: val);
                                }
                              },
                              icon: Icons.calendar_today_rounded,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
          
          // 3. Map Overlays (Legend / Summary)
          if (_selectedView == 0)
            Positioned(
              left: 16,
              right: 16,
              bottom: 110, // Avoid bottom nav overlapping
              child: publicDensityAsync.when(
                data: (densityData) {
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Floating Summary Strip
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          color: AppTheme.surface.withValues(alpha: 0.95),
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 10, offset: const Offset(0, 4))
                          ],
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _buildMiniSummary(densityData.totalComplaints.toString(), 'Total'),
                            Container(width: 1, height: 24, color: AppTheme.onSurface.withValues(alpha: 0.2)),
                            _buildMiniSummary(densityData.criticalHotspots.toString(), 'Critical', color: Colors.red),
                            Container(width: 1, height: 24, color: AppTheme.onSurface.withValues(alpha: 0.2)),
                            _buildMiniSummary(densityData.unassignedComplaints.toString(), 'Unresolved', color: Colors.orange),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      const SgmsHeatmapLegend(),
                    ],
                  );
                },
                loading: () => const SizedBox.shrink(),
                error: (_, __) => const SizedBox.shrink(),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMiniSummary(String value, String label, {Color color = AppTheme.onBackground}) {
    return Column(
      children: [
        Text(value, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: color)),
        Text(label, style: const TextStyle(fontSize: 10, color: Colors.grey)),
      ],
    );
  }

  Widget _buildFloatingDropdown<T>({
    required T value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.surface.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 5, offset: const Offset(0, 2))],
      ),
      child: Row(
        children: [
          Icon(icon, size: 14, color: AppTheme.primary),
          const SizedBox(width: 8),
          Expanded(
            child: DropdownButton<T>(
              value: value,
              items: items,
              onChanged: onChanged,
              underline: const SizedBox(),
              isDense: true,
              isExpanded: true,
              icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 16),
              style: const TextStyle(fontSize: 12, color: AppTheme.onBackground, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}
