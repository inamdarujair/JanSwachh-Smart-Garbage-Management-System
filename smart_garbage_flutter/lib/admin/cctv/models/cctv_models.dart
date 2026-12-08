import 'package:flutter/material.dart';

enum CctvVideoStatus {
  selected,
  queued,
  processing,
  completed,
  failed,
}

extension CctvVideoStatusExt on CctvVideoStatus {
  String get label {
    switch (this) {
      case CctvVideoStatus.selected:
        return 'Selected';
      case CctvVideoStatus.queued:
        return 'Queued';
      case CctvVideoStatus.processing:
        return 'Processing';
      case CctvVideoStatus.completed:
        return 'Completed';
      case CctvVideoStatus.failed:
        return 'Failed';
    }
  }

  Color get color {
    switch (this) {
      case CctvVideoStatus.selected:
        return const Color(0xFF0369A1); // Sky blue
      case CctvVideoStatus.queued:
        return const Color(0xFFF59E0B); // Amber
      case CctvVideoStatus.processing:
        return const Color(0xFF8B5CF6); // Purple
      case CctvVideoStatus.completed:
        return const Color(0xFF10B981); // Emerald
      case CctvVideoStatus.failed:
        return const Color(0xFFEF4444); // Red
    }
  }
}

enum DetectionCategory {
  garbageAccumulation,
  dumpingActivity,
}

extension DetectionCategoryExt on DetectionCategory {
  String get label {
    switch (this) {
      case DetectionCategory.garbageAccumulation:
        return 'Garbage Accumulation';
      case DetectionCategory.dumpingActivity:
        return 'Potential Dumping Activity';
    }
  }

  IconData get icon {
    switch (this) {
      case DetectionCategory.garbageAccumulation:
        return Icons.delete_sweep_rounded;
      case DetectionCategory.dumpingActivity:
        return Icons.warning_amber_rounded;
    }
  }
}

enum ComplaintLinkStatus {
  notGenerated,
  draft,
  linked,
  resolved,
}

extension ComplaintLinkStatusExt on ComplaintLinkStatus {
  String get label {
    switch (this) {
      case ComplaintLinkStatus.notGenerated:
        return 'None (Phase 1)';
      case ComplaintLinkStatus.draft:
        return 'Draft';
      case ComplaintLinkStatus.linked:
        return 'Linked';
      case ComplaintLinkStatus.resolved:
        return 'Resolved';
    }
  }
}

class CctvDetectionItem {
  final String id;
  final String videoId;
  final String videoFileName;
  final String cameraSourceName;
  final DetectionCategory category;
  final String videoTimestamp; // e.g. "00:42"
  final double? confidencePlaceholder; // e.g. 0.88 or null in Phase 1
  final String? associatedGvpId;
  final String? associatedGvpAddress;
  final ComplaintLinkStatus complaintStatus;
  final String? linkedComplaintId;
  final DateTime detectedAt;
  final String? snapshotPath;
  final bool isPreviewData;
  final String? incidentGroup;
  final String reviewStatus; // 'UNDER_REVIEW', 'APPROVED', 'REJECTED'
  final String? reviewedBy;
  final DateTime? reviewedAt;
  final String? reviewNotes;

  const CctvDetectionItem({
    required this.id,
    required this.videoId,
    required this.videoFileName,
    required this.cameraSourceName,
    required this.category,
    required this.videoTimestamp,
    this.confidencePlaceholder,
    this.associatedGvpId,
    this.associatedGvpAddress,
    this.complaintStatus = ComplaintLinkStatus.notGenerated,
    this.linkedComplaintId,
    required this.detectedAt,
    this.snapshotPath,
    this.isPreviewData = false,
    this.incidentGroup,
    this.reviewStatus = 'UNDER_REVIEW',
    this.reviewedBy,
    this.reviewedAt,
    this.reviewNotes,
  });

  factory CctvDetectionItem.fromJson(Map<String, dynamic> json) {
    final catStr = json['category']?.toString() ?? '';
    final category = catStr == 'potential_dumping'
        ? DetectionCategory.dumpingActivity
        : DetectionCategory.garbageAccumulation;

    final compStatusStr = json['complaintStatus']?.toString().toUpperCase() ?? 'NONE';
    ComplaintLinkStatus complaintStatus;
    switch (compStatusStr) {
      case 'DRAFT':
        complaintStatus = ComplaintLinkStatus.draft;
        break;
      case 'CREATED':
      case 'LINKED':
        complaintStatus = ComplaintLinkStatus.linked;
        break;
      case 'RESOLVED':
        complaintStatus = ComplaintLinkStatus.resolved;
        break;
      default:
        complaintStatus = ComplaintLinkStatus.notGenerated;
    }

    final double tSec = (json['timestampSeconds'] as num?)?.toDouble() ?? 0.0;
    final int mins = (tSec / 60).floor();
    final int secs = (tSec % 60).floor();
    final formattedTime = '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';

    return CctvDetectionItem(
      id: json['id']?.toString() ?? json['_id']?.toString() ?? '',
      videoId: json['video'] is Map ? json['video']['_id']?.toString() ?? '' : json['video']?.toString() ?? '',
      videoFileName: json['video'] is Map ? json['video']['originalName']?.toString() ?? '' : '',
      cameraSourceName: json['cameraSource']?.toString() ?? '',
      category: category,
      videoTimestamp: formattedTime,
      confidencePlaceholder: (json['confidence'] as num?)?.toDouble(),
      associatedGvpId: json['associatedGvp'] is Map ? json['associatedGvp']['_id']?.toString() : json['associatedGvp']?.toString(),
      associatedGvpAddress: json['associatedGvp'] is Map ? json['associatedGvp']['address']?.toString() : null,
      complaintStatus: complaintStatus,
      linkedComplaintId: json['complaint'] is Map ? json['complaint']['_id']?.toString() : json['complaint']?.toString(),
      detectedAt: json['createdAt'] != null ? DateTime.tryParse(json['createdAt'].toString()) ?? DateTime.now() : DateTime.now(),
      snapshotPath: json['snapshotPath']?.toString(),
      isPreviewData: false,
      incidentGroup: json['incidentGroup']?.toString(),
      reviewStatus: json['reviewStatus']?.toString().toUpperCase() ?? 'UNDER_REVIEW',
      reviewedBy: json['reviewedBy'] is Map ? json['reviewedBy']['name']?.toString() : json['reviewedBy']?.toString(),
      reviewedAt: json['reviewedAt'] != null ? DateTime.tryParse(json['reviewedAt'].toString()) : null,
      reviewNotes: json['reviewNotes']?.toString(),
    );
  }
}

class CctvVideoItem {
  final String id;
  final String fileName;
  final String filePath;
  final int fileSizeBytes;
  final String cameraSourceName;
  final String? description;
  final String? associatedGvpId;
  final String? associatedGvpAddress;
  final DateTime recordedAt;
  final DateTime uploadedAt;
  final CctvVideoStatus status;
  final String? errorMessage;
  final List<CctvDetectionItem> detections;
  final bool isPreviewData;

  const CctvVideoItem({
    required this.id,
    required this.fileName,
    required this.filePath,
    required this.fileSizeBytes,
    required this.cameraSourceName,
    this.description,
    this.associatedGvpId,
    this.associatedGvpAddress,
    required this.recordedAt,
    required this.uploadedAt,
    required this.status,
    this.errorMessage,
    this.detections = const [],
    this.isPreviewData = false,
  });

  factory CctvVideoItem.fromJson(Map<String, dynamic> json) {
    final statusStr = json['status']?.toString().toLowerCase() ?? 'staged';
    CctvVideoStatus status;
    switch (statusStr) {
      case 'queued':
        status = CctvVideoStatus.queued;
        break;
      case 'processing':
        status = CctvVideoStatus.processing;
        break;
      case 'completed':
        status = CctvVideoStatus.completed;
        break;
      case 'failed':
        status = CctvVideoStatus.failed;
        break;
      case 'selected':
      case 'staged':
      default:
        status = CctvVideoStatus.selected;
        break;
    }

    final detectionsRaw = json['detections'] as List?;
    final detections = detectionsRaw != null
        ? detectionsRaw.map((d) => CctvDetectionItem.fromJson(d as Map<String, dynamic>)).toList()
        : <CctvDetectionItem>[];

    return CctvVideoItem(
      id: json['id']?.toString() ?? json['_id']?.toString() ?? '',
      fileName: json['originalName']?.toString() ?? json['fileName']?.toString() ?? '',
      filePath: json['storagePath']?.toString() ?? '',
      fileSizeBytes: (json['fileSize'] as num?)?.toInt() ?? 0,
      cameraSourceName: json['cameraSource']?.toString() ?? '',
      description: json['description']?.toString(),
      associatedGvpId: json['associatedGvp'] is Map ? json['associatedGvp']['_id']?.toString() : json['associatedGvp']?.toString(),
      associatedGvpAddress: json['associatedGvp'] is Map ? json['associatedGvp']['address']?.toString() : null,
      recordedAt: json['recordedAt'] != null ? DateTime.tryParse(json['recordedAt'].toString()) ?? DateTime.now() : DateTime.now(),
      uploadedAt: json['createdAt'] != null ? DateTime.tryParse(json['createdAt'].toString()) ?? DateTime.now() : DateTime.now(),
      status: status,
      errorMessage: json['processingError']?.toString(),
      detections: detections,
      isPreviewData: false,
    );
  }

  String get formattedFileSize {
    if (fileSizeBytes < 1024) return '$fileSizeBytes B';
    if (fileSizeBytes < 1024 * 1024) {
      return '${(fileSizeBytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(fileSizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  CctvVideoItem copyWith({
    String? id,
    String? fileName,
    String? filePath,
    int? fileSizeBytes,
    String? cameraSourceName,
    String? description,
    String? associatedGvpId,
    String? associatedGvpAddress,
    DateTime? recordedAt,
    DateTime? uploadedAt,
    CctvVideoStatus? status,
    String? errorMessage,
    List<CctvDetectionItem>? detections,
    bool? isPreviewData,
  }) {
    return CctvVideoItem(
      id: id ?? this.id,
      fileName: fileName ?? this.fileName,
      filePath: filePath ?? this.filePath,
      fileSizeBytes: fileSizeBytes ?? this.fileSizeBytes,
      cameraSourceName: cameraSourceName ?? this.cameraSourceName,
      description: description ?? this.description,
      associatedGvpId: associatedGvpId ?? this.associatedGvpId,
      associatedGvpAddress: associatedGvpAddress ?? this.associatedGvpAddress,
      recordedAt: recordedAt ?? this.recordedAt,
      uploadedAt: uploadedAt ?? this.uploadedAt,
      status: status ?? this.status,
      errorMessage: errorMessage ?? this.errorMessage,
      detections: detections ?? this.detections,
      isPreviewData: isPreviewData ?? this.isPreviewData,
    );
  }
}

class CctvSummaryStats {
  final int totalVideos;
  final int processedVideos;
  final int detectedIncidents;
  final int garbageAccumulation;
  final int potentialDumpingActivity;
  final int complaintsGenerated;
  final int processingFailures;

  const CctvSummaryStats({
    required this.totalVideos,
    required this.processedVideos,
    required this.detectedIncidents,
    required this.garbageAccumulation,
    required this.potentialDumpingActivity,
    required this.complaintsGenerated,
    required this.processingFailures,
  });

  factory CctvSummaryStats.fromJson(Map<String, dynamic> json) {
    return CctvSummaryStats(
      totalVideos: (json['totalVideos'] as num?)?.toInt() ?? 0,
      processedVideos: (json['processedVideos'] as num?)?.toInt() ?? 0,
      detectedIncidents: (json['detectedIncidents'] as num?)?.toInt() ?? 0,
      garbageAccumulation: (json['garbageAccumulation'] as num?)?.toInt() ?? 0,
      potentialDumpingActivity: (json['potentialDumping'] ?? json['potentialDumpingActivity'] as num?)?.toInt() ?? 0,
      complaintsGenerated: (json['complaintsGenerated'] as num?)?.toInt() ?? 0,
      processingFailures: (json['processingFailures'] as num?)?.toInt() ?? 0,
    );
  }

  static const CctvSummaryStats zero = CctvSummaryStats(
    totalVideos: 0,
    processedVideos: 0,
    detectedIncidents: 0,
    garbageAccumulation: 0,
    potentialDumpingActivity: 0,
    complaintsGenerated: 0,
    processingFailures: 0,
  );
}

class CctvIncidentItem {
  final String groupId;
  final String videoId;
  final String videoFileName;
  final String cameraSourceName;
  final DetectionCategory category;
  final int detectionCount;
  final double peakConfidence;
  final String timeSpan;
  final String? snapshotPath;
  final String? associatedGvpAddress;
  final String reviewStatus;
  final String complaintStatus;
  final String? linkedComplaintId;
  final Map<String, dynamic>? linkedComplaint;
  final DateTime createdAt;
  final List<CctvDetectionItem> frameDetections;

  const CctvIncidentItem({
    required this.groupId,
    required this.videoId,
    required this.videoFileName,
    required this.cameraSourceName,
    required this.category,
    required this.detectionCount,
    required this.peakConfidence,
    required this.timeSpan,
    this.snapshotPath,
    this.associatedGvpAddress,
    this.reviewStatus = 'UNDER_REVIEW',
    this.complaintStatus = 'NONE',
    this.linkedComplaintId,
    this.linkedComplaint,
    required this.createdAt,
    this.frameDetections = const [],
  });

  factory CctvIncidentItem.fromJson(Map<String, dynamic> json) {
    final catStr = json['category']?.toString() ?? '';
    final category = catStr == 'potential_dumping'
        ? DetectionCategory.dumpingActivity
        : DetectionCategory.garbageAccumulation;

    final double startSec = (json['startTimeSeconds'] as num?)?.toDouble() ?? 0.0;
    final double endSec = (json['endTimeSeconds'] as num?)?.toDouble() ?? startSec;

    String formatSec(double s) {
      final int m = (s / 60).floor();
      final int sec = (s % 60).floor();
      return '${m.toString().padLeft(2, '0')}:${sec.toString().padLeft(2, '0')}';
    }

    final timeSpan = '${formatSec(startSec)} - ${formatSec(endSec)}';

    List<CctvDetectionItem> frames = [];
    if (json['frameDetections'] is List) {
      frames = (json['frameDetections'] as List)
          .map((f) => CctvDetectionItem.fromJson(f as Map<String, dynamic>))
          .toList();
    } else if (json['detections'] is List) {
      frames = (json['detections'] as List)
          .map((f) => CctvDetectionItem.fromJson(f as Map<String, dynamic>))
          .toList();
    }

    String? complaintId;
    Map<String, dynamic>? complaintMap;
    if (json['complaint'] is Map<String, dynamic>) {
      complaintMap = json['complaint'] as Map<String, dynamic>;
      complaintId = complaintMap['_id']?.toString() ?? complaintMap['id']?.toString();
    } else if (json['complaint'] != null) {
      complaintId = json['complaint'].toString();
    }

    return CctvIncidentItem(
      groupId: json['groupId']?.toString() ?? '',
      videoId: json['video'] is Map ? json['video']['_id']?.toString() ?? '' : json['video']?.toString() ?? '',
      videoFileName: json['video'] is Map ? json['video']['originalName']?.toString() ?? '' : '',
      cameraSourceName: json['cameraSource']?.toString() ?? '',
      category: category,
      detectionCount: (json['detectionCount'] as num?)?.toInt() ?? 1,
      peakConfidence: (json['peakConfidence'] as num?)?.toDouble() ?? 0.8,
      timeSpan: timeSpan,
      snapshotPath: json['snapshotPath']?.toString(),
      associatedGvpAddress: json['associatedGvp'] is Map ? json['associatedGvp']['address']?.toString() : null,
      reviewStatus: json['reviewStatus']?.toString().toUpperCase() ?? 'UNDER_REVIEW',
      complaintStatus: json['complaintStatus']?.toString().toUpperCase() ?? 'NONE',
      linkedComplaintId: complaintId ?? json['linkedComplaintId']?.toString(),
      linkedComplaint: complaintMap,
      createdAt: json['createdAt'] != null ? DateTime.tryParse(json['createdAt'].toString()) ?? DateTime.now() : DateTime.now(),
      frameDetections: frames,
    );
  }
}
