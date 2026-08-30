import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/theme.dart';
import '../../shared/components/app_card.dart';
import '../../shared/components/status_badge.dart';
import '../../shared/components/section_header.dart';
import '../../shared/models/complaint_model.dart';
import '../../shared/providers/complaint_provider.dart';
import '../../shared/api/complaint_api.dart';
import '../cleaning_proof/cleaning_verification_screen.dart';
import 'worker_update_status_screen.dart';
import 'release_assignment_modal.dart';

class WorkerAssignmentDetailScreen extends ConsumerStatefulWidget {
  final String complaintId;
  final ComplaintModel? initialComplaint;

  const WorkerAssignmentDetailScreen({
    super.key,
    required this.complaintId,
    this.initialComplaint,
  });

  @override
  ConsumerState<WorkerAssignmentDetailScreen> createState() => _WorkerAssignmentDetailScreenState();
}

class _WorkerAssignmentDetailScreenState extends ConsumerState<WorkerAssignmentDetailScreen> {
  ComplaintModel? _complaint;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    debugPrint('[WORKER FLOW] DETAIL SCREEN CREATED');
    debugPrint('[WORKER FLOW] COMPLAINT ID = ${widget.complaintId}');
    _complaint = widget.initialComplaint;
    if (_complaint != null) {
      debugPrint('[WORKER FLOW] INITIAL DATA RECEIVED: ${_complaint!.category}');
    }
    _fetchDetail();
  }

  Future<void> _fetchDetail() async {
    debugPrint('[WORKER FLOW] API REQUEST START');
    if (_complaint == null) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final api = ref.read(complaintApiProvider);
      final fetched = await api.getComplaintById(widget.complaintId);
      debugPrint('[WORKER FLOW] API RESPONSE SUCCESS');
      debugPrint('[WORKER FLOW] DETAIL DATA READY');
      if (mounted) {
        setState(() {
          _complaint = fetched;
          _isLoading = false;
          _errorMessage = null;
        });
      }
    } catch (e) {
      debugPrint('[WORKER FLOW] API RESPONSE ERROR: $e');
      if (mounted) {
        setState(() {
          _errorMessage = e.toString();
          _isLoading = false;
        });
        if (_complaint != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Unable to refresh latest details: $e'),
              action: SnackBarAction(label: 'Retry', onPressed: _fetchDetail),
            ),
          );
        }
      }
    }
  }

  Future<void> _makePhoneCall(String phoneNumber) async {
    if (phoneNumber.isEmpty) return;
    final cleanPhone = phoneNumber.replaceAll(RegExp(r'[^\d+]'), '');
    final uri = Uri.parse('tel:$cleanPhone');
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Cannot launch phone dialer for $phoneNumber')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open phone app: $e')),
        );
      }
    }
  }

  BadgeType _getSeverityBadgeType(String severity) {
    switch (severity.toLowerCase()) {
      case 'critical':
      case 'high':
        return BadgeType.error;
      case 'medium':
        return BadgeType.warning;
      case 'low':
      default:
        return BadgeType.info;
    }
  }

  @override
  Widget build(BuildContext context) {
    final complaint = _complaint;

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text('Assignment Details', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: AppTheme.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: Builder(
          builder: (context) {
            if (_isLoading && complaint == null) {
              return const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text('Loading assignment details...'),
                  ],
                ),
              );
            }

            if (_errorMessage != null && complaint == null) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: AppCard(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.error_outline_rounded, color: AppTheme.error, size: 48),
                        const SizedBox(height: 16),
                        const Text(
                          'Unable to Load Details',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _errorMessage!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.grey, fontSize: 13),
                        ),
                        const SizedBox(height: 20),
                        ElevatedButton.icon(
                          onPressed: _fetchDetail,
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Retry'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primary,
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }

            if (complaint == null) {
              return const Center(child: Text('Assignment not found.'));
            }

            return RefreshIndicator(
              onRefresh: _fetchDetail,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20.0),
                physics: const AlwaysScrollableScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Main Image Card
                    ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: Container(
                        decoration: BoxDecoration(
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.08),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Image.network(
                          complaint.imageUrl,
                          height: 230,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) => Container(
                            height: 230,
                            color: AppTheme.surfaceVariant,
                            child: const Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.broken_image_rounded, size: 48, color: Colors.grey),
                                  SizedBox(height: 8),
                                  Text('No Image Available', style: TextStyle(color: Colors.grey)),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Header Info Card
                    AppCard(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  complaint.category,
                                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppTheme.onBackground),
                                ),
                              ),
                              StatusBadge(text: complaint.status),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              StatusBadge(
                                text: '${complaint.priority.toUpperCase()} PRIORITY',
                                type: _getSeverityBadgeType(complaint.priority),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Reported By (Citizen Info) Card
                    AppCard(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SectionHeader(
                            title: 'Citizen Contact',
                            subtitle: 'Reported issue owner details',
                          ),
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppTheme.primary.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppTheme.primary.withValues(alpha: 0.15)),
                            ),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 20,
                                  backgroundColor: AppTheme.primary.withValues(alpha: 0.15),
                                  child: Text(
                                    complaint.citizenName.isNotEmpty
                                        ? complaint.citizenName.substring(0, 1).toUpperCase()
                                        : 'C',
                                    style: const TextStyle(color: AppTheme.primary, fontWeight: FontWeight.bold, fontSize: 16),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        complaint.citizenName,
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppTheme.onBackground),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        complaint.citizenPhone.isNotEmpty
                                            ? complaint.citizenPhone
                                            : 'No contact provided',
                                        style: TextStyle(fontSize: 13, color: AppTheme.onSurface.withValues(alpha: 0.7), fontWeight: FontWeight.w600),
                                      ),
                                    ],
                                  ),
                                ),
                                if (complaint.citizenPhone.isNotEmpty)
                                  ElevatedButton.icon(
                                    onPressed: () => _makePhoneCall(complaint.citizenPhone),
                                    icon: const Icon(Icons.call_rounded, size: 15),
                                    label: const Text('Call', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppTheme.primary,
                                      foregroundColor: Colors.white,
                                      minimumSize: const Size(0, 38),
                                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Description & Location Card
                    AppCard(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Description', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppTheme.onBackground)),
                          const SizedBox(height: 6),
                          Text(
                            complaint.description,
                            style: TextStyle(color: AppTheme.onSurface.withValues(alpha: 0.85), height: 1.45, fontSize: 14),
                          ),
                          const Divider(height: 28),
                          const Text('Location Details', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppTheme.onBackground)),
                          const SizedBox(height: 10),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.location_on_outlined, color: AppTheme.primary, size: 20),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  complaint.address.isNotEmpty ? complaint.address : 'Thane District',
                                  style: const TextStyle(fontSize: 14, color: AppTheme.onBackground, fontWeight: FontWeight.w500),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Icon(Icons.my_location_rounded, color: AppTheme.onSurface.withValues(alpha: 0.5), size: 16),
                              const SizedBox(width: 8),
                              Text(
                                'Coordinates: ${complaint.location.latitude.toStringAsFixed(4)}, ${complaint.location.longitude.toStringAsFixed(4)}',
                                style: TextStyle(fontSize: 12, color: AppTheme.onSurface.withValues(alpha: 0.6)),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Action Buttons
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 50,
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                debugPrint('[WORKER DETAIL] UPDATE STATUS PRESSED');
                                await Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => WorkerUpdateStatusScreen(complaint: complaint),
                                  ),
                                );
                                if (mounted) {
                                  _fetchDetail();
                                  ref.read(complaintListProvider.notifier).fetchComplaints();
                                }
                              },
                              icon: const Icon(Icons.edit_note_rounded, size: 20),
                              label: const Text('Update Status', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 50),
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                side: const BorderSide(color: AppTheme.primary, width: 1.5),
                                foregroundColor: AppTheme.primary,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: SizedBox(
                            height: 50,
                            child: ElevatedButton.icon(
                              onPressed: () async {
                                debugPrint('[WORKER DETAIL] UPLOAD PROOF PRESSED');
                                await Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => CleaningVerificationScreen(complaint: complaint),
                                  ),
                                );
                                if (mounted) {
                                  _fetchDetail();
                                  ref.read(complaintListProvider.notifier).fetchComplaints();
                                }
                              },
                              icon: const Icon(Icons.cleaning_services_rounded, size: 20),
                              label: const Text('Upload Proof', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                              style: ElevatedButton.styleFrom(
                                minimumSize: const Size(0, 50),
                                backgroundColor: AppTheme.primary,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                elevation: 0,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      height: 44,
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final released = await ReleaseAssignmentModal.show(
                            context,
                            taskId: complaint.id,
                            taskType: 'COMPLAINT',
                            title: '${complaint.category} (${complaint.id.substring(complaint.id.length > 6 ? complaint.id.length - 6 : 0)})',
                          );
                          if (released == true && mounted) {
                            Navigator.of(context).pop();
                          }
                        },
                        icon: const Icon(Icons.assignment_return_rounded, size: 18, color: AppTheme.error),
                        label: const Text(
                          'Release Assignment',
                          style: TextStyle(color: AppTheme.error, fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: AppTheme.error),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
