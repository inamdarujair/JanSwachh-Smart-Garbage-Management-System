import 'package:flutter/material.dart';
import '../../core/theme.dart';
import '../models/gvp_model.dart';
import 'status_badge.dart';

class GvpDetailModalSheet extends StatelessWidget {
  final GVPModel gvp;

  const GvpDetailModalSheet({super.key, required this.gvp});

  static void show(BuildContext context, GVPModel gvp) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => GvpDetailModalSheet(gvp: gvp),
    );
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
    final meta = gvp.parsedNotes;
    final lat = gvp.location.latitude;
    final lng = gvp.location.longitude;

    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (_, controller) {
        return Container(
          decoration: const BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: ListView(
            controller: controller,
            children: [
              // Drag handle bar
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: AppTheme.onSurface.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),

              // Title & Badges Header
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          gvp.title,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Thane District GVP Spot',
                          style: TextStyle(fontSize: 12, color: AppTheme.onSurface.withValues(alpha: 0.6)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      StatusBadge(text: gvp.status.toUpperCase(), type: gvp.status == 'active' ? BadgeType.success : BadgeType.info),
                      const SizedBox(height: 4),
                      StatusBadge(text: gvp.severity.toUpperCase(), type: _severityBadgeType(gvp.severity)),
                    ],
                  ),
                ],
              ),
              const Divider(height: 24),

              // SECTION 1: IDENTIFICATION
              _buildSectionHeader('IDENTIFICATION', Icons.badge_outlined),
              const SizedBox(height: 8),
              _buildGridRow([
                _buildInfoTile('S.No.', meta.sNo),
                _buildInfoTile('Prabhag Samiti', meta.prabhagSamitiName),
              ]),
              const SizedBox(height: 8),
              _buildGridRow([
                _buildInfoTile('Ward Number', meta.wardNumber),
                _buildInfoTile('Spot Address', gvp.address.isNotEmpty ? gvp.address : 'Not available'),
              ]),
              const SizedBox(height: 16),

              // SECTION 2: AREA & LOCATION
              _buildSectionHeader('AREA & LOCATION', Icons.location_on_outlined),
              const SizedBox(height: 8),
              _buildGridRow([
                _buildInfoTile('Type of Area', meta.typeOfArea),
                _buildInfoTile('Coordinates', '${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}'),
              ]),
              const SizedBox(height: 16),

              // SECTION 3: WASTE INFORMATION
              _buildSectionHeader('WASTE INFORMATION', Icons.delete_outline_rounded),
              const SizedBox(height: 8),
              _buildGridRow([
                _buildInfoTile('GVP Age', meta.gvpAgeMonths != 'Not available' ? '${meta.gvpAgeMonths} Months' : 'Not available'),
                _buildInfoTile('Quantity Removed', meta.quantityOfWasteRemovedKg != 'Not available' ? '${meta.quantityOfWasteRemovedKg} Kg' : 'Not available'),
              ]),
              const SizedBox(height: 8),
              _buildInfoTile('Type of Waste Collected', meta.typeOfWasteCollected),
              const SizedBox(height: 16),

              // SECTION 4: COMMUNITY & SCHEDULE
              _buildSectionHeader('COMMUNITY & SCHEDULE', Icons.event_available_outlined),
              const SizedBox(height: 8),
              _buildGridRow([
                _buildInfoTile('Citizens Participated', meta.noOfCitizensParticipated),
                _buildInfoTile('Work Status', meta.workStatus),
              ]),
              const SizedBox(height: 8),
              _buildInfoTile('Drive Schedule Date', meta.dateOfGvpDriveSchedule),
              const SizedBox(height: 16),

              // SECTION 5: CURRENT SGMS SYSTEM DATA
              _buildSectionHeader('SGMS LIVE SYSTEM METRICS', Icons.analytics_outlined),
              const SizedBox(height: 8),
              _buildGridRow([
                _buildInfoTile('Complaints Reported', '${gvp.complaintCount}'),
                _buildInfoTile('Assigned Worker', gvp.workerName ?? 'No Worker Assigned'),
              ]),
              const SizedBox(height: 20),

              // Close Button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Close Details'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppTheme.primary),
        const SizedBox(width: 6),
        Text(
          title,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.primary, letterSpacing: 1.1),
        ),
      ],
    );
  }

  Widget _buildGridRow(List<Widget> children) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children.map((c) => Expanded(child: Padding(padding: const EdgeInsets.only(right: 6), child: c))).toList(),
    );
  }

  Widget _buildInfoTile(String label, String value) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppTheme.surfaceVariant.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.surfaceVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppTheme.onSurface.withValues(alpha: 0.6)),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.onSurface),
          ),
        ],
      ),
    );
  }
}
