import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme.dart';
import '../../shared/components/app_card.dart';
import '../../shared/components/status_badge.dart';
import '../../shared/providers/complaint_provider.dart';
import 'admin_assign_worker_screen.dart';

class AdminComplaintsScreen extends ConsumerStatefulWidget {
  const AdminComplaintsScreen({super.key});

  @override
  ConsumerState<AdminComplaintsScreen> createState() => _AdminComplaintsScreenState();
}

class _AdminComplaintsScreenState extends ConsumerState<AdminComplaintsScreen> {
  @override
  Widget build(BuildContext context) {
    final complaintState = ref.watch(complaintListProvider);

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
            tooltip: 'Refresh Complaints',
            onPressed: () => ref.read(complaintListProvider.notifier).fetchComplaints(),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: complaintState.when(
        data: (complaints) {
          if (complaints.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.report_off_rounded, size: 54, color: AppTheme.onSurface.withValues(alpha: 0.3)),
                  const SizedBox(height: 16),
                  Text(
                    'No complaints in the system.',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: AppTheme.onSurface.withValues(alpha: 0.7)),
                  ),
                ],
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 100), // Bottom padding for floating nav
            itemCount: complaints.length,
            separatorBuilder: (context, index) => const SizedBox(height: 14),
            itemBuilder: (context, index) {
              final complaint = complaints[index];
              return AppCard(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => AdminAssignWorkerScreen(complaint: complaint)),
                ),
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: (complaint.imageUrl.isNotEmpty && (complaint.imageUrl.startsWith('http://') || complaint.imageUrl.startsWith('https://')))
                          ? Image.network(
                              complaint.imageUrl,
                              width: 64,
                              height: 64,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) => Container(
                                width: 64,
                                height: 64,
                                color: AppTheme.surfaceVariant,
                                child: const Icon(Icons.broken_image_rounded, color: Colors.grey),
                              ),
                            )
                          : Container(
                              width: 64,
                              height: 64,
                              color: AppTheme.surfaceVariant,
                              child: const Icon(Icons.report_problem_outlined, color: Colors.grey),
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
                          const SizedBox(height: 8),
                          if (complaint.assignedWorker != null)
                            Row(
                              children: [
                                const Icon(Icons.person_rounded, size: 14, color: AppTheme.secondary),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    'Assigned to: ${complaint.assignedWorkerName}',
                                    style: const TextStyle(fontSize: 12, color: AppTheme.secondary, fontWeight: FontWeight.w600),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            )
                          else
                            const Row(
                              children: [
                                Icon(Icons.person_add_alt_1_rounded, size: 14, color: AppTheme.primary),
                                SizedBox(width: 4),
                                Text(
                                  'Unassigned - Tap to assign',
                                  style: TextStyle(fontSize: 12, color: AppTheme.primary, fontWeight: FontWeight.bold),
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
    );
  }
}
