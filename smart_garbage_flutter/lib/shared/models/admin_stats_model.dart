class AdminStatsModel {
  final int totalGvps;
  final int activeGvps;
  final int totalComplaints;
  final int openComplaints;
  final int resolvedComplaints;
  final int totalWorkers;
  final int activeWorkers;
  final int cleanlinessScore;
  final int aiVerificationPassRate;
  final int totalVerifications;
  final int passedVerifications;

  AdminStatsModel({
    required this.totalGvps,
    required this.activeGvps,
    required this.totalComplaints,
    required this.openComplaints,
    required this.resolvedComplaints,
    required this.totalWorkers,
    required this.activeWorkers,
    required this.cleanlinessScore,
    required this.aiVerificationPassRate,
    required this.totalVerifications,
    required this.passedVerifications,
  });

  factory AdminStatsModel.fromJson(Map<String, dynamic> json) {
    return AdminStatsModel(
      totalGvps: json['totalGvps'] ?? 0,
      activeGvps: json['activeGvps'] ?? 0,
      totalComplaints: json['totalComplaints'] ?? 0,
      openComplaints: json['openComplaints'] ?? 0,
      resolvedComplaints: json['resolvedComplaints'] ?? 0,
      totalWorkers: json['totalWorkers'] ?? 0,
      activeWorkers: json['activeWorkers'] ?? 0,
      cleanlinessScore: json['cleanlinessScore'] ?? 0,
      aiVerificationPassRate: json['aiVerificationPassRate'] ?? 0,
      totalVerifications: json['totalVerifications'] ?? 0,
      passedVerifications: json['passedVerifications'] ?? 0,
    );
  }
}
