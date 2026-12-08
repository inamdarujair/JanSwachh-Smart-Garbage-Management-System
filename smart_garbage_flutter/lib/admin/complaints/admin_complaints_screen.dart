import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme.dart';
import '../../shared/components/app_card.dart';
import '../../shared/components/section_header.dart';
import '../../shared/components/status_badge.dart';
import '../../shared/providers/complaint_provider.dart';
import 'admin_assign_worker_screen.dart';
import 'providers/admin_release_provider.dart';
import 'widgets/released_assignment_detail_dialog.dart';
import 'widgets/reassign_worker_modal.dart';

class AdminComplaintsScreen extends ConsumerStatefulWidget {
  const AdminComplaintsScreen({super.key});

  @override
  ConsumerState<AdminComplaintsScreen> createState() => _AdminComplaintsScreenState();
}

class _AdminComplaintsScreenState extends ConsumerState<AdminComplaintsScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final complaintState = ref.watch(complaintListProvider);
    final releaseStateAsync = ref.watch(adminReleaseProvider);

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text(
          'All Complaints & Issues',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: AppTheme.onBackground),
        ),
        backgroundColor: AppTheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 1,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: AppTheme.onBackground),
            tooltip: 'Refresh All Data',
            onPressed: () {
              ref.read(complaintListProvider.notifier).fetchComplaints();
              ref.read(adminReleaseProvider.notifier).fetchReleasedAssignments();
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.read(complaintListProvider.notifier).fetchComplaints();
          await ref.read(adminReleaseProvider.notifier).fetchReleasedAssignments();
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
          children: [
            // ==================================================
            // NEW UPPER SECTION: RELEASED ASSIGNMENTS MANAGEMENT
            // ==================================================
            const SectionHeader(
              title: 'Released Assignments',
              subtitle: 'Track assignments released by workers and manage reassignment.',
            ),
            const SizedBox(height: 14),

            // Live Metrics Summary Cards
            releaseStateAsync.when(
              data: (relState) {
                final summary = relState.summary;
                return Column(
                  children: [
                    // Summary Grid Row
                    Row(
                      children: [
                        Expanded(
                          child: _metricCard(
                            'Released',
                            '${summary['totalReleased'] ?? 0}',
                            Icons.assignment_return_rounded,
                            AppTheme.primary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _metricCard(
                            'Pending Review',
                            '${summary['pendingReview'] ?? 0}',
                            Icons.pending_actions_rounded,
                            AppTheme.warning,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _metricCard(
                            'Complaints',
                            '${summary['complaintsReleased'] ?? 0}',
                            Icons.report_problem_rounded,
                            AppTheme.error,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _metricCard(
                            'GVPs',
                            '${summary['gvpsReleased'] ?? 0}',
                            Icons.location_on_rounded,
                            AppTheme.secondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Search & Filters Bar
                    AppCard(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        children: [
                          TextField(
                            controller: _searchController,
                            onChanged: (val) {
                              ref.read(adminReleaseProvider.notifier).updateFilters(search: val);
                            },
                            decoration: InputDecoration(
                              hintText: 'Search by issue, worker or reason...',
                              hintStyle: TextStyle(fontSize: 12, color: AppTheme.onSurface.withValues(alpha: 0.5)),
                              prefixIcon: const Icon(Icons.search_rounded, size: 18, color: AppTheme.primary),
                              contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                              fillColor: AppTheme.background,
                              filled: true,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),

                          // Filter Chips Row
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                _filterChip(
                                  'Type: ${relState.typeFilter}',
                                  relState.typeFilter != 'ALL',
                                  () => _showTypeFilterMenu(context, relState.typeFilter),
                                ),
                                const SizedBox(width: 8),
                                _filterChip(
                                  'Status: ${relState.reviewStatusFilter.replaceAll('_', ' ')}',
                                  relState.reviewStatusFilter != 'ALL',
                                  () => _showStatusFilterMenu(context, relState.reviewStatusFilter),
                                ),
                                const SizedBox(width: 8),
                                _filterChip(
                                  'Reason: ${relState.reasonFilter}',
                                  relState.reasonFilter != 'ALL',
                                  () => _showReasonFilterMenu(context, relState.reasonFilter),
                                ),
                                if (relState.typeFilter != 'ALL' || relState.reviewStatusFilter != 'ALL' || relState.reasonFilter != 'ALL') ...[
                                  const SizedBox(width: 8),
                                  GestureDetector(
                                    onTap: () {
                                      _searchController.clear();
                                      ref.read(adminReleaseProvider.notifier).updateFilters(
                                            search: '',
                                            typeFilter: 'ALL',
                                            workerFilter: 'ALL',
                                            reasonFilter: 'ALL',
                                            reviewStatusFilter: 'ALL',
                                          );
                                    },
                                    child: const Text('Reset', style: TextStyle(fontSize: 12, color: AppTheme.error, fontWeight: FontWeight.bold)),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Recently Released Cards List
                    if (relState.assignments.isEmpty)
                      AppCard(
                        padding: const EdgeInsets.all(24),
                        child: Center(
                          child: Column(
                            children: [
                              Icon(Icons.check_circle_outline_rounded, size: 36, color: AppTheme.success.withValues(alpha: 0.5)),
                              const SizedBox(height: 8),
                              const Text('No released assignments matching filters.', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                            ],
                          ),
                        ),
                      )
                    else
                      ...relState.assignments.map((item) {
                        final releasedByMap = item['releasedBy'];
                        final workerName = (releasedByMap is Map) ? (releasedByMap['name'] ?? 'Worker') : 'Worker';
                        final type = item['type'] ?? 'COMPLAINT';
                        final title = item['title'] ?? 'Assignment';
                        final reason = item['reason'] ?? 'Not specified';
                        final details = item['details'] ?? '';
                        final reviewStatus = (item['reviewStatus'] ?? 'UNDER_REVIEW').toString().toUpperCase().replaceAll(' ', '_');
                        final releasedAtRaw = item['releasedAt'];
                        final releasedAt = releasedAtRaw != null ? DateTime.tryParse(releasedAtRaw.toString()) : null;
                        final formattedTime = releasedAt != null ? '${releasedAt.hour.toString().padLeft(2, '0')}:${releasedAt.minute.toString().padLeft(2, '0')}' : 'Today';

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12.0),
                          child: AppCard(
                            padding: const EdgeInsets.all(14),
                            onTap: () => ReleasedAssignmentDetailDialog.show(context, item),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: type == 'COMPLAINT' ? AppTheme.error.withValues(alpha: 0.1) : AppTheme.secondary.withValues(alpha: 0.1),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        type == 'COMPLAINT' ? 'COMPLAINT' : 'GVP HOTSPOT',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          color: type == 'COMPLAINT' ? AppTheme.error : AppTheme.secondary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        title,
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppTheme.onBackground),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    StatusBadge(
                                      text: reviewStatus.replaceAll('_', ' '),
                                      type: reviewStatus == 'APPROVED'
                                          ? BadgeType.success
                                          : (reviewStatus == 'REJECTED' ? BadgeType.error : BadgeType.warning),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    const Icon(Icons.person_outline_rounded, size: 14, color: AppTheme.primary),
                                    const SizedBox(width: 4),
                                    Text('Released by: ', style: TextStyle(fontSize: 12, color: AppTheme.onSurface.withValues(alpha: 0.7))),
                                    Text(workerName, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.onBackground)),
                                    const Spacer(),
                                    Icon(Icons.access_time_rounded, size: 12, color: AppTheme.onSurface.withValues(alpha: 0.5)),
                                    const SizedBox(width: 2),
                                    Text(formattedTime, style: TextStyle(fontSize: 11, color: AppTheme.onSurface.withValues(alpha: 0.6))),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: AppTheme.background,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('Reason: $reason', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.error)),
                                      if (details.toString().trim().isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        Text('Details: $details', style: TextStyle(fontSize: 11, color: AppTheme.onSurface.withValues(alpha: 0.7))),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed: () => ReleasedAssignmentDetailDialog.show(context, item),
                                        icon: const Icon(Icons.visibility_outlined, size: 14),
                                        label: const Text('View', style: TextStyle(fontSize: 12)),
                                        style: OutlinedButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(vertical: 8),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: ElevatedButton.icon(
                                        onPressed: () async {
                                          final id = item['id'] ?? item['assignmentId'];
                                          await ReassignWorkerModal.show(
                                            context,
                                            taskId: id,
                                            taskType: type,
                                            taskTitle: title,
                                            currentWorkerName: workerName,
                                          );
                                        },
                                        icon: const Icon(Icons.person_add_alt_1_rounded, size: 14),
                                        label: const Text('Reassign', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppTheme.primary,
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(vertical: 8),
                                          elevation: 0,
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                  ],
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, st) => Center(child: Text(err.toString())),
            ),

            const SizedBox(height: 24),
            const Divider(),
            const SizedBox(height: 14),

            // ==================================================
            // LOWER SECTION: ALL COMPLAINTS LIST
            // ==================================================
            const SectionHeader(
              title: 'All Complaints List',
              subtitle: 'Full list of user-submitted complaints',
            ),
            const SizedBox(height: 12),

            complaintState.when(
              data: (complaints) {
                if (complaints.isEmpty) {
                  return const AppCard(
                    padding: EdgeInsets.all(24),
                    child: Center(child: Text('No complaints in system.')),
                  );
                }
                return ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: complaints.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final complaint = complaints[index];
                    return AppCard(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (context) => AdminAssignWorkerScreen(complaint: complaint)),
                      ),
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: (complaint.imageUrl.isNotEmpty && (complaint.imageUrl.startsWith('http://') || complaint.imageUrl.startsWith('https://')))
                                ? Image.network(
                                    complaint.imageUrl,
                                    width: 56,
                                    height: 56,
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stackTrace) => Container(
                                      width: 56,
                                      height: 56,
                                      color: AppTheme.surfaceVariant,
                                      child: const Icon(Icons.broken_image_rounded, color: Colors.grey, size: 24),
                                    ),
                                  )
                                : Container(
                                    width: 56,
                                    height: 56,
                                    color: AppTheme.surfaceVariant,
                                    child: const Icon(Icons.report_problem_outlined, color: Colors.grey, size: 24),
                                  ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              complaint.category,
                                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppTheme.onBackground),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          if (complaint.isCctv) ...[
                                            const SizedBox(width: 6),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: AppTheme.secondary.withValues(alpha: 0.15),
                                                borderRadius: BorderRadius.circular(4),
                                              ),
                                              child: const Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(Icons.videocam_rounded, size: 10, color: AppTheme.secondary),
                                                  SizedBox(width: 3),
                                                  Text(
                                                    'CCTV',
                                                    style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: AppTheme.secondary),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ],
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
                                  style: TextStyle(color: AppTheme.onSurface.withValues(alpha: 0.8), fontSize: 12),
                                ),
                                const SizedBox(height: 6),
                                if (complaint.assignedWorker != null)
                                  Row(
                                    children: [
                                      const Icon(Icons.person_rounded, size: 13, color: AppTheme.secondary),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          'Assigned: ${complaint.assignedWorkerName}',
                                          style: const TextStyle(fontSize: 11, color: AppTheme.secondary, fontWeight: FontWeight.w600),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  )
                                else
                                  const Row(
                                    children: [
                                      Icon(Icons.person_add_alt_1_rounded, size: 13, color: AppTheme.primary),
                                      SizedBox(width: 4),
                                      Text(
                                        'Unassigned - Tap to assign',
                                        style: TextStyle(fontSize: 11, color: AppTheme.primary, fontWeight: FontWeight.bold),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, stack) => Center(child: Text(err.toString())),
            ),
          ],
        ),
      ),
    );
  }

  Widget _metricCard(String label, String count, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(height: 2),
          Text(count, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: color)),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: AppTheme.onSurface.withValues(alpha: 0.8)),
          ),
        ],
      ),
    );
  }

  Widget _filterChip(String label, bool isSelected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.primary : AppTheme.background,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: isSelected ? AppTheme.primary : AppTheme.surfaceVariant),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            color: isSelected ? Colors.white : AppTheme.onBackground,
          ),
        ),
      ),
    );
  }

  void _showTypeFilterMenu(BuildContext context, String current) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(title: const Text('All Types'), selected: current == 'ALL', onTap: () => _applyFilter(ctx, typeFilter: 'ALL')),
          ListTile(title: const Text('Complaints'), selected: current == 'COMPLAINT', onTap: () => _applyFilter(ctx, typeFilter: 'COMPLAINT')),
          ListTile(title: const Text('GVP Hotspots'), selected: current == 'GVP', onTap: () => _applyFilter(ctx, typeFilter: 'GVP')),
        ],
      ),
    );
  }

  void _showStatusFilterMenu(BuildContext context, String current) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(title: const Text('All Statuses'), selected: current == 'ALL', onTap: () => _applyFilter(ctx, statusFilter: 'ALL')),
          ListTile(title: const Text('Under Review'), selected: current == 'UNDER_REVIEW', onTap: () => _applyFilter(ctx, statusFilter: 'UNDER_REVIEW')),
          ListTile(title: const Text('Approved'), selected: current == 'APPROVED', onTap: () => _applyFilter(ctx, statusFilter: 'APPROVED')),
          ListTile(title: const Text('Rejected'), selected: current == 'REJECTED', onTap: () => _applyFilter(ctx, statusFilter: 'REJECTED')),
          ListTile(title: const Text('Reassigned'), selected: current == 'REASSIGNED', onTap: () => _applyFilter(ctx, statusFilter: 'REASSIGNED')),
        ],
      ),
    );
  }

  void _showReasonFilterMenu(BuildContext context, String current) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(title: const Text('All Reasons'), selected: current == 'ALL', onTap: () => _applyFilter(ctx, reasonFilter: 'ALL')),
          ListTile(title: const Text('Vehicle / equipment unavailable'), onTap: () => _applyFilter(ctx, reasonFilter: 'Vehicle / equipment unavailable')),
          ListTile(title: const Text('Too far from current location'), onTap: () => _applyFilter(ctx, reasonFilter: 'Too far from current location')),
          ListTile(title: const Text('Safety concern'), onTap: () => _applyFilter(ctx, reasonFilter: 'Safety concern')),
          ListTile(title: const Text('Workload too high'), onTap: () => _applyFilter(ctx, reasonFilter: 'Workload too high')),
          ListTile(title: const Text('Personal emergency'), onTap: () => _applyFilter(ctx, reasonFilter: 'Personal emergency')),
          ListTile(title: const Text('Incorrect assignment'), onTap: () => _applyFilter(ctx, reasonFilter: 'Incorrect assignment')),
          ListTile(title: const Text('Other'), onTap: () => _applyFilter(ctx, reasonFilter: 'Other')),
        ],
      ),
    );
  }

  void _applyFilter(BuildContext ctx, {String? typeFilter, String? statusFilter, String? reasonFilter}) {
    Navigator.pop(ctx);
    ref.read(adminReleaseProvider.notifier).updateFilters(
          typeFilter: typeFilter,
          reviewStatusFilter: statusFilter,
          reasonFilter: reasonFilter,
        );
  }
}
