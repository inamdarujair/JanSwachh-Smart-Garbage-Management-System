class SystemConfigModel {
  final bool allowWorkerSelfAssignment;
  final int maxActiveTasksPerWorker;

  const SystemConfigModel({
    this.allowWorkerSelfAssignment = true,
    this.maxActiveTasksPerWorker = 8,
  });

  factory SystemConfigModel.fromJson(Map<String, dynamic> json) {
    return SystemConfigModel(
      allowWorkerSelfAssignment: json['allowWorkerSelfAssignment'] ?? true,
      maxActiveTasksPerWorker: (json['maxActiveTasksPerWorker'] as num?)?.toInt() ?? 8,
    );
  }

  Map<String, dynamic> toJson() => {
        'allowWorkerSelfAssignment': allowWorkerSelfAssignment,
        'maxActiveTasksPerWorker': maxActiveTasksPerWorker,
      };
}
