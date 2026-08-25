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
  int _selectedView = 0; // 0 = Cleanliness Hotspots Heatmap (Default), 1 = GVP Map

  @override
  void initState() {
    super.initState();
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
    final lat = gvp.location.latitude;
    final lng = gvp.location.longitude;
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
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
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.location_on_rounded, size: 16, color: AppTheme.primary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      gvp.address.isNotEmpty ? gvp.address : 'Mumbai',
                      style: const TextStyle(color: Colors.grey, fontSize: 13),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  StatusBadge(text: gvp.status, type: _getStatusBadgeType(gvp.status)),
                  StatusBadge(text: gvp.severity, type: _getSeverityBadgeType(gvp.severity)),
                ],
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceVariant,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.report_rounded, color: AppTheme.onBackground, size: 20),
                    const SizedBox(width: 8),
                    Text('${gvp.complaintCount} Complaints Reported', style: const TextStyle(fontWeight: FontWeight.w600, color: AppTheme.onBackground)),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Coordinates: ${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}',
                style: const TextStyle(color: Colors.grey, fontSize: 12),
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

  BadgeType _getStatusBadgeType(String status) {
    switch (status.toLowerCase()) {
      case 'active': return BadgeType.success;
      case 'recommended': return BadgeType.warning;
      case 'rejected': return BadgeType.error;
      default: return BadgeType.neutral;
    }
  }

  BadgeType _getSeverityBadgeType(String severity) {
    switch (severity.toLowerCase()) {
      case 'critical': return BadgeType.error;
      case 'high': return BadgeType.warning;
      case 'medium': return BadgeType.info;
      default: return BadgeType.neutral;
    }
  }

  Color _getGvpMarkerColor(String severity) {
    switch (severity.toLowerCase()) {
      case 'critical': return Colors.red;
      case 'high': return Colors.orange;
      case 'medium': return Colors.teal;
      default: return Colors.blue;
    }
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
                        initialCenter: SgmsMapConfig.mumbaiCenter,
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
                      if (gvpState.hasValue && gvpState.value != null) {
                        for (var gvp in gvpState.value!) {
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
                                        color: _getGvpMarkerColor(gvp.severity),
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
                                              color: _getGvpMarkerColor(gvp.severity),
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
                        mapController: _gvpMapController,
                        initialCenter: SgmsMapConfig.mumbaiCenter,
                        initialZoom: SgmsMapConfig.defaultZoom,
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
                                ref.refresh(publicDensityDataProvider);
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
