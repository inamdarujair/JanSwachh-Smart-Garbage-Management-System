import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme.dart';
import '../../shared/components/app_card.dart';
import '../../shared/components/buttons.dart';
import '../../shared/components/status_badge.dart';
import '../../shared/components/section_header.dart';
import '../../shared/models/complaint_model.dart';
import '../../shared/api/users_api.dart';
import '../../shared/providers/complaint_provider.dart';
import '../../shared/providers/verification_provider.dart';

class AdminAssignWorkerScreen extends ConsumerStatefulWidget {
  final ComplaintModel complaint;

  const AdminAssignWorkerScreen({super.key, required this.complaint});

  @override
  ConsumerState<AdminAssignWorkerScreen> createState() => _AdminAssignWorkerScreenState();
}

class _AdminAssignWorkerScreenState extends ConsumerState<AdminAssignWorkerScreen> {
  String? _selectedWorkerId;
  bool _isAssigning = false;
  bool _isReviewing = false;

  Future<void> _submitManualReview(String verificationId, String decision) async {
    setState(() => _isReviewing = true);
    try {
      await ref.read(verificationProvider(widget.complaint.id).notifier).manualReview(
            verificationId: verificationId,
            decision: decision,
            note: decision == 'approve' ? 'Approved manually by admin' : 'Rejected manually by admin',
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(decision == 'approve' ? 'Verification approved & complaint resolved.' : 'Verification rejected.'),
            backgroundColor: decision == 'approve' ? AppTheme.success : AppTheme.error,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceAll('Exception: ', '')), backgroundColor: AppTheme.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isReviewing = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _selectedWorkerId = widget.complaint.assignedWorkerId;
  }

  BadgeType _workloadBadgeType(String workload) {
    switch (workload.toUpperCase()) {
      case 'HIGH':
        return BadgeType.error;
      case 'MEDIUM':
        return BadgeType.warning;
      case 'LOW':
      default:
        return BadgeType.success;
    }
  }

  Future<void> _assignWorker() async {
    if (_selectedWorkerId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a worker first')),
      );
      return;
    }

    setState(() => _isAssigning = true);
    try {
      await ref.read(complaintListProvider.notifier).assignWorker(widget.complaint.id, _selectedWorkerId!);
      // Refresh workers list so assignment count updates dynamically
      // ignore: unused_result
      ref.refresh(workerListProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Worker assigned successfully!'), backgroundColor: AppTheme.primary),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isAssigning = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final workersAsync = ref.watch(workerListProvider);

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text('Assign Worker'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Complaint Summary Card
            AppCard(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(
                      widget.complaint.imageUrl,
                      width: 80,
                      height: 80,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => Container(
                        width: 80,
                        height: 80,
                        color: Colors.grey[200],
                        child: const Icon(Icons.broken_image, color: Colors.grey),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(widget.complaint.category, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                            ),
                            if (widget.complaint.isCctv)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppTheme.secondary.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: const Text(
                                  'CCTV SOURCE',
                                  style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: AppTheme.secondary),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(widget.complaint.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppTheme.onSurface)),
                        if (widget.complaint.isCctv && widget.complaint.cctvCameraSource != null) ...[
                          const SizedBox(height: 4),
                          Text('Camera: ${widget.complaint.cctvCameraSource}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.primary)),
                        ],
                        const SizedBox(height: 8),
                        StatusBadge(text: widget.complaint.status),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),
            
            if (widget.complaint.status == 'Resolved' || widget.complaint.status == 'Cleaning') ...[
              ref.watch(verificationProvider(widget.complaint.id)).when(
                data: (verification) {
                  if (verification == null) return const SizedBox.shrink();
                  
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 32.0),
                    child: AppCard(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SectionHeader(title: 'AI Verification Result'),
                          const SizedBox(height: 16),
                          
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: Image.network(verification.beforeImageUrl, height: 100, fit: BoxFit.cover),
                                    ),
                                    const SizedBox(height: 4),
                                    const Text('Before', style: TextStyle(fontWeight: FontWeight.bold)),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  children: [
                                    if (verification.afterImageUrl != 'pending')
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: Image.network(verification.afterImageUrl, height: 100, fit: BoxFit.cover),
                                      )
                                    else
                                      Container(
                                        height: 100,
                                        color: Colors.grey[200],
                                        child: const Center(child: Text('Pending')),
                                      ),
                                    const SizedBox(height: 4),
                                    const Text('After', style: TextStyle(fontWeight: FontWeight.bold)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          
                          const SizedBox(height: 16),
                          
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: verification.verified
                                  ? AppTheme.success.withValues(alpha: 0.1)
                                  : (verification.needsManualReview
                                      ? AppTheme.warning.withValues(alpha: 0.1)
                                      : AppTheme.surface),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: verification.verified
                                    ? AppTheme.success
                                    : (verification.needsManualReview ? AppTheme.warning : Colors.grey.shade300),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      verification.verified
                                          ? Icons.verified
                                          : (verification.needsManualReview ? Icons.rate_review_rounded : Icons.pending),
                                      color: verification.verified
                                          ? AppTheme.success
                                          : (verification.needsManualReview ? AppTheme.warning : AppTheme.onSurface),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        verification.verified
                                            ? 'Verified by AI'
                                            : (verification.needsManualReview
                                                ? 'Needs Admin Review (${verification.status.toUpperCase()})'
                                                : 'Status: ${verification.status.toUpperCase()}'),
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: verification.verified
                                              ? AppTheme.success
                                              : (verification.needsManualReview ? AppTheme.warning : AppTheme.onSurface),
                                        ),
                                      ),
                                    ),
                                    if (verification.aiResult != 'pending' || verification.confidence > 0)
                                      Text('${(verification.confidence * 100).toStringAsFixed(0)}% Conf.'),
                                  ],
                                ),
                                if (verification.estimatedReductionPercentage != null) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    'Estimated Garbage Reduction: ${verification.estimatedReductionPercentage}%',
                                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                                  ),
                                ],
                                if (!verification.imagesComparable) ...[
                                  const SizedBox(height: 4),
                                  const Text(
                                    'Note: AI flagged before/after images as not reliably comparable.',
                                    style: TextStyle(fontSize: 12, color: AppTheme.error, fontWeight: FontWeight.w600),
                                  ),
                                ],
                                if (verification.beforeAnalysis.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text('Before: ${verification.beforeAnalysis}', style: const TextStyle(fontSize: 12)),
                                ],
                                if (verification.afterAnalysis.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text('After: ${verification.afterAnalysis}', style: const TextStyle(fontSize: 12)),
                                ],
                                if (verification.explanation.isNotEmpty || verification.remarks.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    verification.explanation.isNotEmpty ? verification.explanation : verification.remarks,
                                    style: const TextStyle(fontStyle: FontStyle.italic, fontSize: 12),
                                  ),
                                ],
                                if (!verification.verified && verification.afterImageUrl != 'pending') ...[
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: OutlinedButton.icon(
                                          onPressed: _isReviewing ? null : () => _submitManualReview(verification.id, 'reject'),
                                          icon: const Icon(Icons.close_rounded, size: 16, color: AppTheme.error),
                                          label: const Text('Reject', style: TextStyle(color: AppTheme.error)),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: ElevatedButton.icon(
                                          onPressed: _isReviewing ? null : () => _submitManualReview(verification.id, 'approve'),
                                          icon: const Icon(Icons.check_rounded, size: 16),
                                          label: const Text('Approve'),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: AppTheme.success,
                                            foregroundColor: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, __) => const SizedBox.shrink(),
              ),
            ],
            
            const SectionHeader(title: 'Select Worker', subtitle: 'Assign someone to handle this issue'),
            const SizedBox(height: 16),

            workersAsync.when(
              data: (workers) {
                if (workers.isEmpty) {
                  return const AppCard(
                    padding: EdgeInsets.all(24),
                    child: Center(
                      child: Text('No workers found in the system.', style: TextStyle(color: AppTheme.onSurface)),
                    ),
                  );
                }

                return ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: workers.length,
                  itemBuilder: (context, index) {
                    final worker = workers[index];
                    final exp = worker.experience > 0 ? worker.experience : 3;
                    final activeTasks = worker.pendingTaskCount + worker.inProgressTaskCount;
                    
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12.0),
                      child: AppCard(
                        padding: const EdgeInsets.all(8),
                        child: InkWell(
                          onTap: () => setState(() => _selectedWorkerId = worker.id),
                          child: Padding(
                            padding: const EdgeInsets.all(8.0),
                            child: Row(
                              children: [
                                Radio<String>(
                                  value: worker.id,
                                  groupValue: _selectedWorkerId,
                                  onChanged: (val) => setState(() => _selectedWorkerId = val),
                                  activeColor: AppTheme.primary,
                                ),
                                const SizedBox(width: 8),
                                CircleAvatar(
                                  backgroundColor: AppTheme.accent.withValues(alpha: 0.1),
                                  child: Text(
                                    worker.name.isNotEmpty ? worker.name.substring(0, 1).toUpperCase() : 'W',
                                    style: const TextStyle(color: AppTheme.accent, fontWeight: FontWeight.bold),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(worker.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                                      Text(worker.email, style: const TextStyle(color: AppTheme.onSurface, fontSize: 12)),
                                      const SizedBox(height: 4),
                                      Text(
                                        '$exp Yrs Exp • Active Tasks: $activeTasks • Completion: ${worker.completionRate}%',
                                        style: const TextStyle(fontSize: 11, color: AppTheme.secondary, fontWeight: FontWeight.w500),
                                      ),
                                    ],
                                  ),
                                ),
                                StatusBadge(text: worker.workload, type: _workloadBadgeType(worker.workload)),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => AppCard(
                padding: const EdgeInsets.all(16),
                child: Center(child: Text(err.toString(), style: const TextStyle(color: AppTheme.error))),
              ),
            ),
              
            const SizedBox(height: 32),
            PrimaryButton(
              text: 'Confirm Assignment',
              onPressed: _assignWorker,
              isLoading: _isAssigning,
              icon: Icons.assignment_ind,
            ),
          ],
        ),
      ),
    );
  }
}
