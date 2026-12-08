import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme.dart';
import '../../../core/api_client.dart';
import '../../../shared/components/app_card.dart';
import '../../../shared/providers/system_config_provider.dart';
import '../providers/admin_release_provider.dart';

class ReassignWorkerModal extends ConsumerStatefulWidget {
  final String taskId;
  final String taskType;
  final String taskTitle;
  final String currentWorkerName;

  const ReassignWorkerModal({
    super.key,
    required this.taskId,
    required this.taskType,
    required this.taskTitle,
    required this.currentWorkerName,
  });

  static Future<bool?> show(
    BuildContext context, {
    required String taskId,
    required String taskType,
    required String taskTitle,
    required String currentWorkerName,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ReassignWorkerModal(
        taskId: taskId,
        taskType: taskType,
        taskTitle: taskTitle,
        currentWorkerName: currentWorkerName,
      ),
    );
  }

  @override
  ConsumerState<ReassignWorkerModal> createState() => _ReassignWorkerModalState();
}

class _ReassignWorkerModalState extends ConsumerState<ReassignWorkerModal> {
  List<dynamic> _workers = [];
  bool _isLoadingWorkers = true;
  String? _error;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _fetchWorkers();
  }

  Future<void> _fetchWorkers() async {
    try {
      final dio = ref.read(apiClientProvider);
      final response = await dio.get('/api/users', queryParameters: {'role': 'worker'});
      final List data = response.data['users'] ?? [];
      if (mounted) {
        setState(() {
          _workers = data;
          _isLoadingWorkers = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _isLoadingWorkers = false;
        });
      }
    }
  }

  Future<void> _confirmAndReassign(Map<String, dynamic> worker) async {
    final workerName = worker['name'] ?? 'Worker';
    final workerId = worker['id'] ?? worker['_id'];

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Reassign Assignment?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Are you sure you want to reassign this task?',
              style: TextStyle(fontSize: 13, color: AppTheme.onSurface.withValues(alpha: 0.8)),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.background,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.surfaceVariant),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text('FROM: ', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.error)),
                      Expanded(
                        child: Text(
                          widget.currentWorkerName.isNotEmpty ? widget.currentWorkerName : 'Previous Worker',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Text('TO:     ', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.primary)),
                      Expanded(
                        child: Text(
                          workerName,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.primary),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Confirm Reassignment'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() {
      _isSubmitting = true;
    });

    try {
      await ref.read(adminReleaseProvider.notifier).reassignTask(
            widget.taskId,
            widget.taskType,
            workerId.toString(),
          );

      if (mounted) {
        Navigator.of(context).pop(true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Task reassigned successfully to $workerName'),
            backgroundColor: AppTheme.success,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', '')),
            backgroundColor: AppTheme.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final config = ref.watch(systemConfigProvider).value;
    final maxCapacity = config?.maxActiveTasksPerWorker ?? 10;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      decoration: const BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Handle bar
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppTheme.onSurface.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Header
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.person_add_alt_1_rounded, color: AppTheme.primary, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Reassign Task',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.onBackground),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Select an active worker with available capacity (< $maxCapacity tasks).',
                      style: TextStyle(fontSize: 12, color: AppTheme.onSurface.withValues(alpha: 0.7)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(),
          const SizedBox(height: 10),

          // Worker list
          if (_isLoadingWorkers)
            const Padding(
              padding: EdgeInsets.all(32.0),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null)
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Center(child: Text(_error!, style: const TextStyle(color: AppTheme.error))),
            )
          else if (_workers.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32.0),
              child: Center(child: Text('No active workers available for reassignment.')),
            )
          else
            Expanded(
              child: ListView.separated(
                itemCount: _workers.length,
                separatorBuilder: (ctx, i) => const SizedBox(height: 10),
                itemBuilder: (ctx, index) {
                  final w = _workers[index];
                  final name = w['name'] ?? 'Worker';
                  final email = w['email'] ?? '';
                  final activeCount = (w['assignedComplaintCount'] ?? 0) + (w['assignedGvpCount'] ?? 0);
                  final isAtCapacity = activeCount >= maxCapacity;
                  final workload = w['workload'] ?? (activeCount >= (maxCapacity * 0.8).round() ? 'HIGH' : (activeCount >= (maxCapacity * 0.4).round() ? 'MEDIUM' : 'LOW'));

                  Color workloadColor = AppTheme.success;
                  if (workload == 'HIGH' || isAtCapacity) {
                    workloadColor = AppTheme.error;
                  } else if (workload == 'MEDIUM') {
                    workloadColor = AppTheme.warning;
                  }

                  return AppCard(
                    padding: const EdgeInsets.all(14),
                    onTap: (isAtCapacity || _isSubmitting) ? null : () => _confirmAndReassign(w),
                    color: isAtCapacity ? AppTheme.background.withValues(alpha: 0.5) : AppTheme.surface,
                    child: Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: isAtCapacity ? Colors.grey[300] : AppTheme.primary.withValues(alpha: 0.1),
                          child: Icon(
                            Icons.person,
                            color: isAtCapacity ? Colors.grey[600] : AppTheme.primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      name,
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                        color: isAtCapacity ? Colors.grey : AppTheme.onBackground,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: workloadColor.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: workloadColor.withValues(alpha: 0.3)),
                                    ),
                                    child: Text(
                                      isAtCapacity ? 'At Capacity' : '$activeCount / $maxCapacity Active',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: workloadColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                email,
                                style: TextStyle(fontSize: 12, color: AppTheme.onSurface.withValues(alpha: 0.6)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
