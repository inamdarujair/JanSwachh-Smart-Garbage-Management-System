import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme.dart';
import '../../shared/components/app_card.dart';
import '../complaints/admin_assign_worker_screen.dart';
import '../../shared/models/complaint_model.dart';
import 'cctv_guard.dart';
import 'models/cctv_models.dart';
import 'providers/cctv_provider.dart';

class CctvIncidentDetailScreen extends ConsumerStatefulWidget {
  final CctvIncidentItem incident;

  const CctvIncidentDetailScreen({super.key, required this.incident});

  @override
  ConsumerState<CctvIncidentDetailScreen> createState() => _CctvIncidentDetailScreenState();
}

class _CctvIncidentDetailScreenState extends ConsumerState<CctvIncidentDetailScreen> {
  late CctvIncidentItem _currentIncident;
  bool _isActionLoading = false;

  @override
  void initState() {
    super.initState();
    _currentIncident = widget.incident;
  }

  void _showApprovalDialog() {
    String selectedPriority = 'Medium';
    final notesController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDlgState) => AlertDialog(
          backgroundColor: AppTheme.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.check_circle_outline_rounded, color: AppTheme.primary),
              SizedBox(width: 8),
              Text('Approve & Link Complaint', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'This will verify the incident and create a traceable complaint draft in the complaint system.',
                  style: TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 12),
                const Text('Complaint Priority:', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  initialValue: selectedPriority,
                  decoration: InputDecoration(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    fillColor: AppTheme.surfaceVariant,
                    filled: true,
                  ),
                  items: const [
                    DropdownMenuItem(value: 'Low', child: Text('Low Priority')),
                    DropdownMenuItem(value: 'Medium', child: Text('Medium Priority')),
                    DropdownMenuItem(value: 'High', child: Text('High Priority')),
                  ],
                  onChanged: (val) {
                    if (val != null) setDlgState(() => selectedPriority = val);
                  },
                ),
                const SizedBox(height: 12),
                const Text('Audit Notes (Optional):', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                const SizedBox(height: 6),
                TextField(
                  controller: notesController,
                  decoration: InputDecoration(
                    hintText: 'Enter observation or site notes...',
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    fillColor: AppTheme.surfaceVariant,
                    filled: true,
                  ),
                  maxLines: 2,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(ctx);
                final messenger = ScaffoldMessenger.of(context);
                final nav = Navigator.of(context);
                setState(() => _isActionLoading = true);
                try {
                  await ref.read(cctvProvider.notifier).reviewIncident(
                        _currentIncident.groupId,
                        reviewStatus: 'APPROVED',
                        createComplaint: true,
                        priority: selectedPriority,
                        notes: notesController.text.trim().isNotEmpty ? notesController.text.trim() : null,
                      );
                  if (mounted) {
                    messenger.showSnackBar(
                      const SnackBar(
                        content: Text('Incident Approved & linked to Complaint Draft!'),
                        backgroundColor: AppTheme.primary,
                      ),
                    );
                    nav.pop();
                  }
                } catch (e) {
                  if (mounted) {
                    messenger.showSnackBar(
                      SnackBar(content: Text('Approval failed: $e'), backgroundColor: AppTheme.error),
                    );
                  }
                } finally {
                  if (mounted) setState(() => _isActionLoading = false);
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.white,
              ),
              child: const Text('Confirm & Link'),
            ),
          ],
        ),
      ),
    );
  }

  void _showDismissDialog() {
    final notesController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.cancel_outlined, color: AppTheme.error),
            SizedBox(width: 8),
            Text('Dismiss Incident', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Mark this incident as dismissed/false-positive. No complaint draft will be created.',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 12),
            const Text('Dismissal Reason (Optional):', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
            const SizedBox(height: 6),
            TextField(
              controller: notesController,
              decoration: InputDecoration(
                hintText: 'e.g. Authorized maintenance, shadow, non-waste...',
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                fillColor: AppTheme.surfaceVariant,
                filled: true,
              ),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              final messenger = ScaffoldMessenger.of(context);
              final nav = Navigator.of(context);
              setState(() => _isActionLoading = true);
              try {
                await ref.read(cctvProvider.notifier).reviewIncident(
                      _currentIncident.groupId,
                      reviewStatus: 'REJECTED',
                      notes: notesController.text.trim().isNotEmpty ? notesController.text.trim() : 'Dismissed by Admin',
                    );
                if (mounted) {
                  messenger.showSnackBar(
                    const SnackBar(content: Text('Incident dismissed.')),
                  );
                  nav.pop();
                }
              } catch (e) {
                if (mounted) {
                  messenger.showSnackBar(
                    SnackBar(content: Text('Dismiss failed: $e'), backgroundColor: AppTheme.error),
                  );
                }
              } finally {
                if (mounted) setState(() => _isActionLoading = false);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.error,
              foregroundColor: Colors.white,
            ),
            child: const Text('Dismiss Incident'),
          ),
        ],
      ),
    );
  }

  void _navigateToLinkedComplaint() {
    if (_currentIncident.linkedComplaint != null) {
      final complaintModel = ComplaintModel.fromJson(_currentIncident.linkedComplaint!);
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => AdminAssignWorkerScreen(complaint: complaintModel),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Linked Complaint ID: ${_currentIncident.linkedComplaintId ?? "Draft"}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isApproved = _currentIncident.reviewStatus == 'APPROVED';
    final isRejected = _currentIncident.reviewStatus == 'REJECTED';
    final hasComplaint = _currentIncident.linkedComplaintId != null || _currentIncident.complaintStatus == 'CREATED';

    return AdminCctvGuard(
      child: Scaffold(
        backgroundColor: AppTheme.background,
        appBar: AppBar(
          backgroundColor: AppTheme.surface,
          title: Text(
            _currentIncident.groupId,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          actions: [
            if (hasComplaint)
              IconButton(
                icon: const Icon(Icons.assignment_outlined, color: AppTheme.primary),
                tooltip: 'Open Linked Complaint',
                onPressed: _navigateToLinkedComplaint,
              ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Status & Category Header Card
            AppCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: AppTheme.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(_currentIncident.category.icon, size: 16, color: AppTheme.primary),
                            const SizedBox(width: 6),
                            Text(
                              _currentIncident.category.label,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.primary),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: isApproved
                              ? AppTheme.primary.withValues(alpha: 0.15)
                              : (isRejected ? AppTheme.error.withValues(alpha: 0.15) : AppTheme.warning.withValues(alpha: 0.15)),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          isApproved ? 'Approved' : (isRejected ? 'Dismissed' : 'Pending Review'),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            color: isApproved ? AppTheme.primary : (isRejected ? AppTheme.error : AppTheme.warning),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      const Icon(Icons.videocam_rounded, size: 16, color: AppTheme.secondary),
                      const SizedBox(width: 6),
                      Text('Camera: ${_currentIncident.cameraSourceName}', style: const TextStyle(fontWeight: FontWeight.w600)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.timer_rounded, size: 16, color: AppTheme.onSurface),
                      const SizedBox(width: 6),
                      Text('Time Span: ${_currentIncident.timeSpan} (${_currentIncident.detectionCount} frames)'),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.analytics_outlined, size: 16, color: AppTheme.onSurface),
                      const SizedBox(width: 6),
                      Text('Peak Confidence: ${(_currentIncident.peakConfidence * 100).toInt()}%'),
                    ],
                  ),
                  if (_currentIncident.associatedGvpAddress != null) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.location_on_outlined, size: 16, color: AppTheme.primary),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'GVP: ${_currentIncident.associatedGvpAddress}',
                            style: const TextStyle(color: AppTheme.primary, fontWeight: FontWeight.w500),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Linked Complaint Section
            if (hasComplaint) ...[
              AppCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.assignment_turned_in_rounded, color: AppTheme.primary, size: 20),
                        const SizedBox(width: 8),
                        const Text(
                          'Linked Complaint Record',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppTheme.primary.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'Traceable Draft',
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppTheme.primary),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Complaint ID: ${_currentIncident.linkedComplaintId ?? "Created"}',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _navigateToLinkedComplaint,
                        icon: const Icon(Icons.open_in_new_rounded, size: 16),
                        label: const Text('Open in Complaint Manager'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Child Detections Timeline Header
            const Text(
              'Chronological Frame Detections',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const SizedBox(height: 8),

            if (_currentIncident.frameDetections.isEmpty) ...[
              AppCard(
                padding: const EdgeInsets.all(20),
                child: Center(
                  child: Text(
                    '${_currentIncident.detectionCount} frame detections recorded across ${_currentIncident.timeSpan}.',
                    style: TextStyle(color: AppTheme.onSurface.withValues(alpha: 0.7)),
                  ),
                ),
              ),
            ] else ...[
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _currentIncident.frameDetections.length,
                separatorBuilder: (context, index) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final frame = _currentIncident.frameDetections[index];
                  return AppCard(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: Container(
                            width: 44,
                            height: 44,
                            color: AppTheme.surfaceVariant,
                            child: const Icon(Icons.image_outlined, color: Colors.grey, size: 20),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Frame @ ${frame.videoTimestamp}',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Confidence: ${((frame.confidencePlaceholder ?? 0.8) * 100).toInt()}%',
                                style: TextStyle(fontSize: 11, color: AppTheme.onSurface.withValues(alpha: 0.8)),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppTheme.surfaceVariant,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'Frame #${index + 1}',
                            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],

            const SizedBox(height: 24),
          ],
        ),
        bottomNavigationBar: (!isApproved && !isRejected && !hasComplaint)
            ? Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 10,
                      offset: const Offset(0, -2),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _isActionLoading ? null : _showDismissDialog,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.error,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: const Text('Dismiss Incident'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton(
                        onPressed: _isActionLoading ? null : _showApprovalDialog,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: _isActionLoading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                              )
                            : const Text('Approve & Link Complaint', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
              )
            : null,
      ),
    );
  }
}
