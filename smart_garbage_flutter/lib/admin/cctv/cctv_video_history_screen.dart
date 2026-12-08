import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme.dart';
import 'cctv_guard.dart';
import 'cctv_upload_screen.dart';
import 'cctv_video_detail_screen.dart';
import 'models/cctv_models.dart';
import 'providers/cctv_provider.dart';
import 'widgets/cctv_filter_sheet.dart';
import 'widgets/cctv_video_card.dart';

class CctvVideoHistoryScreen extends ConsumerStatefulWidget {
  const CctvVideoHistoryScreen({super.key});

  @override
  ConsumerState<CctvVideoHistoryScreen> createState() => _CctvVideoHistoryScreenState();
}

class _CctvVideoHistoryScreenState extends ConsumerState<CctvVideoHistoryScreen> {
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
    final videos = cctvState.filteredVideos;
    final activeFilters = cctvState.filters;

    return AdminCctvGuard(
      child: Scaffold(
        backgroundColor: AppTheme.background,
        appBar: AppBar(
          backgroundColor: AppTheme.surface,
          title: const Text(
            'CCTV Video Archive',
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
              tooltip: 'Filter Archive',
              onPressed: () => CctvFilterSheet.show(context),
            ),
            IconButton(
              icon: const Icon(Icons.add_rounded, color: AppTheme.primary),
              tooltip: 'Upload Video',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const CctvUploadScreen()),
                );
              },
            ),
          ],
        ),
        body: Column(
          children: [
            // Search & Status Quick Filter Bar
            Container(
              color: AppTheme.surface,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Column(
                children: [
                  // Search TextField
                  TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Search filename, source, or GVP...',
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

                  // Status chips
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        FilterChip(
                          label: const Text('All'),
                          selected: activeFilters.status == null,
                          onSelected: (_) {
                            ref.read(cctvProvider.notifier).setStatusFilter(null);
                          },
                        ),
                        const SizedBox(width: 8),
                        ...CctvVideoStatus.values.map((status) {
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: FilterChip(
                              label: Text(status.label),
                              selected: activeFilters.status == status,
                              onSelected: (val) {
                                ref.read(cctvProvider.notifier).setStatusFilter(val ? status : null);
                              },
                            ),
                          );
                        }),
                      ],
                    ),
                  ),

                  // Clear filters badge if active
                  if (activeFilters.hasActiveFilters) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Text(
                          'Filters active',
                          style: TextStyle(fontSize: 12, color: AppTheme.primary, fontWeight: FontWeight.bold),
                        ),
                        const Spacer(),
                        InkWell(
                          onTap: () {
                            _searchController.clear();
                            ref.read(cctvProvider.notifier).clearAllFilters();
                          },
                          child: const Text(
                            'Clear All',
                            style: TextStyle(fontSize: 12, color: AppTheme.error, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            // Video List Body
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async {
                  await ref.read(cctvProvider.notifier).loadData();
                },
                child: videos.isEmpty
                    ? Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(32),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.video_collection_outlined,
                                size: 54,
                                color: AppTheme.onSurface.withValues(alpha: 0.4),
                              ),
                              const SizedBox(height: 16),
                              const Text(
                                'No Videos Found',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.onBackground,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                activeFilters.hasActiveFilters
                                    ? 'No videos match the active search or filters. Try clearing filters.'
                                    : 'Upload a recorded video to begin staging surveillance files, or enable preview mode.',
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
                                  child: const Text('Clear All Filters'),
                                )
                              else
                                ElevatedButton.icon(
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(builder: (_) => const CctvUploadScreen()),
                                    );
                                  },
                                  icon: const Icon(Icons.add_rounded),
                                  label: const Text('Upload Recorded Video'),
                                ),
                            ],
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: videos.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final video = videos[index];
                          return CctvVideoCard(
                            video: video,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => CctvVideoDetailScreen(video: video),
                                ),
                              );
                            },
                          );
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
