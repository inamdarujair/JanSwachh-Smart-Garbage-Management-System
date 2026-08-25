import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/components/app_card.dart';
import '../../shared/components/status_badge.dart';
import '../../shared/components/section_header.dart';
import '../../core/theme.dart';
import '../../shared/models/complaint_model.dart';
import '../../shared/models/gvp_model.dart';
import '../../shared/providers/available_tasks_provider.dart';
import '../../shared/providers/complaint_provider.dart';
import '../../shared/providers/gvp_provider.dart';
import '../../core/auth_provider.dart';
import '../../shared/providers/system_config_provider.dart';

class AvailableTasksScreen extends ConsumerStatefulWidget {
  const AvailableTasksScreen({super.key});

  @override
  ConsumerState<AvailableTasksScreen> createState() => _AvailableTasksScreenState();
}

class _AvailableTasksScreenState extends ConsumerState<AvailableTasksScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final String _selectedCategory = 'All';
  String _selectedPriority = 'All';
  bool _claiming = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _refreshAll() {
    ref.read(availableComplaintsProvider.notifier).fetchAvailableComplaints();
    ref.read(availableGvpsProvider.notifier).fetchAvailableGVPs();
    ref.read(systemConfigProvider.notifier).fetchConfig();
    ref.read(authProvider.notifier).checkAuth();
  }

  Future<void> _handleClaimComplaint(ComplaintModel complaint) async {
    final authState = ref.read(authProvider);
    final user = authState.user;

    if (user != null && !user.isOnDuty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You are currently OFF DUTY. Switch to ON DUTY in your profile to claim tasks.'),
          backgroundColor: AppTheme.warning,
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Claim this task?'),
        content: Text('This complaint (${complaint.category}) will be assigned to you and added to your active assignments.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primary),
            child: const Text('Claim Task'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _claiming = true);
    try {
      await ref.read(availableComplaintsProvider.notifier).claimComplaint(complaint.id);
      ref.read(complaintListProvider.notifier).fetchComplaints();
      ref.read(authProvider.notifier).checkAuth();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Task claimed successfully.'),
            backgroundColor: AppTheme.primary,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        final errText = e.toString().replaceAll('Exception: ', '');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errText),
            backgroundColor: AppTheme.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _claiming = false);
    }
  }

  Future<void> _handleClaimGVP(GVPModel gvp) async {
    final authState = ref.read(authProvider);
    final user = authState.user;

    if (user != null && !user.isOnDuty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You are currently OFF DUTY. Switch to ON DUTY in your profile to claim tasks.'),
          backgroundColor: AppTheme.warning,
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Claim this GVP Task?'),
        content: Text('GVP Hotspot (${gvp.address.isNotEmpty ? gvp.address : "Location"}) will be assigned to you.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primary),
            child: const Text('Claim GVP'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _claiming = true);
    try {
      await ref.read(availableGvpsProvider.notifier).claimGVP(gvp.id);
      ref.read(gvpListProvider.notifier).fetchGVPs();
      ref.read(authProvider.notifier).checkAuth();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('GVP task claimed successfully.'),
            backgroundColor: AppTheme.primary,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        final errText = e.toString().replaceAll('Exception: ', '');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errText),
            backgroundColor: AppTheme.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _claiming = false);
    }
  }

  String _formatTimeAgo(DateTime dateTime) {
    final diff = DateTime.now().difference(dateTime);
    if (diff.inMinutes < 60) {
      return '${diff.inMinutes} min ago';
    } else if (diff.inHours < 24) {
      return '${diff.inHours} hr ago';
    } else {
      return '${diff.inDays} days ago';
    }
  }

  @override
  Widget build(BuildContext context) {
    final availableComplaintsState = ref.watch(availableComplaintsProvider);
    final availableGvpsState = ref.watch(availableGvpsProvider);
    final authState = ref.watch(authProvider);
    final systemConfigState = ref.watch(systemConfigProvider);

    final user = authState.user;
    final isOnDuty = user?.isOnDuty ?? true;
    final workload = user?.workload ?? 'LOW';
    final activeTasks = (user?.pendingTaskCount ?? 0) + (user?.inProgressTaskCount ?? 0);

    final allowSelfAssign = systemConfigState.value?.allowWorkerSelfAssignment ?? true;
    final maxTasks = systemConfigState.value?.maxActiveTasksPerWorker ?? 3;

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text(
          'Available Tasks',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: AppTheme.onBackground),
        ),
        backgroundColor: AppTheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 1,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: AppTheme.onBackground),
            tooltip: 'Refresh Available Tasks',
            onPressed: _refreshAll,
          ),
          const SizedBox(width: 4),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppTheme.primary,
          indicatorWeight: 3,
          labelColor: AppTheme.primary,
          unselectedLabelColor: AppTheme.onSurface.withValues(alpha: 0.6),
          labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14),
          tabs: const [
            Tab(text: 'Complaints'),
            Tab(text: 'GVP Hotspots'),
          ],
        ),
      ),
      body: Stack(
        children: [
          Column(
            children: [
              // Duty & Self-Assignment Banner
              if (!isOnDuty)
                Container(
                  color: AppTheme.warning.withValues(alpha: 0.12),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Row(
                    children: [
                      const Icon(Icons.pause_circle_outline_rounded, color: AppTheme.warning, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'You are currently OFF DUTY. Switch to ON DUTY in your profile to claim tasks.',
                          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: AppTheme.warning.withValues(alpha: 0.9)),
                        ),
                      ),
                    ],
                  ),
                )
              else if (!allowSelfAssign)
                Container(
                  color: Colors.amber.withValues(alpha: 0.12),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: const Row(
                    children: [
                      Icon(Icons.lock_outline_rounded, color: Colors.amber, size: 20),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Worker self-assignment is currently disabled by Admin.',
                          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: Colors.amber),
                        ),
                      ),
                    ],
                  ),
                )
              else if (activeTasks >= maxTasks || workload == 'HIGH')
                Container(
                  color: AppTheme.error.withValues(alpha: 0.12),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline_rounded, color: AppTheme.error, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Active task limit reached ($activeTasks/$maxTasks). Complete an existing task to claim more.',
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: AppTheme.error),
                        ),
                      ),
                    ],
                  ),
                ),

              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    // Tab 1: Available Complaints
                    _buildComplaintsTab(availableComplaintsState, isOnDuty, allowSelfAssign, activeTasks >= maxTasks),

                    // Tab 2: Available GVPs
                    _buildGvpsTab(availableGvpsState, isOnDuty, allowSelfAssign, activeTasks >= maxTasks),
                  ],
                ),
              ),
            ],
          ),

          if (_claiming)
            Container(
              color: Colors.black26,
              child: const Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }

  Widget _buildComplaintsTab(
    AsyncValue<List<ComplaintModel>> state,
    bool isOnDuty,
    bool allowSelfAssign,
    bool limitReached,
  ) {
    return state.when(
      data: (complaints) {
        final filtered = complaints.where((c) {
          if (_selectedCategory != 'All' && c.category != _selectedCategory) return false;
          if (_selectedPriority != 'All' && c.priority != _selectedPriority) return false;
          return true;
        }).toList();

        final highPriorityCount = complaints.where((c) => c.priority == 'High').length;

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 100), // Bottom padding for floating nav
          children: [
            // Stats Header Cards
            Row(
              children: [
                Expanded(
                  child: AppCard(
                    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                    child: Column(
                      children: [
                        Text(
                          '${complaints.length}',
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: AppTheme.primary),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Available Tasks',
                          style: TextStyle(fontSize: 12, color: AppTheme.onSurface.withValues(alpha: 0.7), fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AppCard(
                    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                    child: Column(
                      children: [
                        Text(
                          '$highPriorityCount',
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: AppTheme.error),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'High Priority',
                          style: TextStyle(fontSize: 12, color: AppTheme.onSurface.withValues(alpha: 0.7), fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Priority Filter Chips
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: ['All', 'High', 'Medium', 'Low'].map((p) {
                  final isSelected = _selectedPriority == p;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8.0),
                    child: FilterChip(
                      selected: isSelected,
                      label: Text(p),
                      labelStyle: TextStyle(
                        color: isSelected ? AppTheme.primary : AppTheme.onBackground,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                        fontSize: 12,
                      ),
                      selectedColor: AppTheme.primary.withValues(alpha: 0.15),
                      backgroundColor: AppTheme.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                        side: BorderSide(
                          color: isSelected ? AppTheme.primary : AppTheme.onSurface.withValues(alpha: 0.15),
                        ),
                      ),
                      onSelected: (_) => setState(() => _selectedPriority = p),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 16),

            const SectionHeader(title: 'Tasks Available for Claiming'),
            const SizedBox(height: 12),

            if (filtered.isEmpty)
              AppCard(
                padding: const EdgeInsets.all(32),
                child: Center(
                  child: Column(
                    children: [
                      Icon(Icons.assignment_turned_in_rounded, size: 44, color: AppTheme.onSurface.withValues(alpha: 0.4)),
                      const SizedBox(height: 12),
                      Text(
                        'No available complaints matching filters.',
                        style: TextStyle(color: AppTheme.onSurface.withValues(alpha: 0.7), fontSize: 13),
                      ),
                    ],
                  ),
                ),
              )
            else
              ...filtered.map((complaint) => _buildComplaintCard(complaint, isOnDuty, allowSelfAssign, limitReached)),
          ],
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(child: Text('Error loading tasks: $err')),
    );
  }

  Widget _buildComplaintCard(
    ComplaintModel complaint,
    bool isOnDuty,
    bool allowSelfAssign,
    bool limitReached,
  ) {
    final canClaim = isOnDuty && allowSelfAssign && !limitReached;

    BadgeType badgeType = BadgeType.info;
    if (complaint.priority == 'High') {
      badgeType = BadgeType.error;
    } else if (complaint.priority == 'Medium') {
      badgeType = BadgeType.warning;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 14.0),
      child: AppCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                StatusBadge(
                  text: '${complaint.priority.toUpperCase()} PRIORITY',
                  type: badgeType,
                ),
                Text(
                  _formatTimeAgo(complaint.createdAt),
                  style: TextStyle(fontSize: 12, color: AppTheme.onSurface.withValues(alpha: 0.6), fontWeight: FontWeight.w500),
                ),
              ],
            ),
            const SizedBox(height: 12),

            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.network(
                    complaint.imageUrl,
                    width: 70,
                    height: 70,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      width: 70,
                      height: 70,
                      color: AppTheme.surfaceVariant,
                      child: const Icon(Icons.cleaning_services_rounded, color: Colors.grey, size: 28),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        complaint.category,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppTheme.onBackground),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        complaint.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: AppTheme.onSurface.withValues(alpha: 0.8), fontSize: 13, height: 1.3),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            if (complaint.address.isNotEmpty)
              Row(
                children: [
                  const Icon(Icons.location_on_outlined, size: 15, color: AppTheme.primary),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      complaint.address,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: AppTheme.onBackground),
                    ),
                  ),
                  if (complaint.distanceKm != null) ...[
                    const SizedBox(width: 8),
                    Row(
                      children: [
                        Icon(Icons.straighten_rounded, size: 14, color: AppTheme.onSurface.withValues(alpha: 0.5)),
                        const SizedBox(width: 2),
                        Text(
                          '${complaint.distanceKm} km',
                          style: TextStyle(fontSize: 11, color: AppTheme.onSurface.withValues(alpha: 0.7), fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ],
                ],
              ),

            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 42,
                    child: OutlinedButton(
                      onPressed: () => _showComplaintDetailsModal(complaint),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.onBackground,
                        side: BorderSide(color: AppTheme.onSurface.withValues(alpha: 0.2)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      child: const Text('View Details', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 42,
                    child: ElevatedButton(
                      onPressed: canClaim ? () => _handleClaimComplaint(complaint) : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      child: const Text('Claim Task', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGvpsTab(
    AsyncValue<List<GVPModel>> state,
    bool isOnDuty,
    bool allowSelfAssign,
    bool limitReached,
  ) {
    return state.when(
      data: (gvps) {
        if (gvps.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.location_off_rounded, size: 48, color: AppTheme.onSurface.withValues(alpha: 0.4)),
                const SizedBox(height: 12),
                Text('No available GVP hotspots.', style: TextStyle(color: AppTheme.onSurface.withValues(alpha: 0.7), fontSize: 13)),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 100), // Bottom padding for floating nav
          itemCount: gvps.length,
          itemBuilder: (context, index) {
            final gvp = gvps[index];
            final canClaim = isOnDuty && allowSelfAssign && !limitReached;

            BadgeType gvpBadgeType = BadgeType.warning;
            if (gvp.severity == 'Critical' || gvp.severity == 'High') {
              gvpBadgeType = BadgeType.error;
            }

            return Padding(
              padding: const EdgeInsets.only(bottom: 14.0),
              child: AppCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        StatusBadge(
                          text: 'GVP HOTSPOT (${gvp.severity.toUpperCase()})',
                          type: gvpBadgeType,
                        ),
                        Text(
                          '${gvp.complaintCount} complaints',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.primary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    Text(
                      gvp.address.isNotEmpty ? gvp.address : 'Auto-detected Garbage Hotspot',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppTheme.onBackground),
                    ),
                    const SizedBox(height: 14),

                    SizedBox(
                      width: double.infinity,
                      height: 42,
                      child: ElevatedButton(
                        onPressed: canClaim ? () => _handleClaimGVP(gvp) : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: const Text('Claim GVP Hotspot', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(child: Text('Error loading GVPs: $err')),
    );
  }

  void _showComplaintDetailsModal(ComplaintModel complaint) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 16),
            Text(complaint.category, style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            StatusBadge(
              text: complaint.priority,
              type: complaint.priority == 'High' ? BadgeType.error : (complaint.priority == 'Medium' ? BadgeType.warning : BadgeType.info),
            ),
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.network(
                complaint.imageUrl,
                height: 180,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(height: 180, color: Colors.grey[200]),
              ),
            ),
            const SizedBox(height: 16),
            Text('Description:', style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.onSurface.withValues(alpha: 0.7))),
            const SizedBox(height: 4),
            Text(complaint.description, style: const TextStyle(fontSize: 15)),
            const SizedBox(height: 16),
            if (complaint.address.isNotEmpty) ...[
              Text('Location Address:', style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.onSurface.withValues(alpha: 0.7))),
              const SizedBox(height: 4),
              Text(complaint.address, style: const TextStyle(fontSize: 14)),
              const SizedBox(height: 16),
            ],
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  _handleClaimComplaint(complaint);
                },
                style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primary),
                child: const Text('Claim Task Now'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
