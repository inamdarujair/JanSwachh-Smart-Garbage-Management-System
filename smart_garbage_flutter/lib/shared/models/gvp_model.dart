import 'user_model.dart';
import 'complaint_model.dart';

/// Work progress metrics calculated from MongoDB complaint records
class GVPWorkProgress {
  final int total;
  final int resolved;
  final int pending;
  final int inProgress;
  final int percentage;

  GVPWorkProgress({
    required this.total,
    required this.resolved,
    required this.pending,
    required this.inProgress,
    required this.percentage,
  });

  factory GVPWorkProgress.fromJson(Map<String, dynamic> json) {
    return GVPWorkProgress(
      total: json['total'] ?? 0,
      resolved: json['resolved'] ?? 0,
      pending: json['pending'] ?? 0,
      inProgress: json['inProgress'] ?? 0,
      percentage: json['percentage'] ?? 0,
    );
  }
}

/// GVP (Garbage Vulnerable Point) model — matches backend GVP schema.
class GVPModel {
  final String id;
  final Location location;
  final String address;
  final String status; // recommended, active, rejected, resolved
  final String severity; // Low, Medium, High, Critical
  final List<String> sourceComplaintIds;
  final List<ComplaintModel> populatedComplaints;
  final int complaintCount;
  final dynamic assignedWorker; // String ID or UserModel
  final dynamic reviewedBy; // String ID or UserModel
  final DateTime? reviewedAt;
  final String notes;
  final String? assignmentSource;
  final DateTime createdAt;
  final GVPWorkProgress? workProgress;

  GVPModel({
    required this.id,
    required this.location,
    required this.address,
    required this.status,
    required this.severity,
    required this.sourceComplaintIds,
    this.populatedComplaints = const [],
    required this.complaintCount,
    this.assignedWorker,
    this.reviewedBy,
    this.reviewedAt,
    this.notes = '',
    this.assignmentSource,
    required this.createdAt,
    this.workProgress,
  });

  factory GVPModel.fromJson(Map<String, dynamic> json) {
    List<String> complaintIds = [];
    List<ComplaintModel> complaints = [];

    if (json['sourceComplaints'] is List) {
      for (var c in (json['sourceComplaints'] as List)) {
        if (c is String) {
          if (c.isNotEmpty) complaintIds.add(c);
        } else if (c is Map<String, dynamic>) {
          final idStr = (c['_id'] ?? c['id'] ?? '').toString();
          if (idStr.isNotEmpty) complaintIds.add(idStr);
          complaints.add(ComplaintModel.fromJson(c));
        }
      }
    }

    GVPWorkProgress? wp;
    if (json['workProgress'] is Map<String, dynamic>) {
      wp = GVPWorkProgress.fromJson(json['workProgress']);
    }

    return GVPModel(
      id: json['_id'] ?? json['id'] ?? '',
      location: Location.fromJson(json['location'] ?? {}),
      address: json['address'] ?? '',
      status: json['status'] ?? 'recommended',
      severity: json['severity'] ?? 'Medium',
      sourceComplaintIds: complaintIds,
      populatedComplaints: complaints,
      complaintCount: json['complaintCount'] ?? 0,
      assignedWorker: json['assignedWorker'] != null
          ? (json['assignedWorker'] is Map<String, dynamic>
              ? UserModel.fromJson(json['assignedWorker'])
              : json['assignedWorker'])
          : null,
      reviewedBy: json['reviewedBy'] != null
          ? (json['reviewedBy'] is Map<String, dynamic>
              ? UserModel.fromJson(json['reviewedBy'])
              : json['reviewedBy'])
          : null,
      reviewedAt: json['reviewedAt'] != null
          ? DateTime.tryParse(json['reviewedAt'])
          : null,
      notes: json['notes'] ?? '',
      assignmentSource: json['assignmentSource'],
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'])
          : DateTime.now(),
      workProgress: wp,
    );
  }

  String get title => address.isNotEmpty ? address : 'GVP #${id.substring(id.length - 6)}';
  bool get hasWorker => assignedWorker != null;

  String? get workerName {
    if (assignedWorker is UserModel) {
      return (assignedWorker as UserModel).name;
    }
    return null;
  }
}

/// GVP detection config from backend
class GVPConfig {
  final int threshold;
  final int radiusMeters;
  final int timeDays;

  const GVPConfig({
    required this.threshold,
    required this.radiusMeters,
    required this.timeDays,
  });

  factory GVPConfig.fromJson(Map<String, dynamic> json) {
    return GVPConfig(
      threshold: json['threshold'] ?? 5,
      radiusMeters: json['radiusMeters'] ?? 200,
      timeDays: json['timeDays'] ?? 30,
    );
  }
}
