import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/api/users_api.dart';
import '../../shared/providers/gvp_provider.dart';
import '../../shared/providers/complaint_provider.dart';
import '../../shared/models/user_model.dart';
import '../../shared/models/gvp_model.dart';
import '../../shared/models/complaint_model.dart';
import '../../shared/components/app_card.dart';
import '../../shared/components/status_badge.dart';
import '../../core/theme.dart';

class WorkerManagerScreen extends ConsumerWidget {
  const WorkerManagerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final workersAsync = ref.watch(workerListProvider);
    final gvpsAsync = ref.watch(gvpListProvider);
    final complaintsAsync = ref.watch(complaintListProvider);

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text(
          'Worker Management & Team',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: AppTheme.onBackground),
        ),
        backgroundColor: AppTheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 1,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: AppTheme.onBackground),
            tooltip: 'Refresh Workers',
            onPressed: () {
              // ignore: unused_result
              ref.refresh(workerListProvider);
              ref.read(gvpListProvider.notifier).fetchGVPs();
              ref.read(complaintListProvider.notifier).fetchComplaints();
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: workersAsync.when(
        data: (workers) {
          if (workers.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.engineering_rounded, size: 54, color: AppTheme.onSurface.withValues(alpha: 0.3)),
                  const SizedBox(height: 16),
                  Text(
                    'No workers found.',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: AppTheme.onSurface.withValues(alpha: 0.7)),
                  ),
                ],
              ),
            );
          }

          final allGvps = gvpsAsync.value ?? [];
          final allComplaints = complaintsAsync.value ?? [];

          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 100), // Bottom padding for floating nav
            itemCount: workers.length,
            itemBuilder: (context, index) {
              final worker = workers[index];
              
              final assignedGvps = allGvps.where((g) {
                if (g.assignedWorker == null) return false;
                if (g.assignedWorker is String) return g.assignedWorker == worker.id;
                if (g.assignedWorker is UserModel) return (g.assignedWorker as UserModel).id == worker.id;
                return false;
              }).toList();

              final assignedComplaints = allComplaints.where((c) {
                if (c.assignedWorker == null) return false;
                if (c.assignedWorker is String) return c.assignedWorker == worker.id;
                if (c.assignedWorker is UserModel) return (c.assignedWorker as UserModel).id == worker.id;
                return false;
              }).toList();

              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: _WorkerCard(
                  worker: worker,
                  assignedGvps: assignedGvps,
                  assignedComplaints: assignedComplaints,
                ),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 48, color: AppTheme.error),
              const SizedBox(height: 16),
              Text(err.toString()),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => ref.refresh(workerListProvider),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WorkerCard extends ConsumerWidget {
  final UserModel worker;
  final List<GVPModel> assignedGvps;
  final List<ComplaintModel> assignedComplaints;

  const _WorkerCard({
    required this.worker,
    required this.assignedGvps,
    required this.assignedComplaints,
  });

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
    // Dynamic calculations from actual assigned items if worker metrics are 0
    final gvpCount = assignedGvps.length;
    final activeGvpCount = assignedGvps.where((g) => g.status != 'resolved').length;
    final complaintCount = assignedComplaints.length;
    final completedCount = assignedComplaints.where((c) => c.status == 'Resolved').length;
    final inProgressCount = assignedComplaints.where((c) => c.status == 'In Progress').length;
    final pendingCount = assignedComplaints.where((c) => c.status != 'Resolved' && c.status != 'In Progress').length;
    final totalTasks = gvpCount + complaintCount;
    final activeCount = pendingCount + inProgressCount + activeGvpCount;

    final completionRate = worker.completionRate != 100 || totalTasks == 0
        ? worker.completionRate
        : (totalTasks > 0 ? ((completedCount / totalTasks) * 100).round() : 100);

    String workload = worker.workload;
    if (activeCount >= 8) {
      workload = 'HIGH';
    } else if (activeCount >= 4) {
      workload = 'MEDIUM';
    } else {
      workload = 'LOW';
    }

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Row: Avatar, Name, Email, Status & Workload
          Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: AppTheme.primary.withValues(alpha: 0.1),
                child: Text(
                  worker.name.isNotEmpty ? worker.name.substring(0, 1).toUpperCase() : 'W',
                  style: const TextStyle(
                    color: AppTheme.primary,
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      worker.name,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      worker.email,
                      style: const TextStyle(color: AppTheme.onSurface, fontSize: 12),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Experience: ${worker.experience > 0 ? worker.experience : 3} Years',
                      style: const TextStyle(color: AppTheme.secondary, fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  StatusBadge(
                    text: worker.isActive ? 'Active' : 'Inactive',
                    type: worker.isActive ? BadgeType.success : BadgeType.error,
                  ),
                  const SizedBox(height: 6),
                  StatusBadge(
                    text: '$workload Workload',
                    type: _workloadBadgeType(workload),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Progress Bar & Percentage
          Row(
            children: [
              const Text('Progress: ', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: completionRate / 100.0,
                    minHeight: 8,
                    backgroundColor: AppTheme.surfaceVariant,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      completionRate >= 80
                          ? AppTheme.primary
                          : (completionRate >= 50 ? AppTheme.warning : AppTheme.error),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '$completionRate%',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Metrics Summary Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _metricChip('Completed', '$completedCount', AppTheme.primary),
              _metricChip('Active', '$activeCount', AppTheme.warning),
              _metricChip('Pending', '$pendingCount', AppTheme.accent),
              _metricChip('GVPs', '$gvpCount', AppTheme.secondary),
            ],
          ),
          const SizedBox(height: 16),

          // Action Buttons
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _showPerformanceModal(context, ref, completionRate, workload, completedCount, activeCount, pendingCount, gvpCount, totalTasks),
                  icon: const Icon(Icons.analytics_rounded, size: 16),
                  label: const Text('View Performance', style: TextStyle(fontSize: 12)),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    side: const BorderSide(color: AppTheme.primary),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => _showAssignmentsModal(context, ref),
                  icon: const Icon(Icons.swap_horiz_rounded, size: 16),
                  label: const Text('View / Reassign', style: TextStyle(fontSize: 12)),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    backgroundColor: AppTheme.primary,
                    foregroundColor: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _metricChip(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          Text(value, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: color)),
          Text(label, style: const TextStyle(fontSize: 10, color: AppTheme.onSurface)),
        ],
      ),
    );
  }

  void _showPerformanceModal(
    BuildContext context,
    WidgetRef ref,
    int completionRate,
    String workload,
    int completedCount,
    int activeCount,
    int pendingCount,
    int gvpCount,
    int totalTasks,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.background,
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
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: AppTheme.primary.withValues(alpha: 0.1),
                  child: Text(
                    worker.name.substring(0, 1).toUpperCase(),
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: AppTheme.primary),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(worker.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                      Text(worker.email, style: const TextStyle(color: AppTheme.onSurface, fontSize: 13)),
                    ],
                  ),
                ),
                StatusBadge(text: '$workload Workload', type: _workloadBadgeType(workload)),
              ],
            ),
            const SizedBox(height: 20),
            const Divider(),
            const SizedBox(height: 16),

            // Worker Info List
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Role:', style: TextStyle(color: AppTheme.onSurface)),
                Text(worker.role.toUpperCase(), style: const TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Experience:', style: TextStyle(color: AppTheme.onSurface)),
                Text('${worker.experience > 0 ? worker.experience : 3} Years', style: const TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Status:', style: TextStyle(color: AppTheme.onSurface)),
                StatusBadge(
                  text: worker.isActive ? 'Active' : 'Inactive',
                  type: worker.isActive ? BadgeType.success : BadgeType.error,
                ),
              ],
            ),
            const SizedBox(height: 24),

            const Text('Performance Overview', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),

            // Progress Radial / Linear Indicator
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.surfaceVariant),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Overall Completion Rate', style: TextStyle(fontWeight: FontWeight.bold)),
                      Text('$completionRate%', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.primary)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: completionRate / 100.0,
                      minHeight: 10,
                      backgroundColor: AppTheme.surfaceVariant,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        completionRate >= 80
                            ? AppTheme.primary
                            : (completionRate >= 50 ? AppTheme.warning : AppTheme.error),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Metrics Grid Details
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 2.2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              children: [
                _detailStatCard('Total Tasks', '$totalTasks', Icons.assignment_rounded, AppTheme.secondary),
                _detailStatCard('Completed Tasks', '$completedCount', Icons.check_circle_rounded, AppTheme.primary),
                _detailStatCard('Active / In Progress', '$activeCount', Icons.pending_actions_rounded, AppTheme.warning),
                _detailStatCard('Assigned GVPs', '$gvpCount', Icons.location_on_rounded, AppTheme.accent),
              ],
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Close'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailStatCard(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(width: 10),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: color)),
              Text(label, style: const TextStyle(fontSize: 10, color: AppTheme.onSurface)),
            ],
          ),
        ],
      ),
    );
  }

  void _showAssignmentsModal(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        minChildSize: 0.4,
        maxChildSize: 0.95,
        expand: false,
        builder: (_, scrollController) => ListView(
          controller: scrollController,
          padding: const EdgeInsets.all(20),
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Text(
              'Assignments for ${worker.name}',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              worker.email,
              style: const TextStyle(color: AppTheme.onSurface, fontSize: 14),
            ),
            const SizedBox(height: 24),
            
            // GVP Section
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Assigned GVPs (${assignedGvps.length})',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (assignedGvps.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8.0),
                child: Text('No GVPs assigned', style: TextStyle(color: AppTheme.onSurface, fontStyle: FontStyle.italic)),
              )
            else
              ...assignedGvps.map((gvp) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: const Icon(Icons.location_on, color: AppTheme.error),
                  title: Text(gvp.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('${gvp.address}\n${gvp.complaintCount} complaints • ${gvp.severity}'),
                  isThreeLine: true,
                  trailing: TextButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _showReassignGVPDialog(context, ref, gvp);
                    },
                    child: const Text('Reassign'),
                  ),
                ),
              )),
              
            const SizedBox(height: 24),
            
            // Complaints Section
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Assigned Tasks / Complaints (${assignedComplaints.length})',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (assignedComplaints.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8.0),
                child: Text('No complaints assigned', style: TextStyle(color: AppTheme.onSurface, fontStyle: FontStyle.italic)),
              )
            else
              ...assignedComplaints.map((complaint) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: const Icon(Icons.report_problem, color: AppTheme.warning),
                  title: Text(complaint.category, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('${complaint.description}\nStatus: ${complaint.status}'),
                  isThreeLine: true,
                  trailing: TextButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _showReassignComplaintDialog(context, ref, complaint);
                    },
                    child: const Text('Reassign'),
                  ),
                ),
              )),
          ],
        ),
      ),
    );
  }

  Future<void> _showReassignGVPDialog(BuildContext context, WidgetRef ref, GVPModel gvp) async {
    final workers = await ref.read(workerListProvider.future);
    if (!context.mounted) return;

    final selected = await showDialog<UserModel>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Reassign GVP (${gvp.title})'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: workers.length,
            itemBuilder: (context, index) {
              final w = workers[index];
              final isCurrent = w.id == worker.id;
              final exp = w.experience > 0 ? w.experience : 3;
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: isCurrent ? AppTheme.primary.withValues(alpha: 0.05) : null,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppTheme.surfaceVariant),
                ),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppTheme.accent.withValues(alpha: 0.1),
                    child: Text(w.name.substring(0, 1).toUpperCase()),
                  ),
                  title: Text(w.name, style: TextStyle(fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal)),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('$exp Yrs Exp • Active Tasks: ${w.pendingTaskCount + w.inProgressTaskCount}'),
                      Text('Completion: ${w.completionRate}%', style: const TextStyle(fontSize: 11)),
                    ],
                  ),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      StatusBadge(text: w.workload, type: _workloadBadgeType(w.workload)),
                      if (isCurrent) const Text('(Current)', style: TextStyle(fontSize: 10, color: Colors.grey)),
                    ],
                  ),
                  onTap: () => Navigator.pop(ctx, w),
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

    if (selected != null && selected.id != worker.id && context.mounted) {
      try {
        await ref.read(gvpListProvider.notifier).assignWorker(gvp.id, selected.id);
        // Refresh workers list
        // ignore: unused_result
        ref.refresh(workerListProvider);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Reassigned ${gvp.title} to ${selected.name}'),
              backgroundColor: AppTheme.primary,
            ),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.toString()), backgroundColor: AppTheme.error),
          );
        }
      }
    }
  }

  Future<void> _showReassignComplaintDialog(BuildContext context, WidgetRef ref, ComplaintModel complaint) async {
    final workers = await ref.read(workerListProvider.future);
    if (!context.mounted) return;

    final selected = await showDialog<UserModel>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Reassign Task (${complaint.category})'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: workers.length,
            itemBuilder: (context, index) {
              final w = workers[index];
              final isCurrent = w.id == worker.id;
              final exp = w.experience > 0 ? w.experience : 3;
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: isCurrent ? AppTheme.primary.withValues(alpha: 0.05) : null,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppTheme.surfaceVariant),
                ),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppTheme.accent.withValues(alpha: 0.1),
                    child: Text(w.name.substring(0, 1).toUpperCase()),
                  ),
                  title: Text(w.name, style: TextStyle(fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal)),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('$exp Yrs Exp • Active Tasks: ${w.pendingTaskCount + w.inProgressTaskCount}'),
                      Text('Completion: ${w.completionRate}%', style: const TextStyle(fontSize: 11)),
                    ],
                  ),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      StatusBadge(text: w.workload, type: _workloadBadgeType(w.workload)),
                      if (isCurrent) const Text('(Current)', style: TextStyle(fontSize: 10, color: Colors.grey)),
                    ],
                  ),
                  onTap: () => Navigator.pop(ctx, w),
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

    if (selected != null && selected.id != worker.id && context.mounted) {
      try {
        await ref.read(complaintListProvider.notifier).assignWorker(complaint.id, selected.id);
        // Refresh workers list
        // ignore: unused_result
        ref.refresh(workerListProvider);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Reassigned task to ${selected.name}'),
              backgroundColor: AppTheme.primary,
            ),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.toString()), backgroundColor: AppTheme.error),
          );
        }
      }
    }
  }
}