import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme.dart';
import '../../../shared/components/status_badge.dart';
import '../../../shared/components/app_card.dart';
import '../providers/admin_release_provider.dart';
import 'reassign_worker_modal.dart';

class ReleasedAssignmentDetailDialog extends ConsumerStatefulWidget {
  final Map<String, dynamic> item;

  const ReleasedAssignmentDetailDialog({super.key, required this.item});

  static Future<void> show(BuildContext context, Map<String, dynamic> item) {
    return showDialog(
      context: context,
      builder: (ctx) => ReleasedAssignmentDetailDialog(item: item),
    );
  }

  @override
  ConsumerState<ReleasedAssignmentDetailDialog> createState() => _ReleasedAssignmentDetailDialogState();
}

class _ReleasedAssignmentDetailDialogState extends ConsumerState<ReleasedAssignmentDetailDialog> {
  bool _isLoading = false;

  Future<void> _handleApprove() async {
    setState(() => _isLoading = true);
    try {
      final taskId = widget.item['id'] ?? widget.item['assignmentId'];
      final type = widget.item['type'] ?? 'COMPLAINT';

      await ref.read(adminReleaseProvider.notifier).reviewRelease(
            taskId,
            type,
            action: 'APPROVE',
          );

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Release approved successfully'),
            backgroundColor: AppTheme.success,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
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

  Future<void> _handleReject() async {
    final reasonController = TextEditingController();

    final rejectConfirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final isEnabled = reasonController.text.trim().isNotEmpty;
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: const Text('Reject Release'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Provide a reason for rejecting this release request.',
                    style: TextStyle(fontSize: 13, color: AppTheme.onSurface.withValues(alpha: 0.7)),
                  ),
                  const SizedBox(height: 12),
                  const Text('Reason *', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: reasonController,
                    maxLines: 3,
                    onChanged: (_) => setDialogState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Enter reason for rejection...',
                      hintStyle: TextStyle(fontSize: 12, color: AppTheme.onSurface.withValues(alpha: 0.5)),
                      contentPadding: const EdgeInsets.all(12),
                      fillColor: AppTheme.background,
                      filled: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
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
                  onPressed: isEnabled ? () => Navigator.pop(ctx, true) : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.error,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Text('Reject Release'),
                ),
              ],
            );
          },
        );
      },
    );

    if (rejectConfirmed != true) return;

    setState(() => _isLoading = true);
    try {
      final taskId = widget.item['id'] ?? widget.item['assignmentId'];
      final type = widget.item['type'] ?? 'COMPLAINT';

      await ref.read(adminReleaseProvider.notifier).reviewRelease(
            taskId,
            type,
            action: 'REJECT',
            reason: reasonController.text.trim(),
          );

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Release rejected'),
            backgroundColor: AppTheme.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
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
    final item = widget.item;
    final id = item['id'] ?? item['assignmentId'] ?? '';
    final type = item['type'] ?? 'COMPLAINT';
    final title = item['title'] ?? 'Assignment';
    final address = item['address'] ?? 'Location available';
    final releasedBy = item['releasedBy'];
    final workerName = (releasedBy is Map) ? (releasedBy['name'] ?? 'Worker') : 'Worker';
    final workerEmail = (releasedBy is Map) ? (releasedBy['email'] ?? '') : '';
    final reason = item['reason'] ?? 'Not specified';
    final details = item['details'] ?? '';
    final releasedAtRaw = item['releasedAt'];
    final releasedAt = releasedAtRaw != null ? DateTime.tryParse(releasedAtRaw.toString()) : null;
    final previousStatus = item['previousStatus'] ?? 'Assigned';
    final currentStatus = item['currentStatus'] ?? 'Submitted';
    final reviewStatus = (item['reviewStatus'] ?? 'UNDER_REVIEW').toString().toUpperCase().replaceAll(' ', '_');

    final formattedTime = releasedAt != null
        ? '${releasedAt.day}/${releasedAt.month}/${releasedAt.year} • ${releasedAt.hour.toString().padLeft(2, '0')}:${releasedAt.minute.toString().padLeft(2, '0')}'
        : 'Recently';

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: AppTheme.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Container(
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Dialog Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Released Assignment Details',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppTheme.onBackground),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const Divider(),
              const SizedBox(height: 10),

              // 1. ASSIGNMENT SECTION
              _sectionTitle('ASSIGNMENT'),
              const SizedBox(height: 6),
              _detailRow('ID', id),
              _detailRow('Type', type == 'COMPLAINT' ? 'Complaint Assignment' : 'GVP Hotspot Task'),
              _detailRow('Issue / Spot', title),
              _detailRow('Address', address),
              const SizedBox(height: 14),

              // 2. WORKER SECTION
              _sectionTitle('WORKER'),
              const SizedBox(height: 6),
              _detailRow('Worker Name', workerName),
              if (workerEmail.isNotEmpty) _detailRow('Worker Contact', workerEmail),
              const SizedBox(height: 14),

              // 3. RELEASE SECTION
              _sectionTitle('RELEASE'),
              const SizedBox(height: 6),
              _detailRow('Reason', reason, highlight: true),
              if (details.toString().trim().isNotEmpty) _detailRow('Additional Details', details),
              _detailRow('Released Date/Time', formattedTime),
              const SizedBox(height: 14),

              // 4. STATUS SECTION
              _sectionTitle('STATUS'),
              const SizedBox(height: 6),
              _detailRow('Previous Status', previousStatus),
              _detailRow('Current Status', currentStatus),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Review Status', style: TextStyle(fontSize: 12, color: Colors.grey)),
                  StatusBadge(
                    text: reviewStatus.replaceAll('_', ' '),
                    type: reviewStatus == 'APPROVED'
                        ? BadgeType.success
                        : (reviewStatus == 'REJECTED' ? BadgeType.error : BadgeType.warning),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // 5. HISTORY TIMELINE SECTION
              _sectionTitle('HISTORY TIMELINE'),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.background,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.surfaceVariant),
                ),
                child: Column(
                  children: [
                    _timelineTile('Assigned to worker', true),
                    _timelineTile('Worker received assignment', true),
                    _timelineTile('Worker released assignment ($reason)', true),
                    _timelineTile(
                      'Admin Review: ${reviewStatus.replaceAll('_', ' ')}',
                      reviewStatus != 'UNDER_REVIEW',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // 6. ACTION BUTTONS
              if (_isLoading)
                const Center(child: CircularProgressIndicator())
              else ...[
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _handleApprove,
                        icon: const Icon(Icons.check_circle_outline_rounded, size: 16, color: AppTheme.success),
                        label: const Text('Approve', style: TextStyle(color: AppTheme.success, fontWeight: FontWeight.bold, fontSize: 12)),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: AppTheme.success),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _handleReject,
                        icon: const Icon(Icons.cancel_outlined, size: 16, color: AppTheme.error),
                        label: const Text('Reject', style: TextStyle(color: AppTheme.error, fontWeight: FontWeight.bold, fontSize: 12)),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: AppTheme.error),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      Navigator.of(context).pop();
                      await ReassignWorkerModal.show(
                        context,
                        taskId: id,
                        taskType: type,
                        taskTitle: title,
                        currentWorkerName: workerName,
                      );
                    },
                    icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                    label: const Text('Reassign Task', style: TextStyle(fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.primary, letterSpacing: 0.8),
    );
  }

  Widget _detailRow(String label, String value, {bool highlight = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 12, color: AppTheme.onSurface.withValues(alpha: 0.6))),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: highlight ? FontWeight.bold : FontWeight.w600,
                color: highlight ? AppTheme.error : AppTheme.onBackground,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _timelineTile(String title, bool isDone) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        children: [
          Icon(
            isDone ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
            size: 16,
            color: isDone ? AppTheme.primary : Colors.grey,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isDone ? FontWeight.w600 : FontWeight.normal,
                color: isDone ? AppTheme.onBackground : Colors.grey,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
