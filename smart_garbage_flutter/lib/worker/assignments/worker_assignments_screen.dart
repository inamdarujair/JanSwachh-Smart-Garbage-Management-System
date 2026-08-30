import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../shared/components/app_card.dart';
import '../../shared/components/section_header.dart';
import '../../shared/components/status_badge.dart';
import '../../core/theme.dart';
import '../../shared/providers/complaint_provider.dart';
import '../../shared/providers/gvp_provider.dart';
import '../../shared/models/complaint_model.dart';
import 'worker_assignment_detail_screen.dart';
import 'release_assignment_modal.dart';

class WorkerAssignmentsScreen extends ConsumerStatefulWidget {
  const WorkerAssignmentsScreen({super.key});

  @override
  ConsumerState<WorkerAssignmentsScreen> createState() => _WorkerAssignmentsScreenState();
}

class _WorkerAssignmentsScreenState extends ConsumerState<WorkerAssignmentsScreen> {
  void _navigateToDetail(ComplaintModel complaint) {
    debugPrint('[WORKER FLOW] CARD TAPPED');
    debugPrint('[WORKER FLOW] COMPLAINT ID = ${complaint.id}');
    debugPrint('[WORKER FLOW] NAVIGATION START');

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => WorkerAssignmentDetailScreen(
          complaintId: complaint.id,
          initialComplaint: complaint,
        ),
      ),
    ).then((_) {
      debugPrint('[WORKER FLOW] NAVIGATION RETURNED');
      if (mounted) {
        ref.read(complaintListProvider.notifier).fetchComplaints();
      }
    });
  }

  Future<void> _makePhoneCall(String phoneNumber) async {
    final cleanPhone = phoneNumber.replaceAll(RegExp(r'[^\d+]'), '');
    final uri = Uri.parse('tel:$cleanPhone');
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Cannot launch phone dialer for $phoneNumber')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open phone app: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final complaintState = ref.watch(complaintListProvider);
    final gvpState = ref.watch(gvpListProvider);

    final gvpCount = gvpState.value?.length ?? 0;

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text(
          'Worker Dashboard',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: AppTheme.onBackground),
        ),
        backgroundColor: AppTheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 1,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: AppTheme.onBackground),
            tooltip: 'Refresh Assignments',
            onPressed: () {
              ref.read(complaintListProvider.notifier).fetchComplaints();
              ref.read(gvpListProvider.notifier).fetchGVPs();
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: complaintState.when(
        data: (complaints) {
          final pending = complaints.where((c) => c.status != 'Resolved').toList();
          final completed = complaints.where((c) => c.status == 'Resolved').toList();

          final totalAssigned = complaints.length;
          final overallProgressPct = totalAssigned > 0 ? ((completed.length / totalAssigned) * 100).round() : 100;

          return RefreshIndicator(
            onRefresh: () async {
              ref.read(complaintListProvider.notifier).fetchComplaints();
              await ref.read(gvpListProvider.notifier).fetchGVPs();
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 100), // Bottom padding for floating nav
              children: [
                // FEATURE 3 — WORKER DASHBOARD SUMMARY STATS CARD
                AppCard(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Workload Overview',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17, color: AppTheme.onBackground),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${pending.length} Active • ${completed.length} Completed',
                                style: TextStyle(color: AppTheme.onSurface.withValues(alpha: 0.7), fontSize: 13),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: AppTheme.primary.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: AppTheme.primary.withValues(alpha: 0.2)),
                            ),
                            child: Text(
                              '$overallProgressPct% Done',
                              style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primary, fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: (overallProgressPct / 100.0).clamp(0.0, 1.0),
                          minHeight: 8,
                          backgroundColor: AppTheme.surfaceVariant,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            overallProgressPct >= 80 ? AppTheme.success : (overallProgressPct >= 50 ? AppTheme.warning : AppTheme.error),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Metrics Summary Grid
                      Row(
                        children: [
                          Expanded(
                            child: _dashboardMetricBox(
                              'Active',
                              '${pending.length}',
                              Icons.pending_actions_rounded,
                              AppTheme.warning,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _dashboardMetricBox(
                              'Resolved',
                              '${completed.length}',
                              Icons.check_circle_rounded,
                              AppTheme.success,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _dashboardMetricBox(
                              'Assigned GVPs',
                              '$gvpCount',
                              Icons.location_on_rounded,
                              AppTheme.secondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // ACTIVE ASSIGNMENTS SECTION
                SectionHeader(
                  title: 'Active Assignments (${pending.length})',
                  subtitle: 'Complaints currently assigned to you',
                ),
                const SizedBox(height: 14),

                if (pending.isEmpty)
                  AppCard(
                    padding: const EdgeInsets.all(32),
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.assignment_turned_in_rounded, size: 48, color: AppTheme.primary.withValues(alpha: 0.4)),
                          const SizedBox(height: 12),
                          const Text(
                            'All Caught Up!',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppTheme.onBackground),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'No active complaint assignments right now.',
                            style: TextStyle(color: AppTheme.onSurface.withValues(alpha: 0.7), fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  ...pending.map((complaint) => Padding(
                        padding: const EdgeInsets.only(bottom: 14.0),
                        child: AppCard(
                          padding: const EdgeInsets.all(16),
                          onTap: () => _navigateToDetail(complaint),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: Image.network(
                                      complaint.imageUrl,
                                      width: 68,
                                      height: 68,
                                      fit: BoxFit.cover,
                                      errorBuilder: (context, error, stackTrace) => Container(
                                        width: 68,
                                        height: 68,
                                        color: AppTheme.surfaceVariant,
                                        child: const Icon(Icons.broken_image_rounded, color: Colors.grey, size: 28),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Expanded(
                                              child: Text(
                                                complaint.category,
                                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppTheme.onBackground),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            StatusBadge(text: complaint.status),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          complaint.description,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(color: AppTheme.onSurface.withValues(alpha: 0.8), fontSize: 13),
                                        ),
                                        const SizedBox(height: 6),
                                        Row(
                                          children: [
                                            Icon(Icons.location_on_outlined, size: 13, color: AppTheme.onSurface.withValues(alpha: 0.6)),
                                            const SizedBox(width: 3),
                                            Expanded(
                                              child: Text(
                                                complaint.address.isNotEmpty ? complaint.address : 'Location available',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(fontSize: 11, color: AppTheme.onSurface.withValues(alpha: 0.6)),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),

                              // CITIZEN IDENTITY ON COMPLAINT CARD
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                decoration: BoxDecoration(
                                  color: AppTheme.primary.withValues(alpha: 0.06),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: AppTheme.primary.withValues(alpha: 0.12)),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Row(
                                        children: [
                                          const Icon(Icons.person_outline_rounded, size: 14, color: AppTheme.primary),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              'Citizen: ${complaint.citizenName}',
                                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.onBackground),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (complaint.citizenPhone.isNotEmpty)
                                      GestureDetector(
                                        onTap: () => _makePhoneCall(complaint.citizenPhone),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: AppTheme.primary,
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Row(
                                            children: [
                                              const Icon(Icons.call_rounded, size: 11, color: Colors.white),
                                              const SizedBox(width: 4),
                                              Text(
                                                complaint.citizenPhone,
                                                style: const TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.bold),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: () => _navigateToDetail(complaint),
                                      icon: const Icon(Icons.info_outline_rounded, size: 15),
                                      label: const Text('View Details', style: TextStyle(fontSize: 12)),
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(vertical: 10),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: () {
                                        ReleaseAssignmentModal.show(
                                          context,
                                          taskId: complaint.id,
                                          taskType: 'COMPLAINT',
                                          title: '${complaint.category} (${complaint.id.substring(complaint.id.length > 6 ? complaint.id.length - 6 : 0)})',
                                        );
                                      },
                                      icon: const Icon(Icons.assignment_return_rounded, size: 15, color: AppTheme.error),
                                      label: const Text(
                                        'Release',
                                        style: TextStyle(color: AppTheme.error, fontSize: 12, fontWeight: FontWeight.bold),
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        side: const BorderSide(color: AppTheme.error),
                                        padding: const EdgeInsets.symmetric(vertical: 10),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      )),

                const SizedBox(height: 24),

                // COMPLETED ASSIGNMENTS SECTION
                SectionHeader(
                  title: 'Completed Assignments (${completed.length})',
                  subtitle: 'Tasks resolved successfully',
                ),
                const SizedBox(height: 14),

                if (completed.isEmpty)
                  AppCard(
                    padding: const EdgeInsets.all(24),
                    child: Center(
                      child: Text(
                        'No completed assignments yet.',
                        style: TextStyle(color: AppTheme.onSurface.withValues(alpha: 0.6), fontSize: 13),
                      ),
                    ),
                  )
                else
                  ...completed.map((complaint) => Padding(
                        padding: const EdgeInsets.only(bottom: 12.0),
                        child: AppCard(
                          padding: const EdgeInsets.all(14),
                          onTap: () => _navigateToDetail(complaint),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: AppTheme.success.withValues(alpha: 0.12),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.check_circle_rounded, color: AppTheme.success, size: 22),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      complaint.category,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                        color: AppTheme.onBackground,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Reported by ${complaint.citizenName}',
                                      style: TextStyle(fontSize: 12, color: AppTheme.onSurface.withValues(alpha: 0.6)),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppTheme.success.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Text(
                                  'RESOLVED',
                                  style: TextStyle(color: AppTheme.success, fontWeight: FontWeight.bold, fontSize: 10),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )),
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(child: Text(err.toString())),
      ),
    );
  }

  Widget _dashboardMetricBox(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 4),
          Text(value, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: color)),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppTheme.onSurface.withValues(alpha: 0.8)),
          ),
        ],
      ),
    );
  }
}
