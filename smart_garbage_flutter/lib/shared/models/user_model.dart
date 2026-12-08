/// User model for SGMS — matches the backend User schema and includes performance fields.
class UserModel {
  final String id;
  final String name;
  final String email;
  final String role;
  final String? phone;
  final bool isActive;
  final String dutyStatus; // 'ON_DUTY' or 'OFF_DUTY'
  final int experience;
  final int assignedGvpCount;
  final int activeGvpCount;
  final int assignedComplaintCount;
  final int completedTaskCount;
  final int inProgressTaskCount;
  final int pendingTaskCount;
  final int completionRate;
  final String workload;
  final String? avatarUrl;
  final DateTime? createdAt;

  const UserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.phone,
    this.avatarUrl,
    this.isActive = true,
    this.dutyStatus = 'ON_DUTY',
    this.experience = 0,
    this.assignedGvpCount = 0,
    this.activeGvpCount = 0,
    this.assignedComplaintCount = 0,
    this.completedTaskCount = 0,
    this.inProgressTaskCount = 0,
    this.pendingTaskCount = 0,
    this.completionRate = 100,
    this.workload = 'LOW',
    this.createdAt,
  });

  bool get isOnDuty => dutyStatus == 'ON_DUTY';
  int get activeTasksCount => (pendingTaskCount + inProgressTaskCount) + activeGvpCount;

  static String _parseId(Map<String, dynamic> json) {
    final raw = json['id'] ?? json['_id'];
    if (raw == null) return '';
    if (raw is Map) {
      final oid = raw[r'$oid'] ?? raw['\$oid'];
      if (oid != null) return oid.toString().trim();
    }
    final str = raw.toString().trim();
    final match = RegExp(r'[a-fA-F0-9]{24}').firstMatch(str);
    if (match != null) {
      return match.group(0)!;
    }
    return str;
  }

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: _parseId(json),
      name: json['name'] ?? '',
      email: json['email'] ?? '',
      role: (json['role'] as String?)?.toLowerCase() ?? 'citizen',
      phone: json['phone'],
      avatarUrl: json['avatarUrl'],
      isActive: json['isActive'] ?? true,
      dutyStatus: (json['dutyStatus'] as String?)?.toUpperCase() ?? 'ON_DUTY',
      experience: (json['experience'] as num?)?.toInt() ?? 0,
      assignedGvpCount: (json['assignedGvpCount'] as num?)?.toInt() ?? 0,
      activeGvpCount: (json['activeGvpCount'] as num?)?.toInt() ?? 0,
      assignedComplaintCount: (json['assignedComplaintCount'] as num?)?.toInt() ?? 0,
      completedTaskCount: (json['completedTaskCount'] as num?)?.toInt() ?? 0,
      inProgressTaskCount: (json['inProgressTaskCount'] as num?)?.toInt() ?? 0,
      pendingTaskCount: (json['pendingTaskCount'] as num?)?.toInt() ?? 0,
      completionRate: (json['completionRate'] as num?)?.toInt() ?? 100,
      workload: (json['workload'] as String?)?.toUpperCase() ?? 'LOW',
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'])
          : null,
    );
  }

  UserModel copyWith({
    String? id,
    String? name,
    String? email,
    String? role,
    String? phone,
    String? avatarUrl,
    bool? isActive,
    String? dutyStatus,
    int? experience,
    int? assignedGvpCount,
    int? activeGvpCount,
    int? assignedComplaintCount,
    int? completedTaskCount,
    int? inProgressTaskCount,
    int? pendingTaskCount,
    int? completionRate,
    String? workload,
    DateTime? createdAt,
  }) {
    return UserModel(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      role: role ?? this.role,
      phone: phone ?? this.phone,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      isActive: isActive ?? this.isActive,
      dutyStatus: dutyStatus ?? this.dutyStatus,
      experience: experience ?? this.experience,
      assignedGvpCount: assignedGvpCount ?? this.assignedGvpCount,
      activeGvpCount: activeGvpCount ?? this.activeGvpCount,
      assignedComplaintCount: assignedComplaintCount ?? this.assignedComplaintCount,
      completedTaskCount: completedTaskCount ?? this.completedTaskCount,
      inProgressTaskCount: inProgressTaskCount ?? this.inProgressTaskCount,
      pendingTaskCount: pendingTaskCount ?? this.pendingTaskCount,
      completionRate: completionRate ?? this.completionRate,
      workload: workload ?? this.workload,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'role': role,
        'phone': phone,
        'avatarUrl': avatarUrl,
        'isActive': isActive,
        'dutyStatus': dutyStatus,
        'experience': experience,
        'assignedGvpCount': assignedGvpCount,
        'activeGvpCount': activeGvpCount,
        'assignedComplaintCount': assignedComplaintCount,
        'completedTaskCount': completedTaskCount,
        'inProgressTaskCount': inProgressTaskCount,
        'pendingTaskCount': pendingTaskCount,
        'completionRate': completionRate,
        'workload': workload,
        'createdAt': createdAt?.toIso8601String(),
      };
}
