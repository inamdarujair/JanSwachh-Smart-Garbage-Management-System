import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers/route_providers.dart';
import '../../core/theme.dart';
import '../../shared/models/route_model.dart';
import 'admin_route_details_screen.dart';
import 'create_route_wizard_screen.dart';

class AdminRoutesScreen extends ConsumerStatefulWidget {
  const AdminRoutesScreen({super.key});

  @override
  ConsumerState<AdminRoutesScreen> createState() => _AdminRoutesScreenState();
}

class _AdminRoutesScreenState extends ConsumerState<AdminRoutesScreen> {
  String _selectedStatus = 'ALL';
  String _searchQuery = '';

  final List<String> _statusFilters = ['ALL', 'ASSIGNED', 'IN_PROGRESS', 'COMPLETED', 'CANCELLED'];

  @override
  Widget build(BuildContext context) {
    final statusParam = _selectedStatus == 'ALL' ? null : _selectedStatus;
    final routesAsync = ref.watch(adminRoutesProvider(statusParam));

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
            const Text(
              'Route Management',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.onBackground),
            ),
            Text(
              'Thane District Smart Garbage Routes',
              style: TextStyle(fontSize: 11, color: AppTheme.onSurface.withValues(alpha: 0.7)),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: AppTheme.primary),
            tooltip: 'Refresh Routes',
            onPressed: () => ref.invalidate(adminRoutesProvider(statusParam)),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          // Top Action Header Banner
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              border: Border(bottom: BorderSide(color: AppTheme.onSurface.withValues(alpha: 0.08))),
            ),
            child: Column(
              children: [
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      final created = await Navigator.push<bool>(
                        context,
                        MaterialPageRoute(builder: (ctx) => const CreateRouteWizardScreen()),
                      );
                      if (created == true) {
                        ref.invalidate(adminRoutesProvider(null));
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      foregroundColor: Colors.white,
                      elevation: 2,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    icon: const Icon(Icons.add_road_rounded, size: 20),
                    label: const Text(
                      'Create Optimized Route',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                // Search Bar
                TextField(
                  onChanged: (val) => setState(() => _searchQuery = val.trim().toLowerCase()),
                  decoration: InputDecoration(
                    hintText: 'Search routes by ID or worker name...',
                    prefixIcon: const Icon(Icons.search_rounded, color: AppTheme.primary, size: 20),
                    filled: true,
                    fillColor: AppTheme.surfaceVariant.withValues(alpha: 0.5),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                // Status Filter Chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _statusFilters.map((status) {
                      final isSelected = _selectedStatus == status;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8.0),
                        child: FilterChip(
                          selected: isSelected,
                          label: Text(
                            status,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: isSelected ? Colors.white : AppTheme.onSurface,
                            ),
                          ),
                          selectedColor: AppTheme.primary,
                          backgroundColor: AppTheme.surfaceVariant,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                          side: BorderSide.none,
                          onSelected: (_) {
                            setState(() => _selectedStatus = status);
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),

          // Routes List View
          Expanded(
            child: routesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, stack) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.error_outline_rounded, size: 48, color: AppTheme.error),
                      const SizedBox(height: 12),
                      Text('Error loading routes: $err', textAlign: TextAlign.center),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: () => ref.invalidate(adminRoutesProvider(statusParam)),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ),
              data: (routes) {
                final filtered = routes.where((r) {
                  if (_searchQuery.isEmpty) return true;
                  return r.routeId.toLowerCase().contains(_searchQuery) ||
                      r.workerName.toLowerCase().contains(_searchQuery);
                }).toList();

                if (filtered.isEmpty) {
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
                            child: const Icon(Icons.alt_route_rounded, size: 48, color: AppTheme.primary),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'No Routes Found',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.onBackground),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _selectedStatus != 'ALL'
                                ? 'No routes match status "$_selectedStatus".'
                                : 'Create your first optimized Thane route to assign worker tasks.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 13, color: AppTheme.onSurface.withValues(alpha: 0.7)),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: filtered.length,
                  itemBuilder: (ctx, i) {
                    final route = filtered[i];
                    return _buildRouteCard(context, route);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRouteCard(BuildContext context, RouteModel route) {
    Color statusColor;
    switch (route.status) {
      case 'IN_PROGRESS':
        statusColor = const Color(0xFF2563EB); // Info blue
        break;
      case 'COMPLETED':
        statusColor = const Color(0xFF16A34A); // Success green
        break;
      case 'CANCELLED':
        statusColor = const Color(0xFFDC2626); // Danger red
        break;
      case 'ASSIGNED':
      default:
        statusColor = AppTheme.primary;
        break;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.onSurface.withValues(alpha: 0.08)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (ctx) => AdminRouteDetailsScreen(routeId: route.id)),
          );
        },
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Row: Route ID + Status Badge
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(Icons.alt_route_rounded, size: 20, color: statusColor),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        route.routeId,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.onBackground),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: statusColor.withValues(alpha: 0.3)),
                    ),
                    child: Text(
                      route.status,
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: statusColor),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Worker Info Row
              Row(
                children: [
                  CircleAvatar(
                    radius: 14,
                    backgroundColor: AppTheme.primary.withValues(alpha: 0.12),
                    child: Text(
                      route.workerName.isNotEmpty ? route.workerName.substring(0, 1).toUpperCase() : 'W',
                      style: const TextStyle(color: AppTheme.primary, fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    route.workerName,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppTheme.onBackground),
                  ),
                  const Spacer(),
                  Text(
                    '${route.completedStopsCount} / ${route.totalStops} stops',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.primary),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Progress Bar
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: route.progressPercentage,
                  backgroundColor: AppTheme.surfaceVariant,
                  valueColor: AlwaysStoppedAnimation<Color>(statusColor),
                  minHeight: 6,
                ),
              ),
              const SizedBox(height: 12),

              // Route Metrics Summary Row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildMetricPill(Icons.place_rounded, '${route.totalStops} Stops'),
                  _buildMetricPill(Icons.straighten_rounded, '${route.totalDistance.toStringAsFixed(1)} km'),
                  _buildMetricPill(Icons.schedule_rounded, '${route.estimatedDuration} min'),
                  const Icon(Icons.chevron_right_rounded, size: 18, color: Colors.grey),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMetricPill(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 14, color: AppTheme.onSurface.withValues(alpha: 0.6)),
        const SizedBox(width: 4),
        Text(
          text,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: AppTheme.onSurface.withValues(alpha: 0.8)),
        ),
      ],
    );
  }
}
