import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme.dart';
import 'cctv_guard.dart';
import 'providers/cctv_provider.dart';
import 'widgets/cctv_detection_card.dart';
import 'widgets/cctv_incident_card.dart';
import 'widgets/cctv_filter_sheet.dart';

class CctvDetectionHistoryScreen extends ConsumerStatefulWidget {
  const CctvDetectionHistoryScreen({super.key});

  @override
  ConsumerState<CctvDetectionHistoryScreen> createState() => _CctvDetectionHistoryScreenState();
}

class _CctvDetectionHistoryScreenState extends ConsumerState<CctvDetectionHistoryScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _searchController.text = ref.read(cctvProvider).filters.searchQuery;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cctvState = ref.watch(cctvProvider);
    final detections = cctvState.filteredDetections;
    final activeFilters = cctvState.filters;

    return AdminCctvGuard(
      child: Scaffold(
        backgroundColor: AppTheme.background,
        appBar: AppBar(
          backgroundColor: AppTheme.surface,
          title: const Text(
            'Detection History',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          actions: [
            IconButton(
              icon: Stack(
                children: [
                  const Icon(Icons.filter_list_rounded, color: AppTheme.onBackground),
                  if (activeFilters.hasActiveFilters)
                    Positioned(
                      right: 0,
                      top: 0,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: AppTheme.primary,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              ),
              tooltip: 'Filter Detections',
              onPressed: () => CctvFilterSheet.show(context),
            ),
          ],
        ),
        body: Column(
          children: [
            // Search & Category Filter Bar
            Container(
              color: AppTheme.surface,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Column(
                children: [
                  TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Search category, camera, GVP or clip...',
                      prefixIcon: const Icon(Icons.search_rounded, size: 20, color: AppTheme.onSurface),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear_rounded, size: 18),
                              onPressed: () {
                                _searchController.clear();
                                ref.read(cctvProvider.notifier).setSearchQuery('');
                              },
                            )
                          : null,
                      filled: true,
                      fillColor: AppTheme.surfaceVariant,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    onChanged: (val) {
                      ref.read(cctvProvider.notifier).setSearchQuery(val);
                    },
                  ),
                  const SizedBox(height: 10),

                  // Category Filter Chips
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        FilterChip(
                          label: const Text('All Categories'),
                          selected: activeFilters.category == null,
                          onSelected: (_) {
                            ref.read(cctvProvider.notifier).setCategoryFilter(null);
                          },
                        ),
                        const SizedBox(width: 8),
                        FilterChip(
                          avatar: const Icon(Icons.delete_sweep_rounded, size: 16),
                          label: const Text('Garbage Accumulation'),
                          selected: activeFilters.category == 'garbageAccumulation',
                          onSelected: (val) {
                            ref.read(cctvProvider.notifier).setCategoryFilter(val ? 'garbageAccumulation' : null);
                          },
                        ),
                        const SizedBox(width: 8),
                        FilterChip(
                          avatar: const Icon(Icons.warning_amber_rounded, size: 16),
                          label: const Text('Potential Dumping'),
                          selected: activeFilters.category == 'dumpingActivity',
                          onSelected: (val) {
                            ref.read(cctvProvider.notifier).setCategoryFilter(val ? 'dumpingActivity' : null);
                          },
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 10),

                  // Segmented View Toggle: Grouped Incidents vs All Frames
                  Row(
                    children: [
                      Expanded(
                        child: SegmentedButton<bool>(
                          segments: [
                            ButtonSegment<bool>(
                              value: true,
                              label: Text('Grouped Incidents (${cctvState.filteredIncidents.length})', style: const TextStyle(fontSize: 12)),
                              icon: const Icon(Icons.auto_awesome_motion_rounded, size: 16),
                            ),
                            ButtonSegment<bool>(
                              value: false,
                              label: Text('All Frames (${detections.length})', style: const TextStyle(fontSize: 12)),
                              icon: const Icon(Icons.filter_none_rounded, size: 16),
                            ),
                          ],
                          selected: {cctvState.showGroupedView},
                          onSelectionChanged: (Set<bool> newSelection) {
                            ref.read(cctvProvider.notifier).toggleGroupedView(newSelection.first);
                          },
                          style: const ButtonStyle(
                            visualDensity: VisualDensity.compact,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                      ),
                    ],
                  ),

                  // Active Filter Indicator / Clear All
                  if (activeFilters.hasActiveFilters) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Text(
                          cctvState.showGroupedView
                              ? 'Showing ${cctvState.filteredIncidents.length} incident groups'
                              : 'Showing ${detections.length} matching detection${detections.length == 1 ? '' : 's'}',
                          style: const TextStyle(fontSize: 12, color: AppTheme.primary, fontWeight: FontWeight.bold),
                        ),
                        const Spacer(),
                        InkWell(
                          onTap: () {
                            _searchController.clear();
                            ref.read(cctvProvider.notifier).clearAllFilters();
                          },
                          child: const Text(
                            'Clear All Filters',
                            style: TextStyle(fontSize: 12, color: AppTheme.error, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            // Detection / Incident Cards List
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async {
                  await ref.read(cctvProvider.notifier).loadData();
                },
                child: (cctvState.showGroupedView
                        ? cctvState.filteredIncidents.isEmpty
                        : detections.isEmpty)
                    ? Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(32),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.find_in_page_outlined,
                                size: 54,
                                color: AppTheme.onSurface.withValues(alpha: 0.4),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                cctvState.showGroupedView ? 'No Incident Groups Found' : 'No Detections Found',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.onBackground,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                activeFilters.hasActiveFilters
                                    ? 'No records match current filter criteria. Try resetting filters or search query.'
                                    : 'Incidents will appear here once AI surveillance video analysis processes footage.',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: AppTheme.onSurface.withValues(alpha: 0.8),
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 20),
                              if (activeFilters.hasActiveFilters)
                                OutlinedButton(
                                  onPressed: () {
                                    _searchController.clear();
                                    ref.read(cctvProvider.notifier).clearAllFilters();
                                  },
                                  child: const Text('Reset All Filters'),
                                )
                              else if (!cctvState.isPreviewMode)
                                ElevatedButton.icon(
                                  onPressed: () {
                                    ref.read(cctvProvider.notifier).togglePreviewMode(true);
                                  },
                                  icon: const Icon(Icons.preview_rounded),
                                  label: const Text('Show Sample Preview Data'),
                                ),
                            ],
                          ),
                        ),
                      )
                    : (cctvState.showGroupedView
                        ? ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: cctvState.filteredIncidents.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              final incident = cctvState.filteredIncidents[index];
                              return CctvIncidentCard(incident: incident);
                            },
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: detections.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              final detection = detections[index];
                              return CctvDetectionCard(detection: detection);
                            },
                          )),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
