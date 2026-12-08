import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme.dart';
import '../../shared/components/app_card.dart';
import '../../shared/components/section_header.dart';
import 'cctv_guard.dart';
import 'cctv_upload_screen.dart';
import 'cctv_video_history_screen.dart';
import 'cctv_video_detail_screen.dart';
import 'cctv_detection_history_screen.dart';
import 'models/cctv_models.dart';
import 'providers/cctv_provider.dart';
import 'widgets/cctv_metric_card.dart';
import 'widgets/cctv_video_card.dart';
import 'widgets/cctv_detection_card.dart';

class CctvDashboardScreen extends ConsumerWidget {
  const CctvDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AdminCctvGuard(
      child: Scaffold(
        backgroundColor: AppTheme.background,
        appBar: AppBar(
          backgroundColor: AppTheme.surface,
          title: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'CCTV AI Surveillance',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.onBackground,
                ),
              ),
              Text(
                'Phase 1: Local Video Staging & Review',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.onSurface,
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.history_rounded, color: AppTheme.onBackground),
              tooltip: 'Video Archive',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const CctvVideoHistoryScreen()),
                );
              },
            ),
          ],
        ),
        body: const _CctvDashboardContent(),
      ),
    );
  }
}

class _CctvDashboardContent extends ConsumerWidget {
  const _CctvDashboardContent();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cctvState = ref.watch(cctvProvider);
    final stats = cctvState.summaryStats;
    final recentVideos = cctvState.activeVideos.take(3).toList();
    final recentDetections = cctvState.allDetections.take(3).toList();

    return RefreshIndicator(
      onRefresh: () async {
        await ref.read(cctvProvider.notifier).loadData();
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          // Phase 1 Scope & Architecture Disclaimer Card
          AppCard(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppTheme.secondary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.info_outline_rounded,
                    color: AppTheme.secondary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Phase 5 Incident-to-Complaint Hub',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.onBackground,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'AI video surveillance with smart incident grouping, deduplication, and traceable Admin complaint draft integration.',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppTheme.onSurface.withValues(alpha: 0.9),
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 8),
                      // Toggle Preview Mode
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            cctvState.isPreviewMode
                                ? 'Showing sample preview data'
                                : 'Showing actual staged data',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: cctvState.isPreviewMode ? AppTheme.secondary : AppTheme.onSurface,
                            ),
                          ),
                          Switch.adaptive(
                            value: cctvState.isPreviewMode,
                            activeThumbColor: AppTheme.secondary,
                            onChanged: (val) {
                              ref.read(cctvProvider.notifier).togglePreviewMode(val);
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Primary Quick Action: Upload Recorded Video
          ElevatedButton.icon(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const CctvUploadScreen()),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              elevation: 2,
            ),
            icon: const Icon(Icons.video_call_rounded, size: 22),
            label: const Text(
              'Upload Recorded Video',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 20),

          // Surveillance Metrics (The 7 Required Summary Metrics)
          const SectionHeader(
            title: 'Surveillance Metrics',
            subtitle: 'Phase 1 staged and processed video statistics',
          ),
          const SizedBox(height: 12),

          // Row 1: Total & Processed
          Row(
            children: [
              Expanded(
                child: CctvMetricCard(
                  title: 'Total Videos',
                  value: '${stats.totalVideos}',
                  subtitle: cctvState.isPreviewMode ? 'Includes preview' : 'Truthful staged',
                  icon: Icons.video_library_rounded,
                  color: AppTheme.secondary,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const CctvVideoHistoryScreen()),
                    );
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: CctvMetricCard(
                  title: 'Processed Videos',
                  value: '${stats.processedVideos}',
                  subtitle: 'Completed',
                  icon: Icons.task_alt_rounded,
                  color: AppTheme.success,
                  onTap: () {
                    ref.read(cctvProvider.notifier).clearAllFilters();
                    ref.read(cctvProvider.notifier).setStatusFilter(CctvVideoStatus.completed);
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const CctvVideoHistoryScreen()),
                    );
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Row 2: Detected Incidents & Failures
          Row(
            children: [
              Expanded(
                child: CctvMetricCard(
                  title: 'Detected Incidents',
                  value: '${stats.detectedIncidents}',
                  subtitle: 'Hotspot events',
                  icon: Icons.find_in_page_rounded,
                  color: const Color(0xFF8B5CF6),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const CctvDetectionHistoryScreen()),
                    );
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: CctvMetricCard(
                  title: 'Processing Failures',
                  value: '${stats.processingFailures}',
                  subtitle: 'Requires review',
                  icon: Icons.error_outline_rounded,
                  color: AppTheme.error,
                  onTap: () {
                    ref.read(cctvProvider.notifier).clearAllFilters();
                    ref.read(cctvProvider.notifier).setStatusFilter(CctvVideoStatus.failed);
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const CctvVideoHistoryScreen()),
                    );
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Row 3: Categories & Complaints
          Row(
            children: [
              Expanded(
                child: CctvMetricCard(
                  title: 'Garbage Accumulation',
                  value: '${stats.garbageAccumulation}',
                  subtitle: 'Pile detection',
                  icon: Icons.delete_sweep_rounded,
                  color: AppTheme.primary,
                  onTap: () {
                    ref.read(cctvProvider.notifier).clearAllFilters();
                    ref.read(cctvProvider.notifier).setCategoryFilter('garbageAccumulation');
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const CctvDetectionHistoryScreen()),
                    );
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: CctvMetricCard(
                  title: 'Potential Dumping',
                  value: '${stats.potentialDumpingActivity}',
                  subtitle: 'Activity flag',
                  icon: Icons.warning_amber_rounded,
                  color: const Color(0xFFD97706),
                  onTap: () {
                    ref.read(cctvProvider.notifier).clearAllFilters();
                    ref.read(cctvProvider.notifier).setCategoryFilter('dumpingActivity');
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const CctvDetectionHistoryScreen()),
                    );
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // 7th Metric: Complaints Generated
          CctvMetricCard(
            title: 'Complaints Generated',
            value: '${stats.complaintsGenerated}',
            subtitle: 'Linked to civic issues (Phase 1 preview)',
            icon: Icons.assignment_turned_in_rounded,
            color: const Color(0xFF0284C7),
          ),
          const SizedBox(height: 24),

          // Recent Videos Section
          SectionHeader(
            title: 'Recent Videos',
            subtitle: 'Staged and reviewed surveillance clips',
            trailing: TextButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const CctvVideoHistoryScreen()),
                );
              },
              child: const Text('View All', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            ),
          ),
          const SizedBox(height: 8),

          if (recentVideos.isEmpty)
            _buildEmptyState(
              icon: Icons.video_file_outlined,
              title: 'No Videos Staged Yet',
              message: 'Select a recorded CCTV video to validate metadata and stage it, or enable preview mode above.',
            )
          else
            ...recentVideos.map((video) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: CctvVideoCard(
                  video: video,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => CctvVideoDetailScreen(video: video),
                      ),
                    );
                  },
                ),
              );
            }),

          const SizedBox(height: 20),

          // Recent Detections Section
          SectionHeader(
            title: 'Recent Detections',
            subtitle: 'Identified civic cleanliness incidents',
            trailing: TextButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const CctvDetectionHistoryScreen()),
                );
              },
              child: const Text('Filter & View All', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            ),
          ),
          const SizedBox(height: 8),

          if (recentDetections.isEmpty)
            _buildEmptyState(
              icon: Icons.search_off_rounded,
              title: 'No Detections Found',
              message: 'Detections will appear when videos are analyzed in Phase 2 or sample preview is enabled.',
            )
          else
            ...recentDetections.map((detection) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: CctvDetectionCard(detection: detection),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String message,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.onSurface.withValues(alpha: 0.08)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 36, color: AppTheme.onSurface.withValues(alpha: 0.4)),
          const SizedBox(height: 10),
          Text(
            title,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: AppTheme.onBackground,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            message,
            style: TextStyle(
              fontSize: 12,
              color: AppTheme.onSurface.withValues(alpha: 0.7),
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
