import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/theme.dart';
import '../../shared/components/app_card.dart';
import '../../shared/components/section_header.dart';
import 'cctv_guard.dart';
import 'models/cctv_models.dart';
import 'providers/cctv_provider.dart';
import 'widgets/cctv_detection_card.dart';
import 'widgets/cctv_status_badge.dart';

class CctvVideoDetailScreen extends ConsumerWidget {
  final CctvVideoItem video;

  const CctvVideoDetailScreen({
    super.key,
    required this.video,
  });

  void _showRetryNotice(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Sample Preview Notice', style: TextStyle(fontWeight: FontWeight.bold)),
        content: const Text(
          'This is a sample preview scenario item. Live AI processing applies to real uploaded CCTV videos.',
          style: TextStyle(fontSize: 13, height: 1.4, color: AppTheme.onSurface),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
            ),
            child: const Text('Understood'),
          ),
        ],
      ),
    );
  }

  Future<void> _triggerAnalysisAction(BuildContext context, WidgetRef ref) async {
    if (video.isPreviewData) {
      _showRetryNotice(context, ref);
      return;
    }
    try {
      await ref.read(cctvProvider.notifier).triggerAnalysis(video.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Analysis job queued for background AI worker.'),
            backgroundColor: AppTheme.primary,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to trigger analysis: $e'),
            backgroundColor: AppTheme.error,
          ),
        );
      }
    }
  }

  void _confirmDelete(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Remove Video', style: TextStyle(fontWeight: FontWeight.bold)),
        content: Text('Remove "${video.fileName}" from CCTV storage?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                if (video.isPreviewData) {
                  ref.read(cctvProvider.notifier).removeVideo(video.id);
                } else {
                  await ref.read(cctvProvider.notifier).deleteVideo(video.id);
                }
                if (context.mounted) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Video removed successfully.')),
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Failed to delete: $e'), backgroundColor: AppTheme.error),
                  );
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.error,
              foregroundColor: Colors.white,
            ),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dateFormat = DateFormat('dd MMM yyyy, hh:mm a');

    return AdminCctvGuard(
      child: Scaffold(
        backgroundColor: AppTheme.background,
        appBar: AppBar(
          backgroundColor: AppTheme.surface,
          title: const Text(
            'Video Details',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          actions: [
            if (!video.isPreviewData)
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded, color: AppTheme.error),
                tooltip: 'Remove Video',
                onPressed: () => _confirmDelete(context, ref),
              ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Video Header Card
            AppCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppTheme.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.videocam_rounded,
                          size: 32,
                          color: AppTheme.primary,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              video.fileName,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.onBackground,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              video.cameraSourceName,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppTheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 8),
                            CctvStatusBadge(status: video.status),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (video.isPreviewData) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppTheme.secondary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.info_outline, size: 14, color: AppTheme.secondary),
                          SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Sample preview item for evaluation. Not an uploaded file.',
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.secondary),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Error Details Card (if failed)
            if (video.status == CctvVideoStatus.failed) ...[
              AppCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.error_outline_rounded, color: AppTheme.error, size: 20),
                        SizedBox(width: 8),
                        Text(
                          'Processing Failure Details',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.error,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      video.errorMessage ?? 'An error occurred during video processing.',
                      style: const TextStyle(fontSize: 13, color: AppTheme.onBackground),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: () => _triggerAnalysisAction(context, ref),
                      icon: const Icon(Icons.refresh_rounded, size: 16),
                      label: const Text('Retry AI Analysis'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Video Metadata Card
            const SectionHeader(
              title: 'File & Staging Metadata',
              subtitle: 'Storage and source verification',
            ),
            const SizedBox(height: 10),

            AppCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _buildMetadataRow('File Size', video.formattedFileSize, Icons.storage_rounded),
                  _buildDivider(),
                  _buildMetadataRow('Recorded At', dateFormat.format(video.recordedAt), Icons.access_time_rounded),
                  _buildDivider(),
                  _buildMetadataRow('Staged At', dateFormat.format(video.uploadedAt), Icons.upload_file_rounded),
                  _buildDivider(),
                  _buildMetadataRow(
                    'Associated GVP',
                    video.associatedGvpAddress ?? 'Unassigned (General surveillance)',
                    Icons.location_on_outlined,
                  ),
                  if (video.description != null) ...[
                    _buildDivider(),
                    _buildMetadataRow('Description', video.description!, Icons.description_outlined),
                  ],
                  _buildDivider(),
                  _buildMetadataRow('Local Path', video.filePath, Icons.folder_outlined),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Video Detection Results
            SectionHeader(
              title: 'Detection Results (${video.detections.length})',
              subtitle: 'Identified incidents linked to this video file',
            ),
            const SizedBox(height: 10),

            if (video.detections.isEmpty)
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.onSurface.withValues(alpha: 0.08)),
                ),
                child: const Column(
                  children: [
                    Icon(Icons.checklist_rounded, size: 36, color: AppTheme.onSurface),
                    SizedBox(height: 10),
                    Text(
                      'No Detections Logged',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Video is staged. Automated frame analysis & detections will run via Phase 2 AI workers.',
                      style: TextStyle(fontSize: 12, color: AppTheme.onSurface),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              )
            else
              ...video.detections.map((d) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: CctvDetectionCard(detection: d),
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _buildMetadataRow(String label, String value, IconData icon) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppTheme.onSurface),
        const SizedBox(width: 10),
        SizedBox(
          width: 110,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppTheme.onSurface,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: AppTheme.onBackground,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDivider() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Divider(height: 1, color: AppTheme.onSurface.withValues(alpha: 0.08)),
    );
  }
}
