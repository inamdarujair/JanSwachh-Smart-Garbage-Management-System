class VerificationModel {
  final String id;
  final String complaintId;
  final String workerId;
  final String beforeImageUrl;
  final String afterImageUrl;
  final String aiResult;
  final String status; // 'pending' | 'verified' | 'needs_review' | 'rejected' | 'uncertain'
  final int? estimatedReductionPercentage;
  final bool imagesComparable;
  final String beforeAnalysis;
  final String afterAnalysis;
  final String explanation;
  final bool needsManualReview;
  final String manualReviewNote;
  final double confidence;
  final int garbageBefore;
  final int garbageAfter;
  final bool verified;
  final String remarks;
  final DateTime? cleaningStartedAt;
  final DateTime? cleaningCompletedAt;
  final DateTime createdAt;

  VerificationModel({
    required this.id,
    required this.complaintId,
    required this.workerId,
    required this.beforeImageUrl,
    required this.afterImageUrl,
    required this.aiResult,
    this.status = 'pending',
    this.estimatedReductionPercentage,
    this.imagesComparable = true,
    this.beforeAnalysis = '',
    this.afterAnalysis = '',
    this.explanation = '',
    this.needsManualReview = false,
    this.manualReviewNote = '',
    required this.confidence,
    required this.garbageBefore,
    required this.garbageAfter,
    required this.verified,
    required this.remarks,
    this.cleaningStartedAt,
    this.cleaningCompletedAt,
    required this.createdAt,
  });

  factory VerificationModel.fromJson(Map<String, dynamic> json) {
    final redRaw = json['estimatedReductionPercentage'];
    return VerificationModel(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      complaintId: (json['complaintId'] ?? '').toString(),
      workerId: (json['workerId'] ?? '').toString(),
      beforeImageUrl: json['beforeImageUrl'] ?? '',
      afterImageUrl: json['afterImageUrl'] ?? '',
      aiResult: json['aiResult'] ?? 'pending',
      status: json['status'] ?? (json['verified'] == true ? 'verified' : 'pending'),
      estimatedReductionPercentage: redRaw is num ? redRaw.round() : null,
      imagesComparable: json['imagesComparable'] ?? true,
      beforeAnalysis: json['beforeAnalysis'] ?? '',
      afterAnalysis: json['afterAnalysis'] ?? '',
      explanation: json['explanation'] ?? json['remarks'] ?? '',
      needsManualReview: json['needsManualReview'] ?? false,
      manualReviewNote: json['manualReviewNote'] ?? '',
      confidence: ((json['confidence'] ?? 0.0) as num).toDouble(),
      garbageBefore: (json['garbageBefore'] ?? 0 as num).toInt(),
      garbageAfter: (json['garbageAfter'] ?? 0 as num).toInt(),
      verified: json['verified'] ?? false,
      remarks: json['remarks'] ?? '',
      cleaningStartedAt: json['cleaningStartedAt'] != null ? DateTime.tryParse(json['cleaningStartedAt']) : null,
      cleaningCompletedAt: json['cleaningCompletedAt'] != null ? DateTime.tryParse(json['cleaningCompletedAt']) : null,
      createdAt: json['createdAt'] != null ? DateTime.parse(json['createdAt']) : DateTime.now(),
    );
  }
}
