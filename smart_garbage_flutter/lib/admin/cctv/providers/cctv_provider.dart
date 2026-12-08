import 'dart:async';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/auth_provider.dart';
import '../models/cctv_models.dart';
import '../services/cctv_api.dart';

class CctvFilterState {
  final String? category; // 'garbageAccumulation', 'dumpingActivity', or null
  final CctvVideoStatus? status; // Video status filter
  final String? sourceName; // Camera source name filter
  final ComplaintLinkStatus? complaintStatus;
  final DateTime? dateFrom;
  final DateTime? dateTo;
  final String searchQuery;

  const CctvFilterState({
    this.category,
    this.status,
    this.sourceName,
    this.complaintStatus,
    this.dateFrom,
    this.dateTo,
    this.searchQuery = '',
  });

  CctvFilterState copyWith({
    String? category,
    bool clearCategory = false,
    CctvVideoStatus? status,
    bool clearStatus = false,
    String? sourceName,
    bool clearSource = false,
    ComplaintLinkStatus? complaintStatus,
    bool clearComplaintStatus = false,
    DateTime? dateFrom,
    DateTime? dateTo,
    bool clearDates = false,
    String? searchQuery,
  }) {
    return CctvFilterState(
      category: clearCategory ? null : (category ?? this.category),
      status: clearStatus ? null : (status ?? this.status),
      sourceName: clearSource ? null : (sourceName ?? this.sourceName),
      complaintStatus: clearComplaintStatus ? null : (complaintStatus ?? this.complaintStatus),
      dateFrom: clearDates ? null : (dateFrom ?? this.dateFrom),
      dateTo: clearDates ? null : (dateTo ?? this.dateTo),
      searchQuery: searchQuery ?? this.searchQuery,
    );
  }

  bool get hasActiveFilters =>
      category != null ||
      status != null ||
      sourceName != null ||
      complaintStatus != null ||
      dateFrom != null ||
      dateTo != null ||
      searchQuery.trim().isNotEmpty;
}

class CctvState {
  final List<CctvVideoItem> stagedVideos;
  final List<CctvDetectionItem> realDetections;
  final List<CctvIncidentItem> groupedIncidents;
  final CctvSummaryStats? serverStats;
  final bool isPreviewMode;
  final bool isLoading;
  final bool showGroupedView;
  final String? errorMessage;
  final CctvFilterState filters;

  const CctvState({
    this.stagedVideos = const [],
    this.realDetections = const [],
    this.groupedIncidents = const [],
    this.serverStats,
    this.isPreviewMode = false,
    this.isLoading = false,
    this.showGroupedView = true,
    this.errorMessage,
    this.filters = const CctvFilterState(),
  });

  CctvState copyWith({
    List<CctvVideoItem>? stagedVideos,
    List<CctvDetectionItem>? realDetections,
    List<CctvIncidentItem>? groupedIncidents,
    CctvSummaryStats? serverStats,
    bool? isPreviewMode,
    bool? isLoading,
    bool? showGroupedView,
    String? errorMessage,
    bool clearError = false,
    CctvFilterState? filters,
  }) {
    return CctvState(
      stagedVideos: stagedVideos ?? this.stagedVideos,
      realDetections: realDetections ?? this.realDetections,
      groupedIncidents: groupedIncidents ?? this.groupedIncidents,
      serverStats: serverStats ?? this.serverStats,
      isPreviewMode: isPreviewMode ?? this.isPreviewMode,
      isLoading: isLoading ?? this.isLoading,
      showGroupedView: showGroupedView ?? this.showGroupedView,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      filters: filters ?? this.filters,
    );
  }

  /// Explicitly labeled preview dataset for UI verification when no local video has been uploaded yet.
  static List<CctvVideoItem> get samplePreviewDataset {
    final now = DateTime.now();
    return [
      CctvVideoItem(
        id: 'preview-vid-001',
        fileName: 'thane_station_west_cam01_1009.mp4',
        filePath: '/mock/storage/thane_station_west_cam01.mp4',
        fileSizeBytes: 18450000,
        cameraSourceName: 'Thane Station West — Gate 2',
        description: 'Morning corridor surveillance footage near central bin depot',
        associatedGvpId: 'GVP-TH-012',
        associatedGvpAddress: 'Station Road Market, Thane West',
        recordedAt: now.subtract(const Duration(hours: 3)),
        uploadedAt: now.subtract(const Duration(hours: 2)),
        status: CctvVideoStatus.completed,
        isPreviewData: true,
        detections: [
          CctvDetectionItem(
            id: 'preview-det-001',
            videoId: 'preview-vid-001',
            videoFileName: 'thane_station_west_cam01_1009.mp4',
            cameraSourceName: 'Thane Station West — Gate 2',
            category: DetectionCategory.garbageAccumulation,
            videoTimestamp: '01:14',
            confidencePlaceholder: 0.92,
            associatedGvpId: 'GVP-TH-012',
            associatedGvpAddress: 'Station Road Market, Thane West',
            complaintStatus: ComplaintLinkStatus.draft,
            detectedAt: now.subtract(const Duration(hours: 2, minutes: 40)),
            isPreviewData: true,
          ),
          CctvDetectionItem(
            id: 'preview-det-002',
            videoId: 'preview-vid-001',
            videoFileName: 'thane_station_west_cam01_1009.mp4',
            cameraSourceName: 'Thane Station West — Gate 2',
            category: DetectionCategory.dumpingActivity,
            videoTimestamp: '02:45',
            confidencePlaceholder: 0.86,
            associatedGvpId: 'GVP-TH-012',
            associatedGvpAddress: 'Station Road Market, Thane West',
            complaintStatus: ComplaintLinkStatus.notGenerated,
            detectedAt: now.subtract(const Duration(hours: 2, minutes: 20)),
            isPreviewData: true,
          ),
        ],
      ),
      CctvVideoItem(
        id: 'preview-vid-002',
        fileName: 'naupada_market_corner_cam04.mp4',
        filePath: '/mock/storage/naupada_market_corner_cam04.mp4',
        fileSizeBytes: 34100000,
        cameraSourceName: 'Naupada Market Junction',
        description: 'Overnight perimeter monitoring',
        associatedGvpId: 'GVP-NP-008',
        associatedGvpAddress: 'Gokhale Road Corner, Naupada',
        recordedAt: now.subtract(const Duration(hours: 8)),
        uploadedAt: now.subtract(const Duration(hours: 7)),
        status: CctvVideoStatus.completed,
        isPreviewData: true,
        detections: [
          CctvDetectionItem(
            id: 'preview-det-003',
            videoId: 'preview-vid-002',
            videoFileName: 'naupada_market_corner_cam04.mp4',
            cameraSourceName: 'Naupada Market Junction',
            category: DetectionCategory.dumpingActivity,
            videoTimestamp: '03:10',
            confidencePlaceholder: 0.79,
            associatedGvpId: 'GVP-NP-008',
            associatedGvpAddress: 'Gokhale Road Corner, Naupada',
            complaintStatus: ComplaintLinkStatus.linked,
            linkedComplaintId: 'CMP-2026-081',
            detectedAt: now.subtract(const Duration(hours: 7, minutes: 30)),
            isPreviewData: true,
          ),
        ],
      ),
      CctvVideoItem(
        id: 'preview-vid-003',
        fileName: 'ghodbunder_rd_flyover_cam02.mp4',
        filePath: '/mock/storage/ghodbunder_rd_flyover_cam02.mp4',
        fileSizeBytes: 12500000,
        cameraSourceName: 'Ghodbunder Flyover Depot',
        description: 'Service road waste collection point',
        associatedGvpId: 'GVP-GB-021',
        associatedGvpAddress: 'Under Flyover Pillar 14, Ghodbunder',
        recordedAt: now.subtract(const Duration(hours: 12)),
        uploadedAt: now.subtract(const Duration(hours: 11)),
        status: CctvVideoStatus.failed,
        errorMessage: 'Sample processing timeout during frame decoding (Preview Scenario).',
        isPreviewData: true,
        detections: [],
      ),
    ];
  }

  /// Active list of videos (staged + preview if enabled)
  List<CctvVideoItem> get activeVideos {
    if (isPreviewMode) {
      return samplePreviewDataset;
    }
    return stagedVideos;
  }

  /// Truthful summary stats derived strictly from active videos & server stats
  CctvSummaryStats get summaryStats {
    if (isPreviewMode) {
      final vids = samplePreviewDataset;
      int total = vids.length;
      int processed = vids.where((v) => v.status == CctvVideoStatus.completed).length;
      int failures = vids.where((v) => v.status == CctvVideoStatus.failed).length;
      int totalDetections = 0;
      int garbageAcc = 0;
      int dumpingAct = 0;
      int complaintsGen = 0;

      for (final v in vids) {
        for (final d in v.detections) {
          totalDetections++;
          if (d.category == DetectionCategory.garbageAccumulation) {
            garbageAcc++;
          } else if (d.category == DetectionCategory.dumpingActivity) {
            dumpingAct++;
          }
          if (d.complaintStatus == ComplaintLinkStatus.linked ||
              d.complaintStatus == ComplaintLinkStatus.resolved) {
            complaintsGen++;
          }
        }
      }

      return CctvSummaryStats(
        totalVideos: total,
        processedVideos: processed,
        detectedIncidents: totalDetections,
        garbageAccumulation: garbageAcc,
        potentialDumpingActivity: dumpingAct,
        complaintsGenerated: complaintsGen,
        processingFailures: failures,
      );
    }

    if (serverStats != null) {
      return serverStats!;
    }

    final vids = stagedVideos;
    int total = vids.length;
    int processed = vids.where((v) => v.status == CctvVideoStatus.completed).length;
    int failures = vids.where((v) => v.status == CctvVideoStatus.failed).length;

    final dets = allDetections;
    int totalDetections = dets.length;
    int garbageAcc = dets.where((d) => d.category == DetectionCategory.garbageAccumulation).length;
    int dumpingAct = dets.where((d) => d.category == DetectionCategory.dumpingActivity).length;
    int complaintsGen = dets.where((d) =>
        d.complaintStatus == ComplaintLinkStatus.linked ||
        d.complaintStatus == ComplaintLinkStatus.resolved).length;

    return CctvSummaryStats(
      totalVideos: total,
      processedVideos: processed,
      detectedIncidents: totalDetections,
      garbageAccumulation: garbageAcc,
      potentialDumpingActivity: dumpingAct,
      complaintsGenerated: complaintsGen,
      processingFailures: failures,
    );
  }

  /// Flattened detections from active mode
  List<CctvDetectionItem> get allDetections {
    if (isPreviewMode) {
      final list = <CctvDetectionItem>[];
      for (final v in samplePreviewDataset) {
        list.addAll(v.detections);
      }
      list.sort((a, b) => b.detectedAt.compareTo(a.detectedAt));
      return list;
    }

    // Merge any detections populated on videos with standalone real detections
    final map = <String, CctvDetectionItem>{};
    for (final d in realDetections) {
      map[d.id] = d;
    }
    for (final v in stagedVideos) {
      for (final d in v.detections) {
        map[d.id] = d;
      }
    }
    final list = map.values.toList();
    list.sort((a, b) => b.detectedAt.compareTo(a.detectedAt));
    return list;
  }

  /// Filtered detections matching active criteria
  List<CctvDetectionItem> get filteredDetections {
    return allDetections.where((det) {
      if (filters.category != null) {
        final catKey = det.category == DetectionCategory.garbageAccumulation
            ? 'garbageAccumulation'
            : 'dumpingActivity';
        if (catKey != filters.category) return false;
      }
      if (filters.sourceName != null &&
          !det.cameraSourceName.toLowerCase().contains(filters.sourceName!.toLowerCase())) {
        return false;
      }
      if (filters.complaintStatus != null && det.complaintStatus != filters.complaintStatus) {
        return false;
      }
      if (filters.dateFrom != null && det.detectedAt.isBefore(filters.dateFrom!)) {
        return false;
      }
      if (filters.dateTo != null &&
          det.detectedAt.isAfter(filters.dateTo!.add(const Duration(days: 1)))) {
        return false;
      }
      if (filters.searchQuery.trim().isNotEmpty) {
        final q = filters.searchQuery.toLowerCase().trim();
        final matchesSource = det.cameraSourceName.toLowerCase().contains(q);
        final matchesFile = det.videoFileName.toLowerCase().contains(q);
        final matchesGvp = (det.associatedGvpAddress ?? '').toLowerCase().contains(q) ||
            (det.associatedGvpId ?? '').toLowerCase().contains(q);
        final matchesCat = det.category.label.toLowerCase().contains(q);
        if (!matchesSource && !matchesFile && !matchesGvp && !matchesCat) return false;
      }
      return true;
    }).toList();
  }

  /// Filtered videos matching active criteria
  List<CctvVideoItem> get filteredVideos {
    return activeVideos.where((v) {
      if (filters.status != null && v.status != filters.status) return false;
      if (filters.searchQuery.trim().isNotEmpty) {
        final q = filters.searchQuery.toLowerCase().trim();
        final matchFile = v.fileName.toLowerCase().contains(q);
        final matchSource = v.cameraSourceName.toLowerCase().contains(q);
        final matchDesc = (v.description ?? '').toLowerCase().contains(q);
        final matchGvp = (v.associatedGvpAddress ?? '').toLowerCase().contains(q);
        if (!matchFile && !matchSource && !matchDesc && !matchGvp) return false;
      }
      if (filters.dateFrom != null && v.recordedAt.isBefore(filters.dateFrom!)) {
        return false;
      }
      if (filters.dateTo != null &&
          v.recordedAt.isAfter(filters.dateTo!.add(const Duration(days: 1)))) {
        return false;
      }
      return true;
    }).toList();
  }

  /// Filtered incidents matching active criteria
  List<CctvIncidentItem> get filteredIncidents {
    return groupedIncidents.where((inc) {
      if (filters.category != null) {
        final catKey = inc.category == DetectionCategory.garbageAccumulation
            ? 'garbageAccumulation'
            : 'dumpingActivity';
        if (catKey != filters.category) return false;
      }
      if (filters.sourceName != null &&
          !inc.cameraSourceName.toLowerCase().contains(filters.sourceName!.toLowerCase())) {
        return false;
      }
      if (filters.dateFrom != null && inc.createdAt.isBefore(filters.dateFrom!)) {
        return false;
      }
      if (filters.dateTo != null &&
          inc.createdAt.isAfter(filters.dateTo!.add(const Duration(days: 1)))) {
        return false;
      }
      if (filters.searchQuery.trim().isNotEmpty) {
        final q = filters.searchQuery.toLowerCase().trim();
        final matchGroup = inc.groupId.toLowerCase().contains(q);
        final matchSource = inc.cameraSourceName.toLowerCase().contains(q);
        final matchCat = inc.category.label.toLowerCase().contains(q);
        final matchGvp = (inc.associatedGvpAddress ?? '').toLowerCase().contains(q);
        if (!matchGroup && !matchSource && !matchCat && !matchGvp) return false;
      }
      return true;
    }).toList();
  }
}

class CctvNotifier extends StateNotifier<CctvState> {
  final CctvApi _api;
  final Ref _ref;
  Timer? _pollingTimer;

  CctvNotifier(this._api, this._ref) : super(const CctvState()) {
    if (!Platform.environment.containsKey('FLUTTER_TEST')) {
      loadData();
    }
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    super.dispose();
  }

  Future<void> loadData() async {
    final authState = _ref.read(authProvider);
    if (!authState.isAuthenticated || authState.user?.role != 'admin') {
      return;
    }

    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final videosFuture = _api.fetchVideos();
      final detectionsFuture = _api.fetchDetections();
      final incidentsFuture = _api.fetchIncidents();
      final statsFuture = _api.fetchStats();

      final results = await Future.wait([videosFuture, detectionsFuture, incidentsFuture, statsFuture]);

      final videos = results[0] as List<CctvVideoItem>;
      final detections = results[1] as List<CctvDetectionItem>;
      final incidents = results[2] as List<CctvIncidentItem>;
      final stats = results[3] as CctvSummaryStats;

      state = state.copyWith(
        stagedVideos: videos,
        realDetections: detections,
        groupedIncidents: incidents,
        serverStats: stats,
        isLoading: false,
      );

      // Check if any video is queued or processing; start polling if needed
      final hasActiveJobs = videos.any((v) =>
          v.status == CctvVideoStatus.queued || v.status == CctvVideoStatus.processing);
      if (hasActiveJobs) {
        _startPolling();
      } else {
        _pollingTimer?.cancel();
      }
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString(),
      );
    }
  }

  void _startPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(const Duration(seconds: 4), (timer) async {
      final authState = _ref.read(authProvider);
      if (!authState.isAuthenticated) {
        timer.cancel();
        return;
      }

      try {
        final videos = await _api.fetchVideos();
        final detections = await _api.fetchDetections();
        final stats = await _api.fetchStats();

        state = state.copyWith(
          stagedVideos: videos,
          realDetections: detections,
          serverStats: stats,
        );

        final stillActive = videos.any((v) =>
            v.status == CctvVideoStatus.queued || v.status == CctvVideoStatus.processing);
        if (!stillActive) {
          timer.cancel();
        }
      } catch (_) {
        // Suppress polling error
      }
    });
  }

  Future<CctvVideoItem> uploadVideoFile({
    required File file,
    required String cameraSource,
    String? description,
    String? associatedGvpId,
    bool triggerAnalyze = true,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final uploaded = await _api.uploadVideo(
        videoFile: file,
        cameraSource: cameraSource,
        description: description,
        associatedGvpId: associatedGvpId,
        triggerAnalyze: triggerAnalyze,
      );

      // Prepend to staged videos
      state = state.copyWith(
        stagedVideos: [uploaded, ...state.stagedVideos],
        isLoading: false,
      );

      // Trigger background refresh & polling
      unawaited(loadData());

      return uploaded;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString(),
      );
      rethrow;
    }
  }

  Future<void> triggerAnalysis(String id) async {
    try {
      await _api.triggerAnalysis(id);
      updateVideoStatus(id, CctvVideoStatus.queued);
      _startPolling();
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
      rethrow;
    }
  }

  Future<void> deleteVideo(String id) async {
    try {
      await _api.deleteVideo(id);
      state = state.copyWith(
        stagedVideos: state.stagedVideos.where((v) => v.id != id).toList(),
      );
      unawaited(loadData());
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
      rethrow;
    }
  }

  Future<void> reviewIncident(
    String groupId, {
    required String reviewStatus,
    String? notes,
    bool? createComplaint,
    Map<String, dynamic>? location,
    String? priority,
  }) async {
    try {
      await _api.reviewIncident(
        groupId,
        reviewStatus: reviewStatus,
        notes: notes,
        createComplaint: createComplaint,
        location: location,
        priority: priority,
      );
      unawaited(loadData());
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
      rethrow;
    }
  }

  void toggleGroupedView(bool value) {
    state = state.copyWith(showGroupedView: value);
  }

  Future<void> reviewDetection(
    String id, {
    required String reviewStatus,
    String? notes,
    bool? createComplaint,
    Map<String, dynamic>? location,
    String? priority,
  }) async {
    try {
      await _api.reviewDetection(
        id,
        reviewStatus: reviewStatus,
        notes: notes,
        createComplaint: createComplaint,
        location: location,
        priority: priority,
      );
      unawaited(loadData());
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
      rethrow;
    }
  }

  void addVideo(CctvVideoItem video) {
    state = state.copyWith(
      stagedVideos: [video, ...state.stagedVideos],
    );
  }

  void removeVideo(String id) {
    state = state.copyWith(
      stagedVideos: state.stagedVideos.where((v) => v.id != id).toList(),
    );
  }

  void updateVideoStatus(String id, CctvVideoStatus status, {String? errorMessage}) {
    state = state.copyWith(
      stagedVideos: state.stagedVideos.map((v) {
        if (v.id == id) {
          return v.copyWith(status: status, errorMessage: errorMessage);
        }
        return v;
      }).toList(),
    );
  }

  void togglePreviewMode(bool value) {
    state = state.copyWith(isPreviewMode: value);
  }

  void setCategoryFilter(String? category) {
    state = state.copyWith(
      filters: state.filters.copyWith(
        category: category,
        clearCategory: category == null,
      ),
    );
  }

  void setStatusFilter(CctvVideoStatus? status) {
    state = state.copyWith(
      filters: state.filters.copyWith(
        status: status,
        clearStatus: status == null,
      ),
    );
  }

  void setSearchQuery(String query) {
    state = state.copyWith(
      filters: state.filters.copyWith(searchQuery: query),
    );
  }

  void setDateFilter(DateTime? from, DateTime? to) {
    state = state.copyWith(
      filters: state.filters.copyWith(
        dateFrom: from,
        dateTo: to,
        clearDates: from == null && to == null,
      ),
    );
  }

  void setComplaintStatusFilter(ComplaintLinkStatus? status) {
    state = state.copyWith(
      filters: state.filters.copyWith(
        complaintStatus: status,
        clearComplaintStatus: status == null,
      ),
    );
  }

  void clearAllFilters() {
    state = state.copyWith(
      filters: const CctvFilterState(),
    );
  }
}

final cctvProvider = StateNotifierProvider<CctvNotifier, CctvState>((ref) {
  final api = ref.watch(cctvApiProvider);
  return CctvNotifier(api, ref);
});
