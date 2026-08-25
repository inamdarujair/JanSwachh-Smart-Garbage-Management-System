import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/components/app_card.dart';
import '../../shared/components/section_header.dart';
import '../../shared/components/status_badge.dart';
import '../../shared/models/gvp_model.dart';
import '../../shared/models/complaint_model.dart';
import '../../shared/providers/gvp_provider.dart';
import '../../shared/api/users_api.dart';
import '../../shared/api/gvp_api.dart';
import '../../shared/models/user_model.dart';
import '../../core/theme.dart';
import '../../core/map/sgms_map_config.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

class GvpManagerScreen extends ConsumerStatefulWidget {
  const GvpManagerScreen({super.key});

  @override
  ConsumerState<GvpManagerScreen> createState() => _GvpManagerScreenState();
}

class _GvpManagerScreenState extends ConsumerState<GvpManagerScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isDetecting = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _runDetection() async {
    setState(() => _isDetecting = true);
    try {
      final result =
          await ref.read(gvpListProvider.notifier).detectGVPs();
      if (mounted) {
        final detected = result['detected'] ?? 0;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              detected > 0
                  ? '$detected new GVP(s) detected!'
                  : 'No new GVPs detected.',
            ),
            backgroundColor:
                detected > 0 ? AppTheme.primary : AppTheme.onSurface,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(e.toString()), backgroundColor: AppTheme.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isDetecting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final gvpState = ref.watch(gvpListProvider);

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text(
          'GVP Manager',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: AppTheme.onBackground),
        ),
        backgroundColor: AppTheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 1,
        actions: [
          if (_isDetecting)
            const Padding(
              padding: EdgeInsets.all(12.0),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: AppTheme.primary),
              ),
            )
          else
            IconButton(
              icon: const Icon(Icons.radar_rounded, color: AppTheme.primary),
              tooltip: 'Run GVP Detection',
              onPressed: _runDetection,
            ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: AppTheme.onBackground),
            tooltip: 'Refresh GVPs',
            onPressed: () =>
                ref.read(gvpListProvider.notifier).fetchGVPs(),
          ),
          const SizedBox(width: 4),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppTheme.primary,
          unselectedLabelColor: AppTheme.onSurface.withValues(alpha: 0.6),
          indicatorColor: AppTheme.primary,
          indicatorWeight: 3,
          indicatorSize: TabBarIndicatorSize.tab,
          labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14),
          tabs: const [
            Tab(text: 'Recommended'),
            Tab(text: 'Active'),
            Tab(text: 'All'),
          ],
        ),
      ),
      body: gvpState.when(
        data: (gvps) {
          final recommended =
              gvps.where((g) => g.status == 'recommended').toList();
          final active =
              gvps.where((g) => g.status == 'active').toList();

          return TabBarView(
            controller: _tabController,
            children: [
              _buildGVPList(recommended, 'recommended'),
              _buildGVPList(active, 'active'),
              _buildGVPList(gvps, 'all'),
            ],
          );
        },
        loading: () =>
            const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline,
                  size: 48, color: AppTheme.error),
              const SizedBox(height: 16),
              Text(err.toString(),
                  textAlign: TextAlign.center),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () =>
                    ref.read(gvpListProvider.notifier).fetchGVPs(),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _isDetecting ? null : _runDetection,
        icon: _isDetecting
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: Colors.white),
              )
            : const Icon(Icons.radar_rounded),
        label: Text(_isDetecting ? 'Detecting...' : 'Detect GVPs'),
        backgroundColor:
            _isDetecting ? AppTheme.onSurface : AppTheme.primary,
      ),
    );
  }

  Widget _buildGVPList(List<GVPModel> gvps, String tab) {
    if (gvps.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.location_off_rounded,
                size: 64,
                color: AppTheme.onSurface.withValues(alpha: 0.3)),
            const SizedBox(height: 16),
            Text(
              tab == 'recommended'
                  ? 'No recommended GVPs.\nRun detection to find new ones.'
                  : tab == 'active'
                      ? 'No active GVPs yet.'
                      : 'No GVPs found.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppTheme.onSurface),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(20),
      itemCount: gvps.length,
      itemBuilder: (context, index) {
        final gvp = gvps[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: _GVPCard(gvp: gvp),
        );
      },
    );
  }
}

class _GVPCard extends ConsumerWidget {
  final GVPModel gvp;

  const _GVPCard({required this.gvp});

  BadgeType _severityBadgeType(String severity) {
    switch (severity) {
      case 'Critical':
        return BadgeType.error;
      case 'High':
        return BadgeType.warning;
      case 'Medium':
        return BadgeType.info;
      default:
        return BadgeType.neutral;
    }
  }

  BadgeType _statusBadgeType(String status) {
    switch (status) {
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

  BadgeType _workloadBadgeType(String workload) {
    switch (workload.toUpperCase()) {
      case 'HIGH':
        return BadgeType.error;
      case 'MEDIUM':
        return BadgeType.warning;
      case 'LOW':
      default:
        return BadgeType.success;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lat = gvp.location.latitude;
    final lng = gvp.location.longitude;
    final isValidLocation = lat.isFinite && lng.isFinite && lat >= -90 && lat <= 90 && lng >= -180 && lng <= 180 && !(lat == 0.0 && lng == 0.0);

    return AppCard(
      padding: const EdgeInsets.all(0),
      onTap: () => _showAdminGVPDetailsModal(context, ref, gvp),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Mini map preview
          SizedBox(
            height: 120,
            child: ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(16)),
              child: isValidLocation ? FlutterMap(
                options: MapOptions(
                  initialCenter: LatLng(lat, lng),
                  initialZoom: 15,
                  minZoom: SgmsMapConfig.minZoom,
                  maxZoom: SgmsMapConfig.maxZoom,
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.none,
                  ),
                ),
                children: [
                  TileLayer(
                    urlTemplate: SgmsMapConfig.osmTileUrl,
                    userAgentPackageName: SgmsMapConfig.userAgentPackageName,
                  ),
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: LatLng(lat, lng),
                        width: 40,
                        height: 40,
                        child: const Icon(
                          Icons.location_on_rounded,
                          color: AppTheme.error,
                          size: 40,
                        ),
                      ),
                    ],
                  ),
                ],
              ) : Container(
                color: AppTheme.surfaceVariant,
                child: const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.location_off_rounded, color: AppTheme.onSurface, size: 32),
                      SizedBox(height: 8),
                      Text('Invalid Coordinates', style: TextStyle(color: AppTheme.onSurface)),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Title row
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        gvp.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    StatusBadge(
                      text: gvp.status,
                      type: _statusBadgeType(gvp.status),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // Info chips
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    StatusBadge(
                      text: gvp.severity,
                      type: _severityBadgeType(gvp.severity),
                    ),
                    _InfoChip(
                      icon: Icons.report_rounded,
                      label: '${gvp.complaintCount} complaints',
                    ),
                    if (gvp.hasWorker)
                      _InfoChip(
                        icon: Icons.engineering_rounded,
                        label: gvp.workerName ?? 'Assigned',
                      ),
                  ],
                ),
                const SizedBox(height: 12),

                // Coordinates & View Details Prompt
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.gps_fixed,
                            size: 14, color: AppTheme.onSurface),
                        const SizedBox(width: 4),
                        Text(
                          '${gvp.location.latitude.toStringAsFixed(4)}, ${gvp.location.longitude.toStringAsFixed(4)}',
                          style: const TextStyle(
                              fontSize: 12, color: AppTheme.onSurface),
                        ),
                      ],
                    ),
                    const Row(
                      children: [
                        Text('View Details', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.primary)),
                        SizedBox(width: 2),
                        Icon(Icons.chevron_right, size: 16, color: AppTheme.primary),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Action buttons
                if (gvp.status == 'recommended') ...[
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => _acceptGVP(context, ref),
                          icon: const Icon(Icons.check_rounded, size: 18),
                          label: const Text('Accept'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primary,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(0, 40),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _rejectGVP(context, ref),
                          icon: const Icon(Icons.close_rounded, size: 18),
                          label: const Text('Reject'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppTheme.error,
                            side: const BorderSide(color: AppTheme.error),
                            minimumSize: const Size(0, 40),
                          ),
                        ),
                      ),
                    ],
                  ),
                ] else if (gvp.status == 'active') ...[
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () => _showAssignDialog(context, ref),
                      icon: Icon(gvp.hasWorker ? Icons.swap_horiz_rounded : Icons.person_add_rounded, size: 18),
                      label: Text(gvp.hasWorker ? 'Reassign Worker' : 'Assign Worker'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: gvp.hasWorker ? AppTheme.surfaceVariant : AppTheme.secondary,
                        foregroundColor: gvp.hasWorker ? AppTheme.onBackground : Colors.white,
                        minimumSize: const Size(0, 40),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showAdminGVPDetailsModal(BuildContext context, WidgetRef ref, GVPModel gvp) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => _AdminGVPDetailsContent(gvp: gvp, parentRef: ref),
    );
  }

  Future<void> _acceptGVP(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(gvpListProvider.notifier).acceptGVP(gvp.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('GVP accepted and marked active!'),
            backgroundColor: AppTheme.primary,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(e.toString()),
              backgroundColor: AppTheme.error),
        );
      }
    }
  }

  Future<void> _rejectGVP(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reject GVP?'),
        content: const Text(
            'This GVP will be marked as rejected and hidden from active lists.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.error,
              foregroundColor: Colors.white,
            ),
            child: const Text('Reject'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await ref.read(gvpListProvider.notifier).rejectGVP(gvp.id);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('GVP rejected'),
              backgroundColor: AppTheme.onSurface,
            ),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content: Text(e.toString()),
                backgroundColor: AppTheme.error),
          );
        }
      }
    }
  }

  Future<void> _showAssignDialog(
      BuildContext context, WidgetRef ref) async {
    final workers = await ref.read(workerListProvider.future);
    if (!context.mounted) return;

    if (workers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No workers available'),
          backgroundColor: AppTheme.warning,
        ),
      );
      return;
    }

    final selected = await showDialog<UserModel>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(gvp.hasWorker ? 'Reassign Worker' : 'Assign Worker'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: workers.length,
            itemBuilder: (context, index) {
              final worker = workers[index];
              final exp = worker.experience > 0 ? worker.experience : 3;
              final activeTasks = worker.pendingTaskCount + worker.inProgressTaskCount;
              final isCurrentWorker = gvp.assignedWorker != null &&
                  (gvp.assignedWorker is String
                      ? gvp.assignedWorker == worker.id
                      : (gvp.assignedWorker as UserModel).id == worker.id);

              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: isCurrentWorker ? AppTheme.primary.withValues(alpha: 0.05) : null,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppTheme.surfaceVariant),
                ),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppTheme.accent.withValues(alpha: 0.1),
                    child: Text(worker.name.substring(0, 1).toUpperCase()),
                  ),
                  title: Text(worker.name, style: TextStyle(fontWeight: isCurrentWorker ? FontWeight.bold : FontWeight.normal)),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('$exp Yrs Exp • Active Tasks: $activeTasks'),
                      Text('Completion: ${worker.completionRate}%', style: const TextStyle(fontSize: 11)),
                    ],
                  ),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      StatusBadge(text: worker.workload, type: _workloadBadgeType(worker.workload)),
                      if (isCurrentWorker) const Text('(Current)', style: TextStyle(fontSize: 10, color: Colors.grey)),
                    ],
                  ),
                  onTap: () => Navigator.pop(ctx, worker),
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );

    if (selected != null && context.mounted) {
      try {
        await ref
            .read(gvpListProvider.notifier)
            .assignWorker(gvp.id, selected.id);
        // ignore: unused_result
        ref.refresh(workerListProvider);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content:
                  Text('${selected.name} assigned to this GVP'),
              backgroundColor: AppTheme.primary,
            ),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content: Text(e.toString()),
                backgroundColor: AppTheme.error),
          );
        }
      }
    }
  }
}

class _AdminGVPDetailsContent extends StatefulWidget {
  final GVPModel gvp;
  final WidgetRef parentRef;

  const _AdminGVPDetailsContent({required this.gvp, required this.parentRef});

  @override
  State<_AdminGVPDetailsContent> createState() => _AdminGVPDetailsContentState();
}

class _AdminGVPDetailsContentState extends State<_AdminGVPDetailsContent> {
  bool _isLoading = true;
  List<dynamic> _complaints = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetchDetails();
  }

  Future<void> _fetchDetails() async {
    try {
      final api = widget.parentRef.read(gvpApiProvider);
      final data = await api.getGVPWorkProgress(widget.gvp.id);
      if (mounted) {
        setState(() {
          _complaints = data['complaints'] as List<dynamic>? ?? [];
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceAll('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  String _formatDate(String dateStr) {
    if (dateStr.isEmpty) return '';
    final dt = DateTime.tryParse(dateStr);
    if (dt == null) return dateStr;
    return '${dt.day}/${dt.month}/${dt.year} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final gvp = widget.gvp;
    final lat = gvp.location.latitude;
    final lng = gvp.location.longitude;

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      minChildSize: 0.5,
      expand: false,
      builder: (ctx, scrollController) => ListView(
        controller: scrollController,
        padding: const EdgeInsets.all(24),
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2)),
            ),
          ),
          const SizedBox(height: 16),

          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('GVP Details & Complaints', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
              StatusBadge(text: gvp.status.toUpperCase(), type: gvp.status == 'active' ? BadgeType.success : BadgeType.warning),
            ],
          ),
          const SizedBox(height: 12),

          // GVP INFO CARD
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(gvp.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 4),
                Text(gvp.address.isNotEmpty ? gvp.address : 'Coordinates: ${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}', style: const TextStyle(color: Colors.grey, fontSize: 13)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.engineering, size: 14, color: AppTheme.secondary),
                    const SizedBox(width: 4),
                    Text('Assigned Worker: ${gvp.workerName ?? "Unassigned"}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // ASSOCIATED COMPLAINTS HEADER & CITIZEN IDENTITY
          SectionHeader(
            title: 'Associated Complaints (${_isLoading ? '...' : _complaints.length})',
            subtitle: 'Citizen reports triggering or assigned to this GVP',
          ),
          const SizedBox(height: 12),

          if (_isLoading)
            const Center(child: Padding(padding: EdgeInsets.all(32.0), child: CircularProgressIndicator()))
          else if (_error != null)
            Center(child: Text(_error!, style: const TextStyle(color: AppTheme.error)))
          else if (_complaints.isEmpty && gvp.populatedComplaints.isEmpty)
            const AppCard(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('No complaints associated with this GVP.')),
            )
          else
            ...(_complaints.isNotEmpty ? _complaints : gvp.populatedComplaints).map((cObj) {
              String category = 'General Waste';
              String description = '';
              String status = 'Assigned';
              String createdAt = '';
              Map<String, dynamic>? citizenMap;

              if (cObj is Map<String, dynamic>) {
                category = cObj['category'] ?? 'General Waste';
                description = cObj['description'] ?? '';
                status = cObj['status'] ?? 'Assigned';
                createdAt = cObj['createdAt'] ?? '';
                citizenMap = cObj['citizen'] as Map<String, dynamic>?;
              } else if (cObj is ComplaintModel) {
                category = cObj.category;
                description = cObj.description;
                status = cObj.status;
                createdAt = cObj.createdAt.toIso8601String();
                if (cObj.citizen is UserModel) {
                  citizenMap = {
                    'name': (cObj.citizen as UserModel).name,
                    'phone': (cObj.citizen as UserModel).phone,
                  };
                } else if (cObj.citizen is Map<String, dynamic>) {
                  citizenMap = cObj.citizen as Map<String, dynamic>;
                }
              }

              final citizenName = citizenMap?['name'] as String?;
              final citizenPhone = citizenMap?['phone'] as String?;
              final hasCitizenInfo = (citizenName != null && citizenName.isNotEmpty) || (citizenPhone != null && citizenPhone.isNotEmpty);

              return Padding(
                padding: const EdgeInsets.only(bottom: 16.0),
                child: AppCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(category, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                          StatusBadge(text: status),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(description, style: TextStyle(color: AppTheme.onSurface.withValues(alpha: 0.8), fontSize: 13)),
                      const SizedBox(height: 12),

                      // REQUIREMENT 1: 👤 CITIZEN NAME & 📞 CITIZEN PHONE / FALLBACK
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.primary.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppTheme.primary.withValues(alpha: 0.15)),
                        ),
                        child: hasCitizenInfo
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Reported By:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.primary)),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      const Icon(Icons.person, size: 14, color: AppTheme.primary),
                                      const SizedBox(width: 6),
                                      Text(citizenName ?? 'Citizen', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Row(
                                    children: [
                                      const Icon(Icons.phone, size: 12, color: Colors.grey),
                                      const SizedBox(width: 6),
                                      Text(citizenPhone ?? 'Phone unavailable', style: const TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.w600)),
                                    ],
                                  ),
                                ],
                              )
                            : const Row(
                                children: [
                                  Icon(Icons.person_off_outlined, size: 14, color: Colors.grey),
                                  SizedBox(width: 6),
                                  Text('Citizen details unavailable', style: TextStyle(fontSize: 12, color: Colors.grey, fontStyle: FontStyle.italic)),
                                ],
                              ),
                      ),
                      const SizedBox(height: 8),

                      if (createdAt.isNotEmpty)
                        Align(
                          alignment: Alignment.centerRight,
                          child: Text('Reported: ${_formatDate(createdAt)}', style: const TextStyle(fontSize: 11, color: Colors.grey)),
                        ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _InfoChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding:
          const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.surfaceVariant,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: AppTheme.onSurface),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
                fontSize: 11, color: AppTheme.onSurface),
          ),
        ],
      ),
    );
  }
}