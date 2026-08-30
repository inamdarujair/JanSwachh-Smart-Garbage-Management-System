import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../shared/components/app_card.dart';
import '../../shared/components/section_header.dart';
import '../../shared/components/status_badge.dart';
import '../../shared/models/gvp_model.dart';
import '../../shared/providers/gvp_provider.dart';
import '../../core/theme.dart';
import '../../core/map/sgms_map_config.dart';
import '../../core/map/jan_swachh_gvp_marker.dart';
import 'gvp_work_details_screen.dart';
import '../assignments/release_assignment_modal.dart';

class WorkerGVPScreen extends ConsumerWidget {
  const WorkerGVPScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gvpState = ref.watch(gvpListProvider);

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text(
          'My GVP Assignments',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: AppTheme.onBackground),
        ),
        backgroundColor: AppTheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 1,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: AppTheme.onBackground),
            tooltip: 'Refresh GVPs',
            onPressed: () => ref.read(gvpListProvider.notifier).fetchGVPs(),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: gvpState.when(
        data: (gvps) {
          if (gvps.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.location_off_rounded, size: 54, color: AppTheme.onSurface.withValues(alpha: 0.3)),
                  const SizedBox(height: 16),
                  Text(
                    'No GVPs assigned to you yet.',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: AppTheme.onSurface.withValues(alpha: 0.7)),
                  ),
                ],
              ),
            );
          }

          // Calculate overall GVP progress across all assigned GVPs
          int totalComplaintsAll = 0;
          int resolvedComplaintsAll = 0;
          for (var g in gvps) {
            final wp = g.workProgress;
            if (wp != null) {
              totalComplaintsAll += wp.total;
              resolvedComplaintsAll += wp.resolved;
            } else {
              totalComplaintsAll += g.complaintCount;
            }
          }
          final overallPct = totalComplaintsAll > 0 ? ((resolvedComplaintsAll / totalComplaintsAll) * 100).round() : 0;

          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 100), // Bottom padding for floating nav
            itemCount: gvps.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Enhanced Overall GVP Progress Card
                    AppCard(
                      padding: const EdgeInsets.all(20),
                      color: AppTheme.secondary,
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: const Icon(
                                  Icons.location_on_rounded,
                                  color: Colors.white,
                                  size: 26,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${gvps.length} GVP(s) Assigned',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 17,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '$resolvedComplaintsAll of $totalComplaintsAll total complaints resolved',
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                '$overallPct%',
                                style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: (overallPct / 100.0).clamp(0.0, 1.0),
                              minHeight: 6,
                              backgroundColor: Colors.white24,
                              valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    const SectionHeader(
                      title: 'Assigned GVP Hotspots & Work Progress',
                      subtitle: 'Tap any GVP to view details, citizen contact & complaint breakdown',
                    ),
                    const SizedBox(height: 14),
                  ],
                );
              }

              final gvp = gvps[index - 1];
              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: _WorkerGVPCard(
                  gvp: gvp,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (ctx) => GVPWorkDetailsScreen(gvp: gvp)),
                    ).then((_) => ref.read(gvpListProvider.notifier).fetchGVPs());
                  },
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
              Text(err.toString()),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => ref.read(gvpListProvider.notifier).fetchGVPs(),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WorkerGVPCard extends StatelessWidget {
  final GVPModel gvp;
  final VoidCallback onTap;

  const _WorkerGVPCard({required this.gvp, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final lat = gvp.location.latitude;
    final lng = gvp.location.longitude;
    final isValidLocation = lat.isFinite && lng.isFinite && lat >= -90 && lat <= 90 && lng >= -180 && lng <= 180 && !(lat == 0.0 && lng == 0.0);

    final wp = gvp.workProgress;
    final total = wp?.total ?? gvp.complaintCount;
    final resolved = wp?.resolved ?? 0;
    final pending = wp?.pending ?? 0;
    final inProgress = wp?.inProgress ?? 0;
    final percentage = wp?.percentage ?? (total > 0 ? ((resolved / total) * 100).round() : 0);

    return AppCard(
      padding: const EdgeInsets.all(0),
      onTap: onTap,
      child: Column(
        children: [
          // Mini map
          SizedBox(
            height: 140,
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
              child: isValidLocation
                  ? FlutterMap(
                      options: MapOptions(
                        initialCenter: LatLng(lat, lng),
                        initialZoom: 16,
                        interactionOptions: const InteractionOptions(
                          flags: InteractiveFlag.none,
                        ),
                      ),
                      children: [
                        TileLayer(
                          urlTemplate: SgmsMapConfig.osmTileUrl,
                          userAgentPackageName: SgmsMapConfig.userAgentPackageName,
                        ),
                        MarkerLayer(
                          markers: [
                            JanSwachhGvpMarker.buildMarker(
                              point: LatLng(lat, lng),
                            ),
                          ],
                        ),
                      ],
                    )
                  : Container(
                      color: AppTheme.surfaceVariant,
                      child: const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.location_off_rounded, color: AppTheme.onSurface, size: 32),
                            SizedBox(height: 8),
                            Text('Invalid Coordinates', style: TextStyle(color: AppTheme.onSurface)),
                          ],
                        ),
                      ),
                    ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        gvp.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    StatusBadge(
                      text: gvp.severity,
                      type: _severityType(gvp.severity),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // WORK PROGRESS DISPLAY
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Work Progress: $percentage%',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.primary),
                    ),
                    Row(
                      children: [
                        const Icon(Icons.check_circle_outline, size: 14, color: AppTheme.success),
                        const SizedBox(width: 2),
                        Text('$resolved/$total Resolved', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 6),

                // Visual Progress Bar
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: (percentage / 100.0).clamp(0.0, 1.0),
                    minHeight: 8,
                    backgroundColor: AppTheme.surfaceVariant,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      percentage >= 80 ? AppTheme.primary : (percentage >= 50 ? AppTheme.warning : AppTheme.error),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Status Chips
                Row(
                  children: [
                    _chipBadge('✓ $resolved Resolved', AppTheme.primary),
                    const SizedBox(width: 6),
                    _chipBadge('🔄 $inProgress In Progress', AppTheme.warning),
                    const SizedBox(width: 6),
                    _chipBadge('⚠ $pending Pending', AppTheme.error),
                  ],
                ),
                const SizedBox(height: 12),

                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: onTap,
                        icon: const Icon(Icons.info_outline_rounded, size: 14),
                        label: const Text('Details', style: TextStyle(fontSize: 11)),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          ReleaseAssignmentModal.show(
                            context,
                            taskId: gvp.id,
                            taskType: 'GVP',
                            title: gvp.title,
                          );
                        },
                        icon: const Icon(Icons.assignment_return_rounded, size: 14, color: AppTheme.error),
                        label: const Text(
                          'Release',
                          style: TextStyle(color: AppTheme.error, fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: AppTheme.error),
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton.icon(
                        onPressed: onTap,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        icon: const Icon(Icons.cleaning_services_rounded, size: 14),
                        label: const Text(
                          'Clean & Upload',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _chipBadge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: color),
      ),
    );
  }

  BadgeType _severityType(String severity) {
    switch (severity) {
      case 'Critical':
        return BadgeType.error;
      case 'High':
        return BadgeType.warning;
      case 'Medium':
        return BadgeType.info;
      default:
        return BadgeType.neutral;
    }
  }
}
