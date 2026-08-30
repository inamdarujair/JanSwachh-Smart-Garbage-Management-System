import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme.dart';
import '../../core/auth_provider.dart';
import '../../shared/providers/complaint_provider.dart';
import '../../shared/providers/gvp_provider.dart';
import '../../shared/providers/available_tasks_provider.dart';

class ReleaseAssignmentModal extends ConsumerStatefulWidget {
  final String taskId;
  final String taskType; // 'COMPLAINT' or 'GVP'
  final String title;

  const ReleaseAssignmentModal({
    super.key,
    required this.taskId,
    required this.taskType,
    required this.title,
  });

  static Future<bool?> show(
    BuildContext context, {
    required String taskId,
    required String taskType,
    required String title,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ReleaseAssignmentModal(
        taskId: taskId,
        taskType: taskType,
        title: title,
      ),
    );
  }

  @override
  ConsumerState<ReleaseAssignmentModal> createState() => _ReleaseAssignmentModalState();
}

class _ReleaseAssignmentModalState extends ConsumerState<ReleaseAssignmentModal> {
  String? _selectedReason;
  final TextEditingController _detailsController = TextEditingController();
  bool _isLoading = false;

  final List<String> _reasons = const [
    'Vehicle / equipment unavailable',
    'Too far from current location',
    'Safety concern',
    'Workload too high',
    'Personal emergency',
    'Incorrect assignment',
    'Other',
  ];

  @override
  void dispose() {
    _detailsController.dispose();
    super.dispose();
  }

  bool get _isConfirmEnabled {
    if (_isLoading || _selectedReason == null) return false;
    if (_selectedReason == 'Other') {
      return _detailsController.text.trim().isNotEmpty;
    }
    return true;
  }

  Future<void> _handleRelease() async {
    if (!_isConfirmEnabled) return;

    setState(() {
      _isLoading = true;
    });

    final reason = _selectedReason!;
    final details = _detailsController.text.trim();

    try {
      if (widget.taskType == 'COMPLAINT') {
        await ref.read(complaintListProvider.notifier).releaseComplaint(
              widget.taskId,
              reason: reason,
              details: details.isNotEmpty ? details : null,
            );
      } else {
        await ref.read(gvpListProvider.notifier).releaseGVP(
              widget.taskId,
              reason: reason,
              details: details.isNotEmpty ? details : null,
            );
      }

      // Refresh all state providers
      ref.read(availableComplaintsProvider.notifier).fetchAvailableComplaints();
      ref.read(availableGvpsProvider.notifier).fetchAvailableGVPs();
      ref.read(authProvider.notifier).checkAuth();

      if (mounted) {
        Navigator.of(context).pop(true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Assignment released successfully'),
            backgroundColor: AppTheme.success,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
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

    return Container(
      decoration: const BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(24, 20, 24, 24 + bottomInset),
      child: SingleChildScrollView(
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
            const SizedBox(height: 18),

            // Header Icon & Title
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.error.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.assignment_return_rounded,
                    color: AppTheme.error,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Release this assignment?',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.onBackground,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Tell us why you cannot complete this task so it can be reassigned.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.onSurface.withValues(alpha: 0.7),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 12),

            // Task info badge
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppTheme.background,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.surfaceVariant),
              ),
              child: Row(
                children: [
                  Icon(
                    widget.taskType == 'COMPLAINT' ? Icons.report_problem_rounded : Icons.location_on_rounded,
                    size: 16,
                    color: AppTheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Target: ${widget.title}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.onBackground,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Mandatory Reason Section Label
            Row(
              children: const [
                Text(
                  'Reason ',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: AppTheme.onBackground,
                  ),
                ),
                Text(
                  '*',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: AppTheme.error,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Predefined Options Radio list
            ..._reasons.map((reason) {
              final isSelected = _selectedReason == reason;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: InkWell(
                  onTap: () {
                    setState(() {
                      _selectedReason = reason;
                    });
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: isSelected ? AppTheme.primary.withValues(alpha: 0.08) : AppTheme.background,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected ? AppTheme.primary : AppTheme.surfaceVariant,
                        width: isSelected ? 1.5 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isSelected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                          size: 18,
                          color: isSelected ? AppTheme.primary : AppTheme.onSurface.withValues(alpha: 0.5),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            reason,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                              color: isSelected ? AppTheme.primary : AppTheme.onBackground,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),

            // Additional details text field if "Other" is selected
            if (_selectedReason == 'Other') ...[
              const SizedBox(height: 8),
              const Text(
                'Additional details *',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: AppTheme.onBackground,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _detailsController,
                maxLines: 3,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Please describe why you cannot complete this assignment...',
                  hintStyle: TextStyle(fontSize: 12, color: AppTheme.onSurface.withValues(alpha: 0.5)),
                  contentPadding: const EdgeInsets.all(12),
                  fillColor: AppTheme.background,
                  filled: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppTheme.surfaceVariant),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppTheme.primary, width: 1.5),
                  ),
                ),
              ),
            ],

            const SizedBox(height: 24),

            // Action buttons: [ Keep Assignment ] and [ Confirm Release ]
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _isLoading ? null : () => Navigator.of(context).pop(false),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text('Keep Assignment'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _isConfirmEnabled ? _handleRelease : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.error,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: AppTheme.error.withValues(alpha: 0.3),
                      disabledForegroundColor: Colors.white70,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      elevation: _isConfirmEnabled ? 2 : 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          )
                        : const Text(
                            'Confirm Release',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
