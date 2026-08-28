import 'gvp_model.dart';
import 'complaint_model.dart';

class RouteStopModel {
  final String id;
  final GVPModel gvp;
  final int sequence;
  final String status; // 'PENDING', 'IN_PROGRESS', 'COMPLETED', 'SKIPPED'
  final DateTime? startedAt;
  final DateTime? completedAt;
  final String notes;

  const RouteStopModel({
    required this.id,
    required this.gvp,
    required this.sequence,
    required this.status,
    this.startedAt,
    this.completedAt,
    this.notes = '',
  });

  factory RouteStopModel.fromJson(Map<String, dynamic> json) {
    GVPModel parsedGvp;
    if (json['gvp'] is Map<String, dynamic>) {
      parsedGvp = GVPModel.fromJson(json['gvp'] as Map<String, dynamic>);
    } else {
      parsedGvp = GVPModel(
        id: json['gvp']?.toString() ?? '',
        location: Location(type: 'Point', coordinates: [72.9800, 19.2080]),
        address: 'Thane GVP Spot',
        status: 'active',
        severity: 'Medium',
        sourceComplaintIds: const [],
        complaintCount: 0,
        createdAt: DateTime.now(),
      );
    }

    return RouteStopModel(
      id: json['_id']?.toString() ?? json['id']?.toString() ?? '',
      gvp: parsedGvp,
      sequence: (json['sequence'] as num?)?.toInt() ?? 1,
      status: json['status']?.toString() ?? 'PENDING',
      startedAt: json['startedAt'] != null ? DateTime.tryParse(json['startedAt'].toString()) : null,
      completedAt: json['completedAt'] != null ? DateTime.tryParse(json['completedAt'].toString()) : null,
      notes: json['notes']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'gvp': gvp.toJson(),
        'sequence': sequence,
        'status': status,
        'startedAt': startedAt?.toIso8601String(),
        'completedAt': completedAt?.toIso8601String(),
        'notes': notes,
      };
}

class RouteModel {
  final String id;
  final String routeId;
  final String workerId;
  final String workerName;
  final String? workerAvatar;
  final String? createdBy;
  final List<RouteStopModel> gvpStops;
  final double startLng;
  final double startLat;
  final double totalDistance; // in km
  final int estimatedDuration; // in minutes
  final String status; // 'DRAFT', 'OPTIMIZED', 'ASSIGNED', 'IN_PROGRESS', 'COMPLETED', 'CANCELLED'
  final DateTime assignedAt;
  final DateTime? startedAt;
  final DateTime? completedAt;
  final String notes;

  const RouteModel({
    required this.id,
    required this.routeId,
    required this.workerId,
    required this.workerName,
    this.workerAvatar,
    this.createdBy,
    required this.gvpStops,
    required this.startLng,
    required this.startLat,
    required this.totalDistance,
    required this.estimatedDuration,
    required this.status,
    required this.assignedAt,
    this.startedAt,
    this.completedAt,
    this.notes = '',
  });

  int get totalStops => gvpStops.length;
  int get completedStopsCount => gvpStops.where((s) => s.status == 'COMPLETED' || s.status == 'SKIPPED').length;
  double get progressPercentage => totalStops > 0 ? (completedStopsCount / totalStops) : 0.0;

  RouteStopModel? get currentStop {
    if (gvpStops.isEmpty) return null;
    final inProgress = gvpStops.where((s) => s.status == 'IN_PROGRESS').toList();
    if (inProgress.isNotEmpty) return inProgress.first;
    final pending = gvpStops.where((s) => s.status == 'PENDING').toList();
    if (pending.isNotEmpty) return pending.first;
    return gvpStops.last;
  }

  factory RouteModel.fromJson(Map<String, dynamic> json) {
    String wId = '';
    String wName = 'Worker';
    String? wAvatar;

    if (json['worker'] is Map<String, dynamic>) {
      final wMap = json['worker'] as Map<String, dynamic>;
      wId = wMap['_id']?.toString() ?? wMap['id']?.toString() ?? '';
      wName = wMap['name']?.toString() ?? 'Worker';
      wAvatar = wMap['avatarUrl']?.toString();
    } else {
      wId = json['worker']?.toString() ?? '';
    }

    double lng = 72.9800;
    double lat = 19.2080;
    if (json['startLocation'] is Map<String, dynamic>) {
      final coords = json['startLocation']['coordinates'];
      if (coords is List && coords.length >= 2) {
        lng = (coords[0] as num).toDouble();
        lat = (coords[1] as num).toDouble();
      }
    }

    final stopsList = <RouteStopModel>[];
    if (json['gvpStops'] is List) {
      for (var item in (json['gvpStops'] as List)) {
        if (item is Map<String, dynamic>) {
          stopsList.add(RouteStopModel.fromJson(item));
        }
      }
    }

    stopsList.sort((a, b) => a.sequence.compareTo(b.sequence));

    return RouteModel(
      id: json['_id']?.toString() ?? json['id']?.toString() ?? '',
      routeId: json['routeId']?.toString() ?? 'RT-2026-000',
      workerId: wId,
      workerName: wName,
      workerAvatar: wAvatar,
      createdBy: json['createdBy'] is Map ? json['createdBy']['name'] : json['createdBy']?.toString(),
      gvpStops: stopsList,
      startLng: lng,
      startLat: lat,
      totalDistance: (json['totalDistance'] as num?)?.toDouble() ?? 0.0,
      estimatedDuration: (json['estimatedDuration'] as num?)?.toInt() ?? 0,
      status: json['status']?.toString() ?? 'ASSIGNED',
      assignedAt: json['assignedAt'] != null
          ? (DateTime.tryParse(json['assignedAt'].toString()) ?? DateTime.now())
          : (json['createdAt'] != null ? (DateTime.tryParse(json['createdAt'].toString()) ?? DateTime.now()) : DateTime.now()),
      startedAt: json['startedAt'] != null ? DateTime.tryParse(json['startedAt'].toString()) : null,
      completedAt: json['completedAt'] != null ? DateTime.tryParse(json['completedAt'].toString()) : null,
      notes: json['notes']?.toString() ?? '',
    );
  }
}

class RouteOptimizationResult {
  final int totalStops;
  final double totalDistance;
  final int estimatedDuration;
  final List<double> startLocation;
  final List<RouteStopModel> orderedStops;

  const RouteOptimizationResult({
    required this.totalStops,
    required this.totalDistance,
    required this.estimatedDuration,
    required this.startLocation,
    required this.orderedStops,
  });

  factory RouteOptimizationResult.fromJson(Map<String, dynamic> json) {
    final stopsList = <RouteStopModel>[];
    if (json['orderedGvps'] is List) {
      for (var item in (json['orderedGvps'] as List)) {
        if (item is Map<String, dynamic>) {
          stopsList.add(RouteStopModel.fromJson(item));
        }
      }
    }

    List<double> startCoords = [72.9800, 19.2080];
    if (json['startLocation'] is List && (json['startLocation'] as List).length >= 2) {
      startCoords = (json['startLocation'] as List).map((e) => (e as num).toDouble()).toList();
    }

    return RouteOptimizationResult(
      totalStops: (json['totalStops'] as num?)?.toInt() ?? stopsList.length,
      totalDistance: (json['totalDistance'] as num?)?.toDouble() ?? 0.0,
      estimatedDuration: (json['estimatedDuration'] as num?)?.toInt() ?? 0,
      startLocation: startCoords,
      orderedStops: stopsList,
    );
  }
}
