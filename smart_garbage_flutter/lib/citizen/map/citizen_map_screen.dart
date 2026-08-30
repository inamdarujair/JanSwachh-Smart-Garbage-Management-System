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

class CitizenMapScreen extends ConsumerStatefulWidget {
  const CitizenMapScreen({super.key});

  @override
  ConsumerState<CitizenMapScreen> createState() => _CitizenMapScreenState();
}

class _CitizenMapScreenState extends ConsumerState<CitizenMapScreen> {
  final MapController _gvpMapController = MapController();
  final TextEditingController _searchController = TextEditingController();
  bool _isGvpMapReady = false;

  String _statusFilter = 'ALL';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _checkAndFitGvpCamera(List<LatLng> points) {
    if (_isGvpMapReady && points.isNotEmpty) {
      SgmsMapUtils.fitMapCamera(_gvpMapController, points, screenName: 'CitizenMapScreen');
    }
  }

  void _showGVPDetails(GVPModel gvp) {
    GvpDetailModalSheet.show(context, gvp);
  }

  List<GVPModel> _getFilteredGvps(List<GVPModel> allGvps) {
    return allGvps.where((gvp) {
      if (_searchController.text.trim().isNotEmpty) {
        final query = _searchController.text.trim().toLowerCase();
        final titleMatch = gvp.title.toLowerCase().contains(query);
        final addressMatch = gvp.address.toLowerCase().contains(query);
        if (!titleMatch && !addressMatch) return false;
      }

      if (_statusFilter != 'ALL') {
        if (gvp.status.toLowerCase() != _statusFilter.toLowerCase()) return false;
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
              'Garbage Spots Map',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.onBackground),
            ),
            Text(
              'Explore Garbage Vulnerable Points across Thane District',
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
            tooltip: 'Refresh Map',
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
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: 'Search spots or address...',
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
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppTheme.surfaceVariant),
                    ),
                    child: DropdownButton<String>(
                      value: _statusFilter,
                      items: const [
                        DropdownMenuItem(value: 'ALL', child: Text('All')),
                        DropdownMenuItem(value: 'active', child: Text('Active')),
                        DropdownMenuItem(value: 'resolved', child: Text('Resolved')),
                      ],
                      onChanged: (val) {
                        if (val != null) setState(() => _statusFilter = val);
                      },
                      underline: const SizedBox(),
                      isDense: true,
                      style: const TextStyle(fontSize: 12, color: AppTheme.onSurface, fontWeight: FontWeight.w600),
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
                    Text('Loading Garbage Vulnerable Points...'),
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
                      mapController: _gvpMapController,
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
                          child: const Row(
                            children: [
                              Icon(Icons.info_outline_rounded, size: 18, color: AppTheme.primary),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'No garbage spots found matching your search.',
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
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
}
