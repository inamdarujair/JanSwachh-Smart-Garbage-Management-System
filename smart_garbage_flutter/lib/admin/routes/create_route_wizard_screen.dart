import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import '../../core/map/sgms_map_config.dart';
import '../../core/map/jan_swachh_gvp_marker.dart';
import '../../core/map/sgms_map_utils.dart';
import '../../shared/api/users_api.dart';
import '../../shared/providers/gvp_provider.dart';
import '../../core/providers/route_providers.dart';
import '../../core/theme.dart';
import '../../shared/models/gvp_model.dart';
import '../../shared/models/route_model.dart';
import '../../shared/models/user_model.dart';

class CreateRouteWizardScreen extends ConsumerStatefulWidget {
  const CreateRouteWizardScreen({super.key});

  @override
  ConsumerState<CreateRouteWizardScreen> createState() => _CreateRouteWizardScreenState();
}

class _CreateRouteWizardScreenState extends ConsumerState<CreateRouteWizardScreen> {
  int _currentStep = 1; // 1: Worker, 2: GVPs, 3: Optimize, 4: Review

  // Step 1 State
  UserModel? _selectedWorker;

  // Step 2 State
  List<GVPModel> _allGvps = [];
  List<GVPModel> _selectedGvps = [];
  String _gvpSearchQuery = '';
  String _selectedSeverityFilter = 'ALL';

  // Step 3 & 4 State
  final MapController _mapController = MapController();
  bool _optimizing = false;
  RouteOptimizationResult? _optimizationResult;
  bool _assigning = false;

  Widget _buildMetricCard(String label, String value, IconData icon) {
    return Column(
      children: [
        Icon(icon, size: 18, color: AppTheme.primary),
        const SizedBox(height: 2),
        Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
        Text(label, style: const TextStyle(fontSize: 10, color: Colors.grey)),
      ],
    );
  }

  Widget _buildStep1BottomBar() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: const BoxDecoration(
        color: AppTheme.surface,
        border: Border(top: BorderSide(color: Color(0x1A000000))),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          width: double.infinity,
          height: 44,
          child: ElevatedButton(
            onPressed: _selectedWorker != null ? () => setState(() => _currentStep = 2) : null,
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primary, foregroundColor: Colors.white),
            child: const Text('Next Step', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          ),
        ),
      ),
    );
  }

  Widget _buildStep2BottomBar() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: const BoxDecoration(
        color: AppTheme.surface,
        border: Border(top: BorderSide(color: Color(0x1A000000))),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '${_selectedGvps.length} Selected',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextButton(
                  onPressed: () => setState(() => _currentStep = 1),
                  child: const Text('Back'),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  onPressed: _selectedGvps.isNotEmpty ? _runOptimization : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    minimumSize: const Size(0, 38),
                  ),
                  icon: const Icon(Icons.auto_awesome, size: 16),
                  label: const Text('Optimize', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStep3BottomBar() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: const BoxDecoration(
        color: AppTheme.surface,
        border: Border(top: BorderSide(color: Color(0x1A000000))),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TextButton(
              onPressed: () => setState(() => _currentStep = 2),
              child: const Text('Back'),
            ),
            ElevatedButton.icon(
              onPressed: () => setState(() => _currentStep = 4),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                minimumSize: const Size(0, 38),
              ),
              icon: const Icon(Icons.arrow_forward_rounded, size: 16),
              label: const Text('Next: Review Route', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStep4BottomBar() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: const BoxDecoration(
        color: AppTheme.surface,
        border: Border(top: BorderSide(color: Color(0x1A000000))),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TextButton(
              onPressed: () => setState(() => _currentStep = 3),
              child: const Text('Back'),
            ),
            ElevatedButton.icon(
              onPressed: _assigning ? null : _confirmAndAssignRoute,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                minimumSize: const Size(0, 38),
              ),
              icon: _assigning
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.check_circle_rounded, size: 16),
              label: Text(_assigning ? 'Assigning...' : 'Confirm & Assign Route', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            ),
          ],
        ),
      ),
    );
  }



  Future<void> _runOptimization() async {
    if (_selectedWorker == null || _selectedGvps.isEmpty) return;

    setState(() {
      _optimizing = true;
      _currentStep = 3;
    });

    final routeService = ref.read(routeServiceProvider);
    final res = await routeService.optimizeRoute(
      workerId: _selectedWorker!.id,
      gvpIds: _selectedGvps.map((g) => g.id).toList(),
    );

    if (mounted) {
      if (res.success && res.data != null) {
        setState(() {
          _optimizationResult = res.data;
          _optimizing = false;
        });

        // Fit map bounds over optimized points
        final points = _optimizationResult!.orderedStops
            .map((s) => LatLng(s.gvp.location.latitude, s.gvp.location.longitude))
            .toList();
        if (points.isNotEmpty) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            SgmsMapUtils.fitMapCamera(_mapController, points, screenName: 'CreateRouteWizardStep3');
          });
        }
      } else {
        setState(() => _optimizing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(res.message), backgroundColor: AppTheme.error),
        );
      }
    }
  }

  Future<void> _confirmAndAssignRoute() async {
    if (_selectedWorker == null || _selectedGvps.isEmpty) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Confirm Route Assignment', style: TextStyle(fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Assign this optimized Thane route to ${_selectedWorker!.name}?'),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    const Text('Total Stops:', style: TextStyle(fontWeight: FontWeight.w500)),
                    Text('${_selectedGvps.length}', style: const TextStyle(fontWeight: FontWeight.bold)),
                  ]),
                  const SizedBox(height: 4),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    const Text('Total Distance:', style: TextStyle(fontWeight: FontWeight.w500)),
                    Text('${_optimizationResult?.totalDistance.toStringAsFixed(1) ?? '0'} km', style: const TextStyle(fontWeight: FontWeight.bold)),
                  ]),
                  const SizedBox(height: 4),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    const Text('Estimated Time:', style: TextStyle(fontWeight: FontWeight.w500)),
                    Text('${_optimizationResult?.estimatedDuration ?? 0} min', style: const TextStyle(fontWeight: FontWeight.bold)),
                  ]),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primary, foregroundColor: Colors.white),
            child: const Text('Assign Route'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _assigning = true);

    final routeService = ref.read(routeServiceProvider);
    final res = await routeService.createRoute(
      workerId: _selectedWorker!.id,
      gvpIds: _selectedGvps.map((g) => g.id).toList(),
      notes: 'Thane Smart Route Creation',
    );

    if (mounted) {
      setState(() => _assigning = false);
      if (res.success && res.data != null) {
        _showSuccessDialog(res.data!);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(res.message), backgroundColor: AppTheme.error),
        );
      }
    }
  }

  void _showSuccessDialog(RouteModel route) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.success.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check_circle_rounded, color: AppTheme.success, size: 56),
            ),
            const SizedBox(height: 16),
            const Text(
              'Route Assigned Successfully!',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.onBackground),
            ),
            const SizedBox(height: 8),
            Text(
              'Route ${route.routeId} assigned to ${route.workerName}',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: AppTheme.onSurface.withValues(alpha: 0.7)),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.surfaceVariant.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Column(children: [
                    Text('${route.totalStops}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    const Text('Stops', style: TextStyle(fontSize: 11, color: Colors.grey)),
                  ]),
                  Column(children: [
                    Text('${route.totalDistance.toStringAsFixed(1)} km', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    const Text('Distance', style: TextStyle(fontSize: 11, color: Colors.grey)),
                  ]),
                  Column(children: [
                    Text('${route.estimatedDuration}m', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    const Text('Duration', style: TextStyle(fontSize: 11, color: Colors.grey)),
                  ]),
                ],
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.pop(context, true);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Return to Routes'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final gvpsAsync = ref.watch(gvpListProvider);

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.surface,
        elevation: 0,
        scrolledUnderElevation: 1,
        title: const Text('Create Optimized Route', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
      ),
      body: Column(
        children: [
          // Step Progress Bar
          _buildStepHeader(),

          // Step Body
          Expanded(
            child: _currentStep == 1
                ? _buildStep1SelectWorker()
                : (_currentStep == 2
                    ? _buildStep2SelectGvps(gvpsAsync)
                    : (_currentStep == 3 ? _buildStep3Optimize() : _buildStep4Review())),
          ),
        ],
      ),
      bottomNavigationBar: _currentStep == 1
          ? _buildStep1BottomBar()
          : (_currentStep == 2
              ? _buildStep2BottomBar()
              : (_currentStep == 3 ? _buildStep3BottomBar() : _buildStep4BottomBar())),
    );
  }

  Widget _buildStepHeader() {
    final steps = ['Worker', 'Select GVPs', 'Optimize', 'Review & Assign'];
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        border: Border(bottom: BorderSide(color: AppTheme.onSurface.withValues(alpha: 0.08))),
      ),
      child: Row(
        children: List.generate(steps.length, (i) {
          final stepNum = i + 1;
          final isCompleted = _currentStep > stepNum;
          final isCurrent = _currentStep == stepNum;
          return Expanded(
            child: Row(
              children: [
                CircleAvatar(
                  radius: 12,
                  backgroundColor: isCompleted
                      ? AppTheme.success
                      : (isCurrent ? AppTheme.primary : AppTheme.surfaceVariant),
                  child: isCompleted
                      ? const Icon(Icons.check_rounded, color: Colors.white, size: 14)
                      : Text(
                          '$stepNum',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: isCurrent ? Colors.white : AppTheme.onSurface.withValues(alpha: 0.6),
                          ),
                        ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    steps[i],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: isCurrent ? FontWeight.bold : FontWeight.w500,
                      color: isCurrent ? AppTheme.primary : AppTheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                ),
                if (i < steps.length - 1)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2.0),
                    child: Icon(Icons.chevron_right_rounded, size: 14, color: AppTheme.onSurface.withValues(alpha: 0.3)),
                  ),
              ],
            ),
          );
        }),
      ),
    );
  }

  // STEP 1: SELECT WORKER
  Widget _buildStep1SelectWorker() {
    final workersAsync = ref.watch(workerListProvider);

    return workersAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(child: Text('Error loading workers: $err')),
      data: (workers) {
        final activeWorkers = workers.where((w) => w.role == 'worker').toList();
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                children: [
                  const Icon(Icons.person_search_rounded, color: AppTheme.primary, size: 22),
                  const SizedBox(width: 8),
                  const Text('Select Target Worker', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const Spacer(),
                  Text('${activeWorkers.length} Available', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: activeWorkers.length,
                itemBuilder: (ctx, i) {
                  final worker = activeWorkers[i];
                  final isSelected = _selectedWorker?.id == worker.id;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isSelected ? AppTheme.primary : AppTheme.onSurface.withValues(alpha: 0.08),
                        width: isSelected ? 2 : 1,
                      ),
                    ),
                    child: ListTile(
                      onTap: () => setState(() => _selectedWorker = worker),
                      leading: CircleAvatar(
                        backgroundColor: AppTheme.primary.withValues(alpha: 0.12),
                        child: Text(
                          worker.name.isNotEmpty ? worker.name[0].toUpperCase() : 'W',
                          style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primary),
                        ),
                      ),
                      title: Text(worker.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text('${worker.email} • ${worker.workload} Workload', style: TextStyle(fontSize: 12, color: AppTheme.onSurface.withValues(alpha: 0.6))),
                      trailing: isSelected
                          ? const CircleAvatar(radius: 12, backgroundColor: AppTheme.primary, child: Icon(Icons.check_rounded, color: Colors.white, size: 14))
                          : Icon(Icons.circle_outlined, color: AppTheme.onSurface.withValues(alpha: 0.3)),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }


  // STEP 2: SELECT THANE GVPS
  Widget _buildStep2SelectGvps(AsyncValue<List<GVPModel>> gvpsAsync) {
    return gvpsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, stack) => Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text('Error loading Thane GVPs: $err', textAlign: TextAlign.center),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () => ref.invalidate(gvpListProvider),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
      data: (gvps) {
        _allGvps = gvps;
        final filtered = _allGvps.where((g) {
          final matchSearch = _gvpSearchQuery.isEmpty ||
              g.address.toLowerCase().contains(_gvpSearchQuery) ||
              g.ward.toLowerCase().contains(_gvpSearchQuery) ||
              g.prabhagSamiti.toLowerCase().contains(_gvpSearchQuery);
          final matchSeverity = _selectedSeverityFilter == 'ALL' || g.severity.toUpperCase() == _selectedSeverityFilter;
          return matchSearch && matchSeverity;
        }).toList();

        final allSelected = filtered.isNotEmpty && filtered.every((g) => _selectedGvps.any((s) => s.id == g.id));

        return Column(
          children: [
            // Search & Filter Header
            Container(
              padding: const EdgeInsets.all(16),
              color: AppTheme.surface,
              child: Column(
                children: [
                  TextField(
                    onChanged: (val) => setState(() => _gvpSearchQuery = val.trim().toLowerCase()),
                    decoration: InputDecoration(
                      hintText: 'Search address, ward, or prabhag...',
                      prefixIcon: const Icon(Icons.search_rounded, size: 20),
                      filled: true,
                      fillColor: AppTheme.surfaceVariant.withValues(alpha: 0.5),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      TextButton.icon(
                        onPressed: () {
                          setState(() {
                            if (allSelected) {
                              _selectedGvps.removeWhere((s) => filtered.any((f) => f.id == s.id));
                            } else {
                              for (var f in filtered) {
                                if (!_selectedGvps.any((s) => s.id == f.id)) {
                                  _selectedGvps.add(f);
                                }
                              }
                            }
                          });
                        },
                        icon: Icon(allSelected ? Icons.deselect_rounded : Icons.select_all_rounded, size: 18),
                        label: Text(allSelected ? 'Deselect All' : 'Select All (${filtered.length})'),
                      ),
                      const Spacer(),
                      DropdownButton<String>(
                        value: _selectedSeverityFilter,
                        underline: const SizedBox(),
                        items: const [
                          DropdownMenuItem(value: 'ALL', child: Text('All Severities', style: TextStyle(fontSize: 12))),
                          DropdownMenuItem(value: 'CRITICAL', child: Text('Critical', style: TextStyle(fontSize: 12))),
                          DropdownMenuItem(value: 'HIGH', child: Text('High', style: TextStyle(fontSize: 12))),
                          DropdownMenuItem(value: 'MEDIUM', child: Text('Medium', style: TextStyle(fontSize: 12))),
                          DropdownMenuItem(value: 'LOW', child: Text('Low', style: TextStyle(fontSize: 12))),
                        ],
                        onChanged: (val) => setState(() => _selectedSeverityFilter = val ?? 'ALL'),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // GVP List
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: filtered.length,
                itemBuilder: (ctx, i) {
                  final gvp = filtered[i];
                  final isChecked = _selectedGvps.any((s) => s.id == gvp.id);
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: isChecked ? AppTheme.primary : AppTheme.onSurface.withValues(alpha: 0.08)),
                    ),
                    child: CheckboxListTile(
                      value: isChecked,
                      activeColor: AppTheme.primary,
                      onChanged: (val) {
                        setState(() {
                          if (val == true) {
                            _selectedGvps.add(gvp);
                          } else {
                            _selectedGvps.removeWhere((s) => s.id == gvp.id);
                          }
                        });
                      },
                      title: Text(gvp.address, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      subtitle: Text('Ward ${gvp.ward} • ${gvp.prabhagSamiti} • ${gvp.severity}'),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  // STEP 3: OPTIMIZE ROUTE (Map Preview & Metrics)
  Widget _buildStep3Optimize() {
    if (_optimizing) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Calculating TSP + 2-opt Route Optimization...'),
          ],
        ),
      );
    }

    final points = _optimizationResult?.orderedStops
            .map((s) => LatLng(s.gvp.location.latitude, s.gvp.location.longitude))
            .toList() ??
        [];

    return Column(
      children: [
        // Metrics Bar
        Container(
          padding: const EdgeInsets.all(16),
          color: AppTheme.surface,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildMetricCard('Stops', '${_optimizationResult?.totalStops ?? 0}', Icons.place_rounded),
              _buildMetricCard('Distance', '${_optimizationResult?.totalDistance.toStringAsFixed(1) ?? '0'} km', Icons.straighten_rounded),
              _buildMetricCard('Est. Time', '${_optimizationResult?.estimatedDuration ?? 0} min', Icons.schedule_rounded),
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
                  SgmsMapUtils.fitMapCamera(_mapController, points, screenName: 'CreateRouteWizardStep3');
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
                    Polyline(
                      points: points,
                      color: AppTheme.primary,
                      strokeWidth: 4.0,
                    ),
                  ],
                ),
              MarkerLayer(
                markers: List.generate(points.length, (idx) {
                  return JanSwachhGvpMarker.buildMarker(
                    point: points[idx],
                  );
                }),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // STEP 4: REVIEW & ASSIGN
  Widget _buildStep4Review() {
    final stops = _optimizationResult?.orderedStops ?? [];

    return Column(
      children: [
        // Summary Header Card
        Container(
          padding: const EdgeInsets.all(16),
          color: AppTheme.surface,
          child: Column(
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: AppTheme.primary.withValues(alpha: 0.12),
                    child: Text(_selectedWorker?.name.substring(0, 1).toUpperCase() ?? 'W'),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_selectedWorker?.name ?? 'Worker', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      const Text('Target Assigned Worker', style: TextStyle(fontSize: 11, color: Colors.grey)),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildMetricCard('Total Stops', '${stops.length}', Icons.place_rounded),
                  _buildMetricCard('Total Distance', '${_optimizationResult?.totalDistance.toStringAsFixed(1) ?? '0'} km', Icons.straighten_rounded),
                  _buildMetricCard('Total Time', '${_optimizationResult?.estimatedDuration ?? 0} min', Icons.schedule_rounded),
                ],
              ),
            ],
          ),
        ),

        // Ordered Stop Timeline List
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: stops.length,
            itemBuilder: (ctx, i) {
              final stop = stops[i];
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.onSurface.withValues(alpha: 0.08)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: const BoxDecoration(color: AppTheme.primary, shape: BoxShape.circle),
                      alignment: Alignment.center,
                      child: Text('${i + 1}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(stop.gvp.address, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          Text('Ward ${stop.gvp.ward} • ${stop.gvp.prabhagSamiti} • ${stop.gvp.severity}', style: const TextStyle(fontSize: 11, color: Colors.grey)),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
