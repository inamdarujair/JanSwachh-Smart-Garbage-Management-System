class NearbyGvpInfo {
  final String id;
  final String address;
  final String status;
  final String severity;
  final int complaintCount;

  NearbyGvpInfo({
    required this.id,
    required this.address,
    required this.status,
    required this.severity,
    required this.complaintCount,
  });

  factory NearbyGvpInfo.fromJson(Map<String, dynamic> json) {
    return NearbyGvpInfo(
      id: json['id'] ?? '',
      address: json['address'] ?? '',
      status: json['status'] ?? 'active',
      severity: json['severity'] ?? 'Medium',
      complaintCount: json['complaintCount'] ?? 0,
    );
  }
}

class DensityZoneModel {
  final String id;
  final String areaName;
  final double latitude;
  final double longitude;
  final int complaintCount;
  final int pendingCount;
  final int inProgressCount;
  final int resolvedCount;
  final int lowCount;
  final int mediumCount;
  final int highCount;
  final int criticalCount;
  final String densityLevel;
  final int nearbyGvpCount;
  final List<NearbyGvpInfo> nearbyGvps;
  final int assignedWorkersCount;

  DensityZoneModel({
    required this.id,
    required this.areaName,
    required this.latitude,
    required this.longitude,
    required this.complaintCount,
    required this.pendingCount,
    required this.inProgressCount,
    required this.resolvedCount,
    required this.lowCount,
    required this.mediumCount,
    required this.highCount,
    required this.criticalCount,
    required this.densityLevel,
    required this.nearbyGvpCount,
    required this.nearbyGvps,
    required this.assignedWorkersCount,
  });

  factory DensityZoneModel.fromJson(Map<String, dynamic> json) {
    return DensityZoneModel(
      id: json['id'] ?? '',
      areaName: json['areaName'] ?? 'Hotspot Area',
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      complaintCount: json['complaintCount'] ?? 0,
      pendingCount: json['pendingCount'] ?? 0,
      inProgressCount: json['inProgressCount'] ?? 0,
      resolvedCount: json['resolvedCount'] ?? 0,
      lowCount: json['lowCount'] ?? 0,
      mediumCount: json['mediumCount'] ?? 0,
      highCount: json['highCount'] ?? 0,
      criticalCount: json['criticalCount'] ?? 0,
      densityLevel: json['densityLevel'] ?? 'LOW',
      nearbyGvpCount: json['nearbyGvpCount'] ?? 0,
      nearbyGvps: (json['nearbyGvps'] as List<dynamic>?)
              ?.map((e) => NearbyGvpInfo.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      assignedWorkersCount: json['assignedWorkersCount'] ?? 0,
    );
  }
}

class ComplaintDensityData {
  final int totalComplaints;
  final int criticalHotspots;
  final int highDensityAreas;
  final int unassignedComplaints;
  final int maxComplaintCount;
  final String lastUpdated;
  final List<DensityZoneModel> zones;

  ComplaintDensityData({
    required this.totalComplaints,
    required this.criticalHotspots,
    required this.highDensityAreas,
    required this.unassignedComplaints,
    required this.maxComplaintCount,
    required this.lastUpdated,
    required this.zones,
  });

  factory ComplaintDensityData.fromJson(Map<String, dynamic> json) {
    return ComplaintDensityData(
      totalComplaints: json['totalComplaints'] ?? 0,
      criticalHotspots: json['criticalHotspots'] ?? 0,
      highDensityAreas: json['highDensityAreas'] ?? 0,
      unassignedComplaints: json['unassignedComplaints'] ?? json['unresolvedComplaints'] ?? 0,
      maxComplaintCount: json['maxComplaintCount'] ?? 0,
      lastUpdated: json['lastUpdated'] ?? DateTime.now().toIso8601String(),
      zones: (json['zones'] as List<dynamic>?)
              ?.map((e) => DensityZoneModel.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }
}
