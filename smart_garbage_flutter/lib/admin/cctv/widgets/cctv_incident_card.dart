import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme.dart';
import '../../../shared/components/app_card.dart';
import '../../complaints/admin_assign_worker_screen.dart';
import '../../../shared/models/complaint_model.dart';
import '../models/cctv_models.dart';
import '../providers/cctv_provider.dart';
import '../cctv_incident_detail_screen.dart';

class CctvIncidentCard extends ConsumerWidget {
  final CctvIncidentItem incident;
  final VoidCallback? onTap;

  const CctvIncidentCard({
    super.key,
    required this.incident,
    this.onTap,
  });

  void _showReviewDialog(BuildContext context, WidgetRef ref) {
    String selectedPriority = 'Medium';
    final notesController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          backgroundColor: AppTheme.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              Icon(
                incident.category == DetectionCategory.garbageAccumulation
                    ? Icons.delete_sweep_rounded
                    : Icons.warning_amber_rounded,
                color: AppTheme.primary,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Review Incident',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Group ID: ${incident.groupId}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 4),
                Text('Camera: ${incident.cameraSourceName}'),
                Text('Time Span: ${incident.timeSpan} (${incident.detectionCount} frames)'),
                Text('Peak Confidence: ${(incident.peakConfidence * 100).toInt()}%'),
                if (incident.associatedGvpAddress != null) ...[
                  const SizedBox(height: 4),
                  Text('GVP: ${incident.associatedGvpAddress}', style: const TextStyle(fontSize: 12, color: AppTheme.primary)),
                ],
                const SizedBox(height: 12),
                const Text('Complaint Priority:', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  initialValue: selectedPriority,
                  decoration: InputDecoration(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    fillColor: AppTheme.surfaceVariant,
                    filled: true,
                  ),
                  items: const [
                    DropdownMenuItem(value: 'Low', child: Text('Low Priority')),
                    DropdownMenuItem(value: 'Medium', child: Text('Medium Priority')),
                    DropdownMenuItem(value: 'High', child: Text('High Priority')),
                  ],
                  onChanged: (val) {
                    if (val != null) setState(() => selectedPriority = val);
                  },
                ),
                const SizedBox(height: 12),
                const Text('Review Notes (Optional):', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                const SizedBox(height: 6),
                TextField(
                  controller: notesController,
                  decoration: InputDecoration(
                    hintText: 'Add audit notes or observation details...',
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    fillColor: AppTheme.surfaceVariant,
                    filled: true,
                  ),
                  maxLines: 2,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            OutlinedButton(
              onPressed: () async {
                Navigator.pop(ctx);
                try {
                  await ref.read(cctvProvider.notifier).reviewIncident(
                        incident.groupId,
                        reviewStatus: 'REJECTED',
                        notes: notesController.text.trim().isNotEmpty ? notesController.text.trim() : 'Dismissed by Admin',
                      );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Incident group marked as Dismissed.')),
                    );
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Review failed: $e'), backgroundColor: AppTheme.error),
                    );
                  }
                }
              },
              style: OutlinedButton.styleFrom(foregroundColor: AppTheme.error),
              child: const Text('Dismiss'),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(ctx);
                try {
                  await ref.read(cctvProvider.notifier).reviewIncident(
                        incident.groupId,
                        reviewStatus: 'APPROVED',
                        createComplaint: true,
                        priority: selectedPriority,
                        notes: notesController.text.trim().isNotEmpty ? notesController.text.trim() : null,
                      );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Incident Approved & linked to complaint draft!'),
                        backgroundColor: AppTheme.primary,
                      ),
                    );
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Approval failed: $e'), backgroundColor: AppTheme.error),
                    );
                  }
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.white,
              ),
              child: const Text('Approve & Link'),
            ),
          ],
        ),
      ),
    );
  }

  void _openLinkedComplaint(BuildContext context) {
    if (incident.linkedComplaint != null) {
      final complaintModel = ComplaintModel.fromJson(incident.linkedComplaint!);
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => AdminAssignWorkerScreen(complaint: complaintModel),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Linked Complaint ID: ${incident.linkedComplaintId ?? "Pending"}')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isApproved = incident.reviewStatus == 'APPROVED';
    final isRejected = incident.reviewStatus == 'REJECTED';
    final hasComplaint = incident.linkedComplaintId != null || incident.complaintStatus == 'CREATED';

    return AppCard(
      onTap: onTap ??
          () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => CctvIncidentDetailScreen(incident: incident),
                ),
              ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Group ID badge, Category icon & Review Status badge
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(incident.category.icon, size: 13, color: AppTheme.primary),
                    const SizedBox(width: 4),
                    Text(
                      incident.category.label,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceVariant,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  '${incident.detectionCount} frames',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.onSurface.withValues(alpha: 0.8),
                  ),
                ),
              ),
              const Spacer(),
              // Status Badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isApproved
                      ? AppTheme.primary.withValues(alpha: 0.15)
                      : (isRejected
                          ? AppTheme.error.withValues(alpha: 0.15)
                          : AppTheme.warning.withValues(alpha: 0.15)),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  isApproved ? 'Approved' : (isRejected ? 'Dismissed' : 'Pending Review'),
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: isApproved
                        ? AppTheme.primary
                        : (isRejected ? AppTheme.error : AppTheme.warning),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // Main Row: Camera, Timespan, Confidence & Thumbnail Preview
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Snapshot Thumbnail Preview
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: 64,
                  height: 64,
                  color: AppTheme.surfaceVariant,
                  child: const Icon(
                    Icons.videocam_rounded,
                    color: AppTheme.secondary,
                    size: 32,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              // Incident details
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      incident.cameraSourceName,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        color: AppTheme.onBackground,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Time: ${incident.timeSpan}',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.onSurface.withValues(alpha: 0.8),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Text(
                          'Peak Confidence: ${(incident.peakConfidence * 100).toInt()}%',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.secondary,
                          ),
                        ),
                        if (incident.associatedGvpAddress != null) ...[
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              incident.associatedGvpAddress!,
                              style: TextStyle(
                                fontSize: 11,
                                color: AppTheme.onSurface.withValues(alpha: 0.7),
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // Action row
          Row(
            children: [
              if (hasComplaint) ...[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _openLinkedComplaint(context),
                    icon: const Icon(Icons.assignment_outlined, size: 14),
                    label: Text(
                      'Complaint ${incident.linkedComplaintId != null ? "#${incident.linkedComplaintId!.substring(0, 6)}..." : "Linked"}',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                      overflow: TextOverflow.ellipsis,
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                      foregroundColor: AppTheme.primary,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ),
              ] else ...[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _showReviewDialog(context, ref),
                    icon: const Icon(Icons.rate_review_outlined, size: 14),
                    label: const Text('Review Incident', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 8),
              IconButton(
                icon: const Icon(Icons.arrow_forward_ios_rounded, size: 14),
                tooltip: 'View Incident Timeline',
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => CctvIncidentDetailScreen(incident: incident),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
