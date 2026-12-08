import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme.dart';
import '../../../shared/components/app_card.dart';
import '../models/cctv_models.dart';
import '../providers/cctv_provider.dart';

class CctvDetectionCard extends ConsumerWidget {
  final CctvDetectionItem detection;
  final VoidCallback? onTap;

  const CctvDetectionCard({
    super.key,
    required this.detection,
    this.onTap,
  });

  void _showReviewDialog(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(
              detection.category == DetectionCategory.garbageAccumulation
                  ? Icons.delete_sweep_rounded
                  : Icons.warning_amber_rounded,
              color: AppTheme.primary,
            ),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'Detection Review',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Camera: ${detection.cameraSourceName}', style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text('Clip: ${detection.videoFileName} @ ${detection.videoTimestamp}'),
            const SizedBox(height: 4),
            Text('Category: ${detection.category.label}'),
            if (detection.confidencePlaceholder != null) ...[
              const SizedBox(height: 4),
              Text('Model Confidence: ${(detection.confidencePlaceholder! * 100).toInt()}%'),
            ],
            if (detection.associatedGvpAddress != null) ...[
              const SizedBox(height: 4),
              Text('GVP: ${detection.associatedGvpAddress}'),
            ],
            const SizedBox(height: 8),
            Text(
              'Complaint Status: ${detection.complaintStatus.label}${detection.linkedComplaintId != null ? ' (#${detection.linkedComplaintId})' : ''}',
              style: const TextStyle(fontWeight: FontWeight.w600, color: AppTheme.secondary),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
          if (detection.linkedComplaintId != null)
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Linked Complaint: ${detection.linkedComplaintId}')),
                );
              },
              icon: const Icon(Icons.assignment_outlined, size: 14),
              label: const Text('Complaint Details'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.white,
              ),
            ),
          if (!detection.isPreviewData &&
              detection.complaintStatus != ComplaintLinkStatus.linked &&
              detection.complaintStatus != ComplaintLinkStatus.resolved) ...[
            OutlinedButton(
              onPressed: () async {
                Navigator.pop(ctx);
                try {
                  await ref.read(cctvProvider.notifier).reviewDetection(
                        detection.id,
                        reviewStatus: 'REJECTED',
                      );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Detection marked as rejected/dismissed.')),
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
                  await ref.read(cctvProvider.notifier).reviewDetection(
                        detection.id,
                        reviewStatus: 'APPROVED',
                        createComplaint: true,
                      );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Detection approved & civic complaint created/linked.'),
                        backgroundColor: AppTheme.primary,
                      ),
                    );
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Failed: $e'), backgroundColor: AppTheme.error),
                    );
                  }
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primary, foregroundColor: Colors.white),
              child: const Text('Approve & Link'),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isGarbage = detection.category == DetectionCategory.garbageAccumulation;
    final catColor = isGarbage ? const Color(0xFF0F766E) : const Color(0xFFD97706);

    return AppCard(
      onTap: onTap ?? () => _showReviewDialog(context, ref),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Frame snapshot placeholder
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: AppTheme.surfaceVariant,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppTheme.onSurface.withValues(alpha: 0.1),
                    width: 1,
                  ),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Icon(
                      isGarbage ? Icons.auto_delete_outlined : Icons.person_search_outlined,
                      color: catColor.withValues(alpha: 0.7),
                      size: 28,
                    ),
                    Positioned(
                      bottom: 4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          detection.videoTimestamp,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: catColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(detection.category.icon, size: 13, color: catColor),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    detection.category.label,
                                    style: TextStyle(
                                      color: catColor,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (detection.isPreviewData) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppTheme.secondary.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text(
                              'PREVIEW',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.secondary,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      detection.cameraSourceName,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.onBackground,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Source File: ${detection.videoFileName}',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppTheme.onSurface.withValues(alpha: 0.8),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Divider(height: 1, color: AppTheme.onSurface.withValues(alpha: 0.08)),
          const SizedBox(height: 8),

          // Metadata Row: Confidence, GVP tag, Complaint status
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              // Confidence indicator
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceVariant,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: AppTheme.onSurface.withValues(alpha: 0.15),
                    width: 0.8,
                  ),
                ),
                child: Text(
                  detection.confidencePlaceholder != null
                      ? 'Conf: ${(detection.confidencePlaceholder! * 100).toInt()}%${detection.isPreviewData ? ' (Preview)' : ''}'
                      : 'AI Score: Pending',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.onBackground,
                  ),
                ),
              ),

              // GVP tag if available
              if (detection.associatedGvpAddress != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.location_on, size: 10, color: AppTheme.primary),
                      const SizedBox(width: 3),
                      Text(
                        detection.associatedGvpAddress!,
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.primary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),

              // Complaint Link Status
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: detection.complaintStatus == ComplaintLinkStatus.linked
                      ? AppTheme.success.withValues(alpha: 0.1)
                      : AppTheme.onSurface.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  'Complaint: ${detection.complaintStatus.label}${detection.linkedComplaintId != null ? ' (#${detection.linkedComplaintId})' : ''}',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: detection.complaintStatus == ComplaintLinkStatus.linked
                        ? AppTheme.success
                        : AppTheme.onSurface,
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
