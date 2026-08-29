class VerificationModel {
  final String id;
  final String complaintId;
  final String workerId;
  final String beforeImageUrl;
  final String afterImageUrl;
  final String aiResult;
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
    return VerificationModel(
      id: json['_id'] ?? '',
      complaintId: json['complaintId'] ?? '',
      workerId: json['workerId'] ?? '',
      beforeImageUrl: json['beforeImageUrl'] ?? '',
      afterImageUrl: json['afterImageUrl'] ?? '',
      aiResult: json['aiResult'] ?? 'pending',
      confidence: (json['confidence'] ?? 0.0).toDouble(),
      garbageBefore: json['garbageBefore'] ?? 0,
      garbageAfter: json['garbageAfter'] ?? 0,
      verified: json['verified'] ?? false,
      remarks: json['remarks'] ?? '',
      cleaningStartedAt: json['cleaningStartedAt'] != null ? DateTime.tryParse(json['cleaningStartedAt']) : null,
      cleaningCompletedAt: json['cleaningCompletedAt'] != null ? DateTime.tryParse(json['cleaningCompletedAt']) : null,
      createdAt: json['createdAt'] != null ? DateTime.parse(json['createdAt']) : DateTime.now(),
    );
  }
}
