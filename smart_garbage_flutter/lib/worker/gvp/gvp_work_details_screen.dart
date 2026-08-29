import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/theme.dart';
import '../../shared/components/app_card.dart';
import '../../shared/components/section_header.dart';
import '../../shared/components/status_badge.dart';
import '../../shared/models/gvp_model.dart';
import '../../shared/models/complaint_model.dart';
import '../../shared/api/gvp_api.dart';
import '../../shared/providers/gvp_provider.dart';
import '../../shared/providers/complaint_provider.dart';
import '../cleaning_proof/cleaning_verification_screen.dart';
import 'widgets/gvp_cleaning_verification_card.dart';

class GVPWorkDetailsScreen extends ConsumerStatefulWidget {
  final GVPModel gvp;

  const GVPWorkDetailsScreen({super.key, required this.gvp});

  @override
  ConsumerState<GVPWorkDetailsScreen> createState() => _GVPWorkDetailsScreenState();
}

class _GVPWorkDetailsScreenState extends ConsumerState<GVPWorkDetailsScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  Map<String, dynamic>? _progressData;

  @override
  void initState() {
    super.initState();
    _loadWorkProgress();
  }

  Future<void> _loadWorkProgress() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final api = ref.read(gvpApiProvider);
      final data = await api.getGVPWorkProgress(widget.gvp.id);
      if (mounted) {
        setState(() {
          _progressData = data;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString().replaceAll('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _makePhoneCall(String phoneNumber) async {
    final cleanPhone = phoneNumber.replaceAll(RegExp(r'[^\d+]'), '');
    final uri = Uri.parse('tel:$cleanPhone');
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Cannot launch dialer for $phoneNumber')),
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

  String _formatDate(DateTime dt) {
    return '${dt.day}/${dt.month}/${dt.year} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  BadgeType _severityBadgeType(String severity) {
    switch (severity.toLowerCase()) {
      case 'critical':
        return BadgeType.error;
      case 'high':
        return BadgeType.warning;
      case 'medium':
        return BadgeType.info;
      default:
        return BadgeType.neutral;
    }
  }

  @override
  Widget build(BuildContext context) {
    final gvp = widget.gvp;
    final lat = gvp.location.latitude;
    final lng = gvp.location.longitude;

    final progressMap = _progressData?['progress'] as Map<String, dynamic>?;
    final total = progressMap?['total'] ?? gvp.workProgress?.total ?? gvp.complaintCount;
    final resolved = progressMap?['resolved'] ?? gvp.workProgress?.resolved ?? 0;
    final pending = progressMap?['pending'] ?? gvp.workProgress?.pending ?? 0;
    final inProgress = progressMap?['inProgress'] ?? gvp.workProgress?.inProgress ?? 0;
    final percentage = progressMap?['percentage'] ?? gvp.workProgress?.percentage ?? (total > 0 ? ((resolved / total) * 100).round() : 0);

    final complaintsListJson = _progressData?['complaints'] as List<dynamic>? ?? [];

    final primaryComplaintMap = complaintsListJson.isNotEmpty
        ? Map<String, dynamic>.from(complaintsListJson.first)
        : <String, dynamic>{};

    final primaryComplaint = ComplaintModel(
      id: primaryComplaintMap['id'] ?? primaryComplaintMap['_id'] ?? (gvp.sourceComplaintIds.isNotEmpty ? gvp.sourceComplaintIds.first : gvp.id),
      citizen: primaryComplaintMap['citizen'] ?? 'N/A',
      category: primaryComplaintMap['category'] ?? gvp.title,
      description: primaryComplaintMap['description'] ?? (gvp.address.isNotEmpty ? gvp.address : 'GVP Location Cleaning'),
      address: primaryComplaintMap['address'] ?? gvp.address,
      location: primaryComplaintMap['location'] != null
          ? Location.fromJson(primaryComplaintMap['location'])
          : gvp.location,
      imageUrl: primaryComplaintMap['imageUrl'] ?? '',
      status: primaryComplaintMap['status'] ?? gvp.status,
      priority: primaryComplaintMap['priority'] ?? gvp.severity,
      createdAt: DateTime.tryParse(primaryComplaintMap['createdAt'] ?? '') ?? DateTime.now(),
    );

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text(
          'GVP Work Details',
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
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: AppTheme.onBackground),
            tooltip: 'Refresh GVP Details',
            onPressed: () {
              ref.read(gvpListProvider.notifier).fetchGVPs();
              ref.read(complaintListProvider.notifier).fetchComplaints();
              _loadWorkProgress();
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.read(gvpListProvider.notifier).fetchGVPs();
          ref.read(complaintListProvider.notifier).fetchComplaints();
          await _loadWorkProgress();
        },
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            // Section 1: GVP Information Header Card
            AppCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      StatusBadge(text: gvp.severity.toUpperCase(), type: _severityBadgeType(gvp.severity)),
                      StatusBadge(text: gvp.status.toUpperCase(), type: gvp.status == 'active' ? BadgeType.success : BadgeType.info),
                    ],
                  ),
                  const SizedBox(height: 12),

                  Text(
                    gvp.title,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
                  ),
                  const SizedBox(height: 6),

                  Row(
                    children: [
                      const Icon(Icons.location_on_outlined, size: 16, color: Colors.grey),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          gvp.address.isNotEmpty ? gvp.address : 'Location Coordinates: ${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}',
                          style: const TextStyle(color: Colors.grey, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Divider(),
                  const SizedBox(height: 8),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.my_location, size: 14, color: AppTheme.secondary),
                          const SizedBox(width: 4),
                          Text('${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}', style: const TextStyle(fontSize: 12, color: AppTheme.secondary, fontWeight: FontWeight.bold)),
                        ],
                      ),
                      if (gvp.assignmentSource != null)
                        Row(
                          children: [
                            const Icon(Icons.assignment_ind, size: 14, color: AppTheme.primary),
                            const SizedBox(width: 4),
                            Text('Source: ${gvp.assignmentSource}', style: const TextStyle(fontSize: 12, color: AppTheme.primary, fontWeight: FontWeight.bold)),
                          ],
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Section 2: CLEANING VERIFICATION CARD
            GVPCleaningVerificationCard(
              gvp: gvp,
              complaint: primaryComplaint,
              onWorkflowUpdated: () {
                ref.read(gvpListProvider.notifier).fetchGVPs();
                ref.read(complaintListProvider.notifier).fetchComplaints();
                _loadWorkProgress();
              },
            ),
            const SizedBox(height: 16),

            // Section: Thane Dataset Metadata
            _buildExcelMetadataCard(gvp),
            const SizedBox(height: 24),

            // Section 2: WORK PROGRESS CARD
            const SectionHeader(title: 'Work Progress Summary', subtitle: 'Real-time status based on associated complaints'),
            const SizedBox(height: 12),

            AppCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Row(
                    children: [
                      // Circular Progress Indicator
                      Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox(
                            width: 80,
                            height: 80,
                            child: CircularProgressIndicator(
                              value: (percentage / 100.0).clamp(0.0, 1.0),
                              strokeWidth: 8,
                              backgroundColor: AppTheme.primary.withValues(alpha: 0.15),
                              valueColor: AlwaysStoppedAnimation<Color>(
                                percentage >= 80
                                    ? AppTheme.primary
                                    : (percentage >= 50 ? AppTheme.warning : AppTheme.error),
                              ),
                            ),
                          ),
                          Text(
                            '$percentage%',
                            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(width: 20),

                      // Metrics Breakdown
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              total > 0 ? '$resolved of $total Complaint Tasks Resolved' : 'Direct GVP Cleaning Operation',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: total > 0 ? (percentage / 100.0).clamp(0.0, 1.0) : (gvp.status == 'resolved' ? 1.0 : 0.0),
                                minHeight: 8,
                                backgroundColor: AppTheme.surfaceVariant,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  gvp.status == 'resolved' || percentage >= 80
                                      ? AppTheme.primary
                                      : (percentage >= 50 ? AppTheme.warning : AppTheme.error),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              gvp.status == 'resolved' || percentage == 100
                                  ? '🎉 GVP Cleaning Verified & Resolved'
                                  : (total == 0 ? 'Use Cleaning Verification card to upload proof' : 'Work in progress by assigned worker'),
                              style: TextStyle(fontSize: 12, color: AppTheme.onSurface.withValues(alpha: 0.7), fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const Divider(),
                  const SizedBox(height: 12),

                  // Counts Grid
                  Row(
                    children: [
                      Expanded(
                        child: _progressCountBox('Resolved', '$resolved', Icons.check_circle_rounded, AppTheme.primary),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _progressCountBox('In Progress', '$inProgress', Icons.autorenew_rounded, AppTheme.warning),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _progressCountBox('Pending', '$pending', Icons.pending_actions_rounded, AppTheme.error),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Section 3: COMPLAINT BREAKDOWN & CITIZEN IDENTITY
            SectionHeader(
              title: 'Associated Complaints (${complaintsListJson.length})',
              subtitle: 'Citizen reports at this GVP location',
            ),
            const SizedBox(height: 12),

            if (_isLoading)
              const Center(child: Padding(padding: EdgeInsets.all(32.0), child: CircularProgressIndicator()))
            else if (_errorMessage != null)
              AppCard(
                padding: const EdgeInsets.all(20),
                child: Center(
                  child: Column(
                    children: [
                      const Icon(Icons.error_outline, color: AppTheme.error, size: 36),
                      const SizedBox(height: 8),
                      Text(_errorMessage!),
                      const SizedBox(height: 12),
                      ElevatedButton(onPressed: _loadWorkProgress, child: const Text('Retry')),
                    ],
                  ),
                ),
              )
            else if (complaintsListJson.isEmpty)
              const AppCard(
                padding: EdgeInsets.all(32),
                child: Center(
                  child: Column(
                    children: [
                      Icon(Icons.assignment_turned_in_outlined, size: 48, color: Colors.grey),
                      SizedBox(height: 12),
                      Text('No complaints recorded for this GVP location.', style: TextStyle(color: Colors.grey)),
                    ],
                  ),
                ),
              )
            else
              ...complaintsListJson.map((cJson) {
                final complaintMap = Map<String, dynamic>.from(cJson);
                final citizenMap = complaintMap['citizen'] as Map<String, dynamic>?;

                final citizenName = citizenMap?['name'] as String?;
                final citizenPhone = citizenMap?['phone'] as String?;
                final hasCitizenInfo = (citizenName != null && citizenName.isNotEmpty) || (citizenPhone != null && citizenPhone.isNotEmpty);

                final category = complaintMap['category'] ?? 'General Waste';
                final description = complaintMap['description'] ?? '';
                final status = complaintMap['status'] ?? 'Assigned';
                final priority = complaintMap['priority'] ?? 'Medium';
                final imageUrl = complaintMap['imageUrl'] ?? '';
                final address = complaintMap['address'] ?? '';
                final createdAtStr = complaintMap['createdAt'] ?? '';
                final createdAt = DateTime.tryParse(createdAtStr) ?? DateTime.now();

                // Create a temporary ComplaintModel for navigation
                final complaintModel = ComplaintModel(
                  id: complaintMap['id'] ?? complaintMap['_id'] ?? '',
                  citizen: citizenMap,
                  category: category,
                  description: description,
                  address: address,
                  location: Location.fromJson(complaintMap['location'] ?? {}),
                  imageUrl: imageUrl,
                  status: status,
                  priority: priority,
                  createdAt: createdAt,
                );

                return Padding(
                  padding: const EdgeInsets.only(bottom: 16.0),
                  child: AppCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Category & Badges
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(category, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                            Row(
                              children: [
                                StatusBadge(text: priority, type: priority == 'High' || priority == 'Critical' ? BadgeType.error : BadgeType.info),
                                const SizedBox(width: 6),
                                StatusBadge(text: status, type: status == 'Resolved' ? BadgeType.success : (status == 'Cleaning' ? BadgeType.warning : BadgeType.info)),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),

                        Text(description, style: TextStyle(color: AppTheme.onSurface.withValues(alpha: 0.8), fontSize: 13)),
                        const SizedBox(height: 12),

                        if (imageUrl.isNotEmpty)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.network(
                              imageUrl,
                              height: 140,
                              width: double.infinity,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(height: 140, color: Colors.grey[200], child: const Icon(Icons.broken_image)),
                            ),
                          ),
                        const SizedBox(height: 12),

                        // REPORTED BY SECTION — CITIZEN IDENTITY / FALLBACK
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppTheme.primary.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppTheme.primary.withValues(alpha: 0.2)),
                          ),
                          child: hasCitizenInfo
                              ? Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(Icons.person, size: 16, color: AppTheme.primary),
                                        const SizedBox(width: 6),
                                        const Text('Reported By:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.primary)),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(citizenName ?? 'Citizen', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                            const SizedBox(height: 2),
                                            Row(
                                              children: [
                                                const Icon(Icons.phone, size: 12, color: Colors.grey),
                                                const SizedBox(width: 4),
                                                Text(citizenPhone ?? 'Phone unavailable', style: const TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.w600)),
                                              ],
                                            ),
                                          ],
                                        ),
                                        if (citizenPhone != null && citizenPhone.isNotEmpty)
                                          ElevatedButton.icon(
                                            onPressed: () => _makePhoneCall(citizenPhone),
                                            icon: const Icon(Icons.call, size: 14),
                                            label: const Text('Call Citizen', style: TextStyle(fontSize: 12)),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: AppTheme.primary,
                                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                              minimumSize: const Size(100, 32),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                )
                              : const Row(
                                  children: [
                                    Icon(Icons.person_off_outlined, size: 16, color: Colors.grey),
                                    SizedBox(width: 6),
                                    Text('Citizen details unavailable', style: TextStyle(fontSize: 12, color: Colors.grey, fontStyle: FontStyle.italic)),
                                  ],
                                ),
                        ),
                        const SizedBox(height: 12),

                        // Footer Action
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Reported: ${_formatDate(createdAt)}', style: const TextStyle(fontSize: 11, color: Colors.grey)),
                            OutlinedButton.icon(
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(builder: (ctx) => CleaningVerificationScreen(complaint: complaintModel)),
                                ).then((_) => _loadWorkProgress());
                              },
                              icon: const Icon(Icons.cleaning_services_rounded, size: 14),
                              label: const Text('Action & Proof'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _progressCountBox(String label, String count, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 4),
          Text(count, style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color)),
          Text(label, style: const TextStyle(fontSize: 10, color: AppTheme.onSurface)),
        ],
      ),
    );
  }

  Widget _buildExcelMetadataCard(GVPModel gvp) {
    final meta = gvp.parsedNotes;
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.dataset_outlined, size: 16, color: AppTheme.primary),
              SizedBox(width: 6),
              Text(
                'THANE MUNICIPAL DATASET SPECIFICATIONS',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.primary, letterSpacing: 1.0),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _buildMetaTile('S.No.', meta.sNo)),
              const SizedBox(width: 8),
              Expanded(child: _buildMetaTile('Prabhag Samiti', meta.prabhagSamitiName)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _buildMetaTile('Ward Number', meta.wardNumber)),
              const SizedBox(width: 8),
              Expanded(child: _buildMetaTile('Type of Area', meta.typeOfArea)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _buildMetaTile('GVP Age', meta.gvpAgeMonths != 'Not available' ? '${meta.gvpAgeMonths} Months' : 'Not available')),
              const SizedBox(width: 8),
              Expanded(child: _buildMetaTile('Qty Removed', meta.quantityOfWasteRemovedKg != 'Not available' ? '${meta.quantityOfWasteRemovedKg} Kg' : 'Not available')),
            ],
          ),
          const SizedBox(height: 8),
          _buildMetaTile('Waste Type', meta.typeOfWasteCollected),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _buildMetaTile('Citizens Participated', meta.noOfCitizensParticipated)),
              const SizedBox(width: 8),
              Expanded(child: _buildMetaTile('Drive Schedule Date', meta.dateOfGvpDriveSchedule)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetaTile(String label, String val) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: AppTheme.surfaceVariant.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 10, color: AppTheme.onSurface.withValues(alpha: 0.6), fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(val, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}
