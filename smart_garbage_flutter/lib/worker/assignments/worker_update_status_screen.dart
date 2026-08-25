import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme.dart';
import '../../shared/components/app_card.dart';
import '../../shared/components/buttons.dart';
import '../../shared/components/status_badge.dart';
import '../../shared/components/section_header.dart';
import '../../shared/models/complaint_model.dart';
import '../../shared/providers/complaint_provider.dart';
import '../cleaning_proof/cleaning_verification_screen.dart';

class WorkerUpdateStatusScreen extends ConsumerStatefulWidget {
  final ComplaintModel complaint;

  const WorkerUpdateStatusScreen({super.key, required this.complaint});

  @override
  ConsumerState<WorkerUpdateStatusScreen> createState() => _WorkerUpdateStatusScreenState();
}

class _WorkerUpdateStatusScreenState extends ConsumerState<WorkerUpdateStatusScreen> {
  late String _currentStatus;
  bool _isUpdating = false;

  final List<String> _statusOptions = ['Assigned', 'In Progress', 'Cleaning'];

  @override
  void initState() {
    super.initState();
    _currentStatus = widget.complaint.status;
  }

  Future<void> _updateStatus() async {
    if (_currentStatus == widget.complaint.status) {
      Navigator.pop(context);
      return;
    }

    setState(() => _isUpdating = true);
    try {
      await ref.read(complaintListProvider.notifier).updateStatus(widget.complaint.id, _currentStatus);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Status updated successfully!'), backgroundColor: AppTheme.primary),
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
      if (mounted) setState(() => _isUpdating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text(
          'Update Assignment Status',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: AppTheme.onBackground),
        ),
        backgroundColor: AppTheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 1,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: AppTheme.onBackground),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Image
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.network(
                widget.complaint.imageUrl,
                height: 200,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Container(
                  height: 200,
                  color: AppTheme.surfaceVariant,
                  child: const Center(child: Icon(Icons.broken_image_rounded, size: 48, color: Colors.grey)),
                ),
              ),
            ),
            const SizedBox(height: 20),
            
            AppCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.complaint.category, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.onBackground)),
                  const SizedBox(height: 6),
                  Text(widget.complaint.description, style: TextStyle(color: AppTheme.onSurface.withValues(alpha: 0.85), height: 1.4, fontSize: 14)),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      const Icon(Icons.location_on_outlined, color: AppTheme.primary, size: 18),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          widget.complaint.address.isNotEmpty ? widget.complaint.address : 'Location details available',
                          style: TextStyle(fontSize: 12, color: AppTheme.onSurface.withValues(alpha: 0.7), fontWeight: FontWeight.w500),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            
            const SectionHeader(title: 'Update Progress', subtitle: 'Select the current status of your task'),
            const SizedBox(height: 12),
            
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
              child: Column(
                children: _statusOptions.map((status) {
                  final isSelected = _currentStatus == status;
                  return Container(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    decoration: BoxDecoration(
                      color: isSelected ? AppTheme.primary.withValues(alpha: 0.05) : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected ? AppTheme.primary.withValues(alpha: 0.2) : Colors.transparent,
                      ),
                    ),
                    child: RadioListTile<String>(
                      title: Text(status, style: TextStyle(fontWeight: isSelected ? FontWeight.bold : FontWeight.w600, color: AppTheme.onBackground, fontSize: 14)),
                      value: status,
                      groupValue: _currentStatus,
                      activeColor: AppTheme.primary,
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => _currentStatus = value);
                        }
                      },
                      secondary: StatusBadge(text: status),
                    ),
                  );
                }).toList(),
              ),
            ),
            
            const SizedBox(height: 24),
            PrimaryButton(
              text: 'Save Status Update',
              onPressed: _updateStatus,
              isLoading: _isUpdating,
              icon: Icons.save_rounded,
            ),
            
            const SizedBox(height: 24),
            
            // Go to AI Verification
            const SectionHeader(title: 'AI Verification', subtitle: 'Required to mark as Resolved'),
            const SizedBox(height: 12),
            SizedBox(
              height: 48,
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => CleaningVerificationScreen(complaint: widget.complaint),
                    ),
                  );
                },
                icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                label: const Text('Start AI Cleaning Verification', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.primary,
                  side: const BorderSide(color: AppTheme.primary, width: 1.5),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

