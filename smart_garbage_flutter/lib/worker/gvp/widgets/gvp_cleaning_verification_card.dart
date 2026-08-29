import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme.dart';
import '../../../core/constants.dart';
import '../../../shared/components/app_card.dart';
import '../../../shared/components/status_badge.dart';
import '../../../shared/models/complaint_model.dart';
import '../../../shared/models/gvp_model.dart';
import '../../../shared/providers/verification_provider.dart';
import '../../cleaning_proof/cleaning_verification_screen.dart';

class GVPCleaningVerificationCard extends ConsumerWidget {
  final GVPModel gvp;
  final ComplaintModel complaint;
  final VoidCallback? onWorkflowUpdated;

  const GVPCleaningVerificationCard({
    super.key,
    required this.gvp,
    required this.complaint,
    this.onWorkflowUpdated,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final verificationAsync = ref.watch(verificationProvider(complaint.id));

    return verificationAsync.when(
      loading: () => const AppCard(
        padding: EdgeInsets.all(20),
        child: Center(
          child: SizedBox(
            height: 24,
            width: 24,
            child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.primary),
          ),
        ),
      ),
      error: (_, __) => _buildCard(
        context: context,
        statusText: 'REQUIRED',
        statusType: BadgeType.error,
        beforeUrl: null,
        afterUrl: null,
        ctaText: 'Start / Update Cleaning →',
      ),
      data: (verification) {
        final hasBefore = verification != null && verification.beforeImageUrl.isNotEmpty;
        final hasAfter = verification != null &&
            verification.afterImageUrl.isNotEmpty &&
            verification.afterImageUrl != 'pending';
        final isVerified = verification != null &&
            (verification.verified || verification.aiResult == 'pass');

        String statusText;
        BadgeType statusType;
        String ctaText;

        if (isVerified) {
          statusText = 'COMPLETED';
          statusType = BadgeType.success;
          ctaText = '✓ View Verified Proof';
        } else if (verification != null && verification.aiResult == 'fail') {
          statusText = 'REJECTED';
          statusType = BadgeType.error;
          ctaText = 'Retake Photo & Retry →';
        } else if (hasBefore && hasAfter) {
          statusText = 'READY FOR VERIFICATION';
          statusType = BadgeType.warning;
          ctaText = 'Verify Cleaning →';
        } else if (hasBefore) {
          statusText = 'AFTER PHOTO REQUIRED';
          statusType = BadgeType.warning;
          ctaText = 'Continue to Upload After Photo →';
        } else {
          statusText = 'REQUIRED';
          statusType = BadgeType.error;
          ctaText = 'Start / Update Cleaning →';
        }

        return _buildCard(
          context: context,
          statusText: statusText,
          statusType: statusType,
          beforeUrl: hasBefore ? verification.beforeImageUrl : null,
          afterUrl: hasAfter ? verification.afterImageUrl : null,
          ctaText: ctaText,
        );
      },
    );
  }

  Widget _buildCard({
    required BuildContext context,
    required String statusText,
    required BadgeType statusType,
    required String? beforeUrl,
    required String? afterUrl,
    required String ctaText,
  }) {
    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.cleaning_services_rounded, size: 18, color: AppTheme.primary),
                  SizedBox(width: 8),
                  Text(
                    'CLEANING VERIFICATION',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      letterSpacing: 0.5,
                      color: AppTheme.onBackground,
                    ),
                  ),
                ],
              ),
              StatusBadge(text: statusText, type: statusType),
            ],
          ),
          const SizedBox(height: 14),

          // Photo Step Visualizer (Before -> After)
          Row(
            children: [
              Expanded(
                child: _buildPhotoTile(
                  label: 'Before Photo',
                  imageUrl: beforeUrl,
                  icon: Icons.camera_alt_outlined,
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Icon(Icons.arrow_forward_rounded, color: Colors.grey, size: 20),
              ),
              Expanded(
                child: _buildPhotoTile(
                  label: 'After Photo',
                  imageUrl: afterUrl,
                  icon: Icons.add_a_photo_outlined,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Primary CTA Button
          SizedBox(
            width: double.infinity,
            height: 46,
            child: ElevatedButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CleaningVerificationScreen(complaint: complaint),
                  ),
                ).then((_) {
                  if (onWorkflowUpdated != null) {
                    onWorkflowUpdated!();
                  }
                });
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    ctaText,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.2,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoTile({
    required String label,
    required String? imageUrl,
    required IconData icon,
  }) {
    final hasImage = imageUrl != null && imageUrl.isNotEmpty;
    final resolvedUrl = hasImage
        ? (imageUrl.startsWith('http')
            ? imageUrl
            : '${AppConstants.apiBaseUrl}$imageUrl')
        : null;

    return Container(
      height: 110,
      decoration: BoxDecoration(
        color: AppTheme.surfaceVariant.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: hasImage ? AppTheme.primary.withValues(alpha: 0.3) : Colors.grey.shade300,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: hasImage
            ? Stack(
                fit: StackFit.expand,
                children: [
                  Image.network(
                    resolvedUrl!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      color: Colors.grey[200],
                      child: const Icon(Icons.broken_image, color: Colors.grey),
                    ),
                  ),
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
                      color: Colors.black.withValues(alpha: 0.65),
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle_rounded, color: AppTheme.success, size: 12),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              label,
                              style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 28, color: AppTheme.primary.withValues(alpha: 0.7)),
                  const SizedBox(height: 6),
                  Text(
                    label,
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.onSurface),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Take Photo',
                    style: TextStyle(fontSize: 9, color: AppTheme.onSurface.withValues(alpha: 0.6)),
                  ),
                ],
              ),
      ),
    );
  }
}
