import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme.dart';
import '../../shared/components/app_card.dart';
import '../../shared/components/section_header.dart';
import '../../shared/components/status_badge.dart';
import '../../shared/models/complaint_model.dart';
import '../../shared/providers/complaint_provider.dart';
import 'cleaning_verification_screen.dart';

class CleaningProofScreen extends ConsumerWidget {
  const CleaningProofScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final complaintState = ref.watch(complaintListProvider);

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text(
          'Cleaning Verification',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: AppTheme.onBackground),
        ),
        backgroundColor: AppTheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 1,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: AppTheme.onBackground),
            tooltip: 'Refresh Tasks',
            onPressed: () => ref.read(complaintListProvider.notifier).fetchComplaints(),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: complaintState.when(
        data: (complaints) {
          final activeComplaints = complaints.where((c) => c.status != 'Resolved').toList();
          final resolvedComplaints = complaints.where((c) => c.status == 'Resolved').toList();

          if (complaints.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.cleaning_services_rounded, size: 54, color: AppTheme.onSurface.withValues(alpha: 0.3)),
                  const SizedBox(height: 16),
                  Text(
                    'No assigned complaints to clean.',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: AppTheme.onSurface.withValues(alpha: 0.7)),
                  ),
                ],
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 100), // Bottom padding for floating nav
            children: [
              const SectionHeader(
                title: 'Active Cleaning Tasks',
                subtitle: 'Select a task to upload before & after photos for AI verification',
              ),
              const SizedBox(height: 14),

              if (activeComplaints.isEmpty)
                AppCard(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: Text(
                      'All assigned tasks are completed!',
                      style: TextStyle(color: AppTheme.onSurface.withValues(alpha: 0.7), fontWeight: FontWeight.w600),
                    ),
                  ),
                )
              else
                ...activeComplaints.map((complaint) => Padding(
                      padding: const EdgeInsets.only(bottom: 14.0),
                      child: _CleaningTaskCard(complaint: complaint),
                    )),

              if (resolvedComplaints.isNotEmpty) ...[
                const SizedBox(height: 24),
                const SectionHeader(title: 'Verified & Resolved Tasks'),
                const SizedBox(height: 14),
                ...resolvedComplaints.map((complaint) => Padding(
                      padding: const EdgeInsets.only(bottom: 14.0),
                      child: _CleaningTaskCard(complaint: complaint, isResolved: true),
                    )),
              ],
            ],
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
                onPressed: () => ref.read(complaintListProvider.notifier).fetchComplaints(),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CleaningTaskCard extends StatelessWidget {
  final ComplaintModel complaint;
  final bool isResolved;

  const _CleaningTaskCard({required this.complaint, this.isResolved = false});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  complaint.imageUrl,
                  width: 70,
                  height: 70,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => Container(
                    width: 70,
                    height: 70,
                    color: Colors.grey[200],
                    child: const Icon(Icons.broken_image, color: Colors.grey),
                  ),
                ),
              ),
              const SizedBox(width: 16),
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
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        StatusBadge(
                          text: complaint.status,
                          type: isResolved ? BadgeType.success : BadgeType.warning,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      complaint.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: AppTheme.onSurface, fontSize: 13),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.calendar_today_rounded, size: 12, color: AppTheme.onSurface),
                        const SizedBox(width: 4),
                        Text(
                          'Assigned: ${complaint.createdAt.day}/${complaint.createdAt.month}/${complaint.createdAt.year}',
                          style: const TextStyle(fontSize: 11, color: AppTheme.onSurface),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => CleaningVerificationScreen(complaint: complaint),
                  ),
                );
              },
              icon: Icon(
                isResolved ? Icons.verified_rounded : Icons.cleaning_services_rounded,
                size: 18,
              ),
              label: Text(isResolved ? 'View AI Verification' : 'Start Cleaning Verification'),
              style: ElevatedButton.styleFrom(
                backgroundColor: isResolved ? AppTheme.primary : AppTheme.secondary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}