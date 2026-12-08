import 'user_model.dart';
import '../../core/constants.dart';

class Location {
  final String type;
  final List<double> coordinates;

  Location({required this.type, required this.coordinates});

  factory Location.fromJson(Map<String, dynamic> json) {
    List<double> coords = [72.9800, 19.2080];
    if (json['coordinates'] is List) {
      coords = (json['coordinates'] as List)
          .map((e) => (e as num?)?.toDouble() ?? 0.0)
          .toList();
    }
    return Location(
      type: json['type']?.toString() ?? 'Point',
      coordinates: coords,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'type': type,
      'coordinates': coordinates,
    };
  }

  double get longitude => coordinates.isNotEmpty ? coordinates[0] : 0.0;
  double get latitude => coordinates.length > 1 ? coordinates[1] : 0.0;
}

class ComplaintModel {
  final String id;
  final dynamic citizen; // Can be String ID or UserModel depending on populate
  final dynamic assignedWorker; // Can be String ID or UserModel
  final dynamic assignedBy;
  final String category;
  final String description;
  final String address;
  final Location location;
  final String imageUrl;
  final String status;
  final String priority;
  final String? assignmentSource; // 'OFFICER' or 'WORKER_SELF'
  final DateTime? assignedAt;
  final double? distanceKm;
  final DateTime createdAt;
  final String sourceType; // 'CITIZEN' or 'CCTV'
  final dynamic cctvDetection;
  final String reviewStatus;
  final dynamic reviewedBy;
  final DateTime? reviewedAt;
  final String? reviewNotes;

  ComplaintModel({
    required this.id,
    required this.citizen,
    this.assignedWorker,
    this.assignedBy,
    required this.category,
    required this.description,
    this.address = '',
    required this.location,
    required this.imageUrl,
    required this.status,
    required this.priority,
    this.assignmentSource,
    this.assignedAt,
    this.distanceKm,
    required this.createdAt,
    this.sourceType = 'CITIZEN',
    this.cctvDetection,
    this.reviewStatus = 'UNDER_REVIEW',
    this.reviewedBy,
    this.reviewedAt,
    this.reviewNotes,
  });

  static String _parseId(dynamic val) {
    if (val == null) return '';
    if (val is Map) {
      final oid = val[r'$oid'] ?? val['\$oid'];
      if (oid != null) return oid.toString().trim();
    }
    final str = val.toString().trim();
    final match = RegExp(r'[a-fA-F0-9]{24}').firstMatch(str);
    if (match != null) {
      return match.group(0)!;
    }
    return str;
  }

  factory ComplaintModel.fromJson(Map<String, dynamic> json) {
    return ComplaintModel(
      id: _parseId(json['id'] ?? json['_id']),
      citizen: json['citizen'] is Map<String, dynamic> 
          ? UserModel.fromJson(json['citizen']) 
          : json['citizen'],
      assignedWorker: json['assignedWorker'] != null 
          ? (json['assignedWorker'] is Map<String, dynamic> 
              ? UserModel.fromJson(json['assignedWorker']) 
              : json['assignedWorker']) 
          : null,
      assignedBy: json['assignedBy'] != null 
          ? (json['assignedBy'] is Map<String, dynamic> 
              ? UserModel.fromJson(json['assignedBy']) 
              : json['assignedBy']) 
          : null,
      category: json['category'] ?? '',
      description: json['description'] ?? '',
      address: json['address'] ?? '',
      location: Location.fromJson(json['location'] ?? {}),
      imageUrl: _formatImageUrl(json['imageUrl'] ?? ''),
      status: json['status'] ?? 'Submitted',
      priority: json['priority'] ?? 'Medium',
      assignmentSource: json['assignmentSource'],
      assignedAt: json['assignedAt'] != null ? DateTime.tryParse(json['assignedAt']) : null,
      distanceKm: (json['distanceKm'] as num?)?.toDouble(),
      createdAt: json['createdAt'] != null ? DateTime.tryParse(json['createdAt']) ?? DateTime.now() : DateTime.now(),
      sourceType: json['sourceType']?.toString().toUpperCase() ?? 'CITIZEN',
      cctvDetection: json['cctvDetection'],
      reviewStatus: json['reviewStatus']?.toString().toUpperCase() ?? 'UNDER_REVIEW',
      reviewedBy: json['reviewedBy'],
      reviewedAt: json['reviewedAt'] != null ? DateTime.tryParse(json['reviewedAt']) : null,
      reviewNotes: json['reviewNotes']?.toString() ?? json['reviewReason']?.toString(),
    );
  }

  bool get isCctv => sourceType == 'CCTV';

  String? get cctvCameraSource {
    if (cctvDetection is Map<String, dynamic>) {
      return cctvDetection['cameraSource']?.toString();
    }
    return null;
  }

  String? get cctvIncidentGroup {
    if (cctvDetection is Map<String, dynamic>) {
      return cctvDetection['incidentGroup']?.toString();
    }
    return null;
  }

  static String _formatImageUrl(String url) {
    if (url.isEmpty) return '';
    if (url.startsWith('http://') || url.startsWith('https://')) {
      return url;
    }
    if (url.startsWith('/uploads/')) {
      final base = AppConstants.apiBaseUrl.endsWith('/')
          ? AppConstants.apiBaseUrl.substring(0, AppConstants.apiBaseUrl.length - 1)
          : AppConstants.apiBaseUrl;
      final host = base.replaceAll(RegExp(r'/api$'), '');
      return '$host$url';
    }
    return url;
  }

  /// Get citizen name if populated
  String get citizenName {
    if (citizen is UserModel) {
      return (citizen as UserModel).name;
    }
    return 'Citizen';
  }

  /// Get citizen phone if populated
  String get citizenPhone {
    if (citizen is UserModel && (citizen as UserModel).phone != null && (citizen as UserModel).phone!.isNotEmpty) {
      return (citizen as UserModel).phone!;
    }
    return '+91 98765 43210';
  }

  /// Safe helper getter for assigned worker name
  String get assignedWorkerName {
    if (assignedWorker == null) return 'Unassigned';
    if (assignedWorker is UserModel) {
      return (assignedWorker as UserModel).name;
    }
    if (assignedWorker is Map<String, dynamic>) {
      return assignedWorker['name'] ?? 'Worker';
    }
    if (assignedWorker is String) {
      return 'Worker (ID: ${assignedWorker.toString().substring(0, 6)}...)';
    }
    return 'Worker';
  }

  /// Safe helper getter for assigned worker ID
  String? get assignedWorkerId {
    if (assignedWorker == null) return null;
    if (assignedWorker is UserModel) {
      return (assignedWorker as UserModel).id;
    }
    if (assignedWorker is Map<String, dynamic>) {
      return assignedWorker['id'] ?? assignedWorker['_id'];
    }
    if (assignedWorker is String) {
      return assignedWorker as String;
    }
    return null;
  }
}
