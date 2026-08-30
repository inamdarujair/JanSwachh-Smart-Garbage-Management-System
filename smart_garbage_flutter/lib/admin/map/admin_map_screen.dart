import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../core/theme.dart';
import '../../core/map/sgms_map_config.dart';
import '../../core/map/sgms_map_utils.dart';
import '../../core/map/sgms_base_map.dart';
import '../../core/map/jan_swachh_gvp_marker.dart';
import '../../shared/components/gvp_detail_modal_sheet.dart';
import '../../shared/components/app_card.dart';
import '../../shared/models/gvp_model.dart';
import '../../shared/providers/gvp_provider.dart';

class AdminMapScreen extends ConsumerStatefulWidget {
  const AdminMapScreen({super.key});

  @override
  ConsumerState<AdminMapScreen> createState() => _AdminMapScreenState();
}

class _AdminMapScreenState extends ConsumerState<AdminMapScreen> {
  final MapController _gvpController = MapController();
  final TextEditingController _searchController = TextEditingController();
  bool _isGvpMapReady = false;

  String _statusFilter = 'ALL';
  String _severityFilter = 'ALL';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _checkAndFitGvpCamera(List<LatLng> points) {
    if (_isGvpMapReady && points.isNotEmpty) {
      SgmsMapUtils.fitMapCamera(_gvpController, points, screenName: 'AdminMapScreen');
    }
  }

  void _showGVPDetails(GVPModel gvp) {
    GvpDetailModalSheet.show(context, gvp);
  }

  List<GVPModel> _getFilteredGvps(List<GVPModel> allGvps) {
    return allGvps.where((gvp) {
      // Search filter
      if (_searchController.text.trim().isNotEmpty) {
        final query = _searchController.text.trim().toLowerCase();
        final titleMatch = gvp.title.toLowerCase().contains(query);
        final addressMatch = gvp.address.toLowerCase().contains(query);
        if (!titleMatch && !addressMatch) return false;
      }

      // Status filter
      if (_statusFilter != 'ALL') {
        if (gvp.status.toLowerCase() != _statusFilter.toLowerCase()) return false;
      }

      // Severity filter
      if (_severityFilter != 'ALL') {
        if (gvp.severity.toLowerCase() != _severityFilter.toLowerCase()) return false;
      }

      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final gvpState = ref.watch(gvpListProvider);

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'GVP Map',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.onBackground),
            ),
            Text(
              'Track and manage Garbage Vulnerable Points across Thane',
              style: TextStyle(fontSize: 11, color: AppTheme.onSurface.withValues(alpha: 0.7), fontWeight: FontWeight.w500),
            ),
          ],
        ),
        backgroundColor: AppTheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 1,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: AppTheme.onBackground),
            tooltip: 'Refresh GVP Map',
            onPressed: () {
              ref.read(gvpListProvider.notifier).fetchGVPs();
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          // Search & Filter Controls Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: AppCard(
              padding: const EdgeInsets.all(10),
              child: Column(
                children: [
                  TextField(
                    controller: _searchController,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Search by location or address...',
                      hintStyle: TextStyle(fontSize: 12, color: AppTheme.onSurface.withValues(alpha: 0.5)),
                      prefixIcon: const Icon(Icons.search_rounded, size: 18, color: AppTheme.primary),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear_rounded, size: 16),
                              onPressed: () {
                                _searchController.clear();
                                setState(() {});
                              },
                            )
                          : null,
                      contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                      fillColor: AppTheme.background,
                      filled: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),

                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _buildFilterDropdown<String>(
                          value: _statusFilter,
                          items: const [
                            DropdownMenuItem(value: 'ALL', child: Text('All Statuses')),
                            DropdownMenuItem(value: 'active', child: Text('Active')),
                            DropdownMenuItem(value: 'resolved', child: Text('Resolved')),
                            DropdownMenuItem(value: 'recommended', child: Text('Recommended')),
                          ],
                          onChanged: (val) {
                            if (val != null) setState(() => _statusFilter = val);
                          },
                          icon: Icons.filter_alt_outlined,
                        ),
                        const SizedBox(width: 8),
                        _buildFilterDropdown<String>(
                          value: _severityFilter,
                          items: const [
                            DropdownMenuItem(value: 'ALL', child: Text('All Priorities')),
                            DropdownMenuItem(value: 'Critical', child: Text('Critical')),
                            DropdownMenuItem(value: 'High', child: Text('High')),
                            DropdownMenuItem(value: 'Medium', child: Text('Medium')),
                            DropdownMenuItem(value: 'Low', child: Text('Low')),
                          ],
                          onChanged: (val) {
                            if (val != null) setState(() => _severityFilter = val);
                          },
                          icon: Icons.flag_outlined,
                        ),
                        if (_statusFilter != 'ALL' || _severityFilter != 'ALL' || _searchController.text.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: () {
                              _searchController.clear();
                              setState(() {
                                _statusFilter = 'ALL';
                                _severityFilter = 'ALL';
                              });
                            },
                            child: const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                              child: Text(
                                'Reset',
                                style: TextStyle(fontSize: 12, color: AppTheme.error, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Map Display
          Expanded(
            child: gvpState.when(
              loading: () => const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 12),
                    Text('Loading GVP Map locations...'),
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
                      Text('Unable to load GVP map data: $err', textAlign: TextAlign.center),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        onPressed: () => ref.read(gvpListProvider.notifier).fetchGVPs(),
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ),
              data: (allGvps) {
                final filteredGvps = _getFilteredGvps(allGvps);

                final List<Marker> gvpMarkers = [];
                final List<LatLng> gvpPoints = [];

                for (var gvp in filteredGvps) {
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

                return Stack(
                  children: [
                    SgmsBaseMap(
                      mapController: _gvpController,
                      initialCenter: SgmsMapConfig.thaneCenter,
                      initialZoom: SgmsMapConfig.defaultZoom,
                      onMapReady: () {
                        _isGvpMapReady = true;
                        _checkAndFitGvpCamera(gvpPoints);
                      },
                      children: [
                        MarkerLayer(markers: gvpMarkers),
                      ],
                    ),
                    if (filteredGvps.isEmpty)
                      Positioned(
                        top: 16,
                        left: 16,
                        right: 16,
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppTheme.surface.withValues(alpha: 0.95),
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 8),
                            ],
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.info_outline_rounded, size: 18, color: AppTheme.primary),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  allGvps.isEmpty
                                      ? 'No GVP locations recorded yet.'
                                      : 'No GVP spots match selected filters.',
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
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
