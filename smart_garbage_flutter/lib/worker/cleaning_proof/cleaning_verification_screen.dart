import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import '../../core/theme.dart';
import '../../core/constants.dart';
import '../../shared/components/app_card.dart';
import '../../shared/components/buttons.dart';
import '../../shared/components/section_header.dart';
import '../../shared/components/status_badge.dart';
import '../../shared/models/complaint_model.dart';
import '../../shared/models/gvp_model.dart';
import '../../shared/models/verification_model.dart';
import '../../shared/providers/verification_provider.dart';
import '../../shared/providers/complaint_provider.dart';
import '../../shared/providers/gvp_provider.dart';
import '../../shared/providers/available_tasks_provider.dart';
import '../../core/providers/route_providers.dart';

class CleaningVerificationScreen extends ConsumerStatefulWidget {
  final ComplaintModel? complaint;
  final GVPModel? gvp;

  const CleaningVerificationScreen({
    super.key,
    this.complaint,
    this.gvp,
  }) : assert(complaint != null || gvp != null, 'Either complaint or gvp must be provided');

  String get taskId => gvp?.id ?? complaint?.id ?? '';
  String get taskTitle => gvp?.title ?? complaint?.category ?? 'Cleaning Task';
  String get taskAddress => gvp?.address ?? complaint?.address ?? 'Location available';

  @override
  ConsumerState<CleaningVerificationScreen> createState() => _CleaningVerificationScreenState();
}

class _CleaningVerificationScreenState extends ConsumerState<CleaningVerificationScreen> {
  File? _beforeImage;
  File? _afterImage;
  bool _isUploadingBefore = false;
  bool _isUploadingAfter = false;
  bool _isAnalyzing = false;

  final ImagePicker _picker = ImagePicker();

  Future<void> _pickImage(bool isBefore, ImageSource source) async {
    try {
      final XFile? image = await _picker.pickImage(
        source: source,
        imageQuality: 75,
        maxWidth: 1200,
        maxHeight: 1200,
      );
      if (image != null) {
        setState(() {
          if (isBefore) {
            _beforeImage = File(image.path);
          } else {
            _afterImage = File(image.path);
          }
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to select image. Please try again.'),
            backgroundColor: AppTheme.error,
          ),
        );
      }
    }
  }

  void _showImageSourcePicker(bool isBefore) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2)),
            ),
            Text(
              isBefore ? 'Select Before Cleaning Photo' : 'Select After Cleaning Photo',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            ListTile(
              leading: const CircleAvatar(
                backgroundColor: AppTheme.primary,
                child: Icon(Icons.camera_alt, color: Colors.white),
              ),
              title: const Text('Take Photo with Camera'),
              subtitle: const Text('Capture live image on location'),
              onTap: () {
                Navigator.pop(ctx);
                _pickImage(isBefore, ImageSource.camera);
              },
            ),
            const Divider(),
            ListTile(
              leading: const CircleAvatar(
                backgroundColor: AppTheme.secondary,
                child: Icon(Icons.photo_library, color: Colors.white),
              ),
              title: const Text('Choose From Gallery'),
              subtitle: const Text('Select existing photo from storage'),
              onTap: () {
                Navigator.pop(ctx);
                _pickImage(isBefore, ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _uploadBefore() async {
    if (_beforeImage == null) return;
    setState(() => _isUploadingBefore = true);
    try {
      await ref.read(verificationProvider(widget.taskId).notifier).uploadBeforeImage(_beforeImage!.path);
      _refreshAllProviders();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Before photo uploaded successfully!'),
            backgroundColor: AppTheme.primary,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        final msg = e.toString().replaceAll('Exception: ', '');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(msg.contains('SocketException') || msg.contains('Network') ? 'Unable to upload photo. Connection failed.' : msg),
            backgroundColor: AppTheme.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploadingBefore = false);
    }
  }

  Future<void> _uploadAfter() async {
    if (_afterImage == null) return;
    setState(() => _isUploadingAfter = true);
    try {
      await ref.read(verificationProvider(widget.taskId).notifier).uploadAfterImage(_afterImage!.path);
      _refreshAllProviders();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('After photo uploaded successfully!'),
            backgroundColor: AppTheme.primary,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        final msg = e.toString().replaceAll('Exception: ', '');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(msg.contains('SocketException') || msg.contains('Network') ? 'Unable to upload photo. Connection failed.' : msg),
            backgroundColor: AppTheme.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploadingAfter = false);
    }
  }

  Future<void> _runAnalysis() async {
    setState(() => _isAnalyzing = true);
    try {
      final updatedVerification = await ref.read(verificationProvider(widget.taskId).notifier).analyzeVerification();
      _refreshAllProviders();

      if (mounted) {
        if (updatedVerification.verified || updatedVerification.status == 'verified') {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Cleaning Verified Successfully! Task completed.'),
              backgroundColor: AppTheme.success,
              behavior: SnackBarBehavior.floating,
            ),
          );
        } else if (updatedVerification.needsManualReview ||
            updatedVerification.status == 'needs_review' ||
            updatedVerification.status == 'uncertain') {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Submitted for Admin Review (low confidence or angle difference).'),
              backgroundColor: AppTheme.warning,
              behavior: SnackBarBehavior.floating,
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Verification did not pass. Further cleaning may be required.'),
              backgroundColor: AppTheme.error,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        final msg = e.toString().replaceAll('Exception: ', '').trim();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(msg.isNotEmpty ? msg : 'AI verification failed. Please try again.'),
            backgroundColor: AppTheme.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isAnalyzing = false);
    }
  }

  void _refreshAllProviders() {
    ref.read(complaintListProvider.notifier).fetchComplaints();
    ref.read(gvpListProvider.notifier).fetchGVPs();
    ref.invalidate(availableComplaintsProvider);
    ref.invalidate(availableGvpsProvider);
    ref.invalidate(workerActiveRouteProvider);
  }

  @override
  Widget build(BuildContext context) {
    final verificationAsync = ref.watch(verificationProvider(widget.taskId));

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text(
          'Cleaning Verification',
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
      body: verificationAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => _buildMainBody(null),
        data: (verification) => _buildMainBody(verification),
      ),
    );
  }

  Widget _buildMainBody(VerificationModel? verification) {
    final hasRemoteBefore = verification != null && verification.beforeImageUrl.isNotEmpty;
    final hasRemoteAfter = verification != null &&
        verification.afterImageUrl.isNotEmpty &&
        verification.afterImageUrl != 'pending';

    final isVerified = verification != null && (verification.verified || verification.status == 'verified' || verification.aiResult == 'pass');
    final isNeedsReview = verification != null && !isVerified && (verification.needsManualReview || verification.status == 'needs_review' || verification.status == 'uncertain');
    final isFailed = verification != null && !isVerified && !isNeedsReview && (verification.aiResult == 'fail' || verification.status == 'rejected');

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Task Details Card
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        widget.taskTitle,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    StatusBadge(
                      text: isVerified
                          ? 'VERIFIED'
                          : (isNeedsReview
                              ? 'ADMIN REVIEW'
                              : (isFailed ? 'REJECTED' : 'IN PROGRESS')),
                      type: isVerified
                          ? BadgeType.success
                          : (isFailed ? BadgeType.error : BadgeType.warning),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.location_on_outlined, size: 14, color: Colors.grey),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        widget.taskAddress,
                        style: const TextStyle(fontSize: 12, color: Colors.grey),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Section 1: BEFORE Photo
          const SectionHeader(
            title: '1. Before Cleaning Photo',
            subtitle: 'Capture the site state prior to starting work',
          ),
          const SizedBox(height: 12),
          _buildImageCard(
            isBefore: true,
            remoteUrl: hasRemoteBefore ? verification.beforeImageUrl : null,
            localFile: _beforeImage,
            isUploading: _isUploadingBefore,
            onUpload: _uploadBefore,
          ),
          const SizedBox(height: 24),

          // Section 2: AFTER Photo
          const SectionHeader(
            title: '2. After Cleaning Photo',
            subtitle: 'Capture the site state after cleaning completion',
          ),
          const SizedBox(height: 12),
          _buildImageCard(
            isBefore: false,
            remoteUrl: hasRemoteAfter ? verification.afterImageUrl : null,
            localFile: _afterImage,
            isUploading: _isUploadingAfter,
            onUpload: _uploadAfter,
            isDisabled: !hasRemoteBefore,
          ),
          const SizedBox(height: 24),

          // Section 3: GEMINI AI VERIFICATION ACTION
          const SectionHeader(
            title: '3. AI Proof Verification',
            subtitle: 'Run Gemini AI before & after comparative image analysis',
          ),
          const SizedBox(height: 12),

          if (isVerified || isNeedsReview || isFailed)
            AppCard(
              padding: const EdgeInsets.all(16),
              color: (isVerified
                      ? AppTheme.success
                      : (isNeedsReview ? AppTheme.warning : AppTheme.error))
                  .withValues(alpha: 0.08),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        isVerified
                            ? Icons.check_circle_rounded
                            : (isNeedsReview ? Icons.rate_review_rounded : Icons.cancel_rounded),
                        color: isVerified
                            ? AppTheme.success
                            : (isNeedsReview ? AppTheme.warning : AppTheme.error),
                        size: 24,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isVerified
                              ? 'Cleaning Verified by Gemini AI'
                              : (isNeedsReview ? 'Queued for Admin Review' : 'AI Verification Rejected'),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: isVerified
                                ? AppTheme.success
                                : (isNeedsReview ? AppTheme.warning : AppTheme.error),
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if (verification.estimatedReductionPercentage != null)
                        Chip(
                          label: Text('Reduction: ${verification.estimatedReductionPercentage}%', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                          visualDensity: VisualDensity.compact,
                        ),
                      Chip(
                        label: Text('Confidence: ${(verification.confidence * 100).toStringAsFixed(0)}%', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                        visualDensity: VisualDensity.compact,
                      ),
                      if (!verification.imagesComparable)
                        const Chip(
                          label: Text('Images Not Comparable', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.error)),
                          visualDensity: VisualDensity.compact,
                        ),
                    ],
                  ),
                  if (verification.beforeAnalysis.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text('Before: ${verification.beforeAnalysis}', style: const TextStyle(fontSize: 12)),
                  ],
                  if (verification.afterAnalysis.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text('After: ${verification.afterAnalysis}', style: const TextStyle(fontSize: 12)),
                  ],
                  if (verification.explanation.isNotEmpty || verification.remarks.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      verification.explanation.isNotEmpty ? verification.explanation : verification.remarks,
                      style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: AppTheme.onSurface.withValues(alpha: 0.85)),
                    ),
                  ],
                ],
              ),
            ),
          if (!isVerified && !_isAnalyzing && hasRemoteBefore && hasRemoteAfter) ...[
            if (isNeedsReview || isFailed) const SizedBox(height: 12),
            PrimaryButton(
              text: (isNeedsReview || isFailed) ? 'Re-Run AI Verification' : 'Verify Cleaning with AI',
              icon: Icons.psychology_rounded,
              onPressed: _runAnalysis,
              isLoading: _isAnalyzing,
            ),
          ] else if (_isAnalyzing)
            AppCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 12),
                  Text(
                    'AI is checking the cleaning...',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppTheme.onSurface.withValues(alpha: 0.8)),
                  ),
                  const SizedBox(height: 4),
                  const Text('Analyzing before and after images for reduction', style: TextStyle(fontSize: 11, color: Colors.grey)),
                ],
              ),
            )
          else if (!isVerified)
            PrimaryButton(
              text: 'Verify Cleaning with AI',
              icon: Icons.psychology_rounded,
              onPressed: null,
              isLoading: _isAnalyzing,
            ),

          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildImageCard({
    required bool isBefore,
    required String? remoteUrl,
    required File? localFile,
    required bool isUploading,
    required VoidCallback onUpload,
    bool isDisabled = false,
  }) {
    final hasRemote = remoteUrl != null && remoteUrl.isNotEmpty;
    final hasLocal = localFile != null;

    final displayUrl = hasRemote
        ? (remoteUrl.startsWith('http') ? remoteUrl : '${AppConstants.apiBaseUrl}$remoteUrl')
        : null;

    return AppCard(
      padding: const EdgeInsets.all(16),
      color: isDisabled ? Colors.grey[100] : AppTheme.surface,
      child: Column(
        children: [
          Container(
            height: 180,
            width: double.infinity,
            decoration: BoxDecoration(
              color: AppTheme.surfaceVariant.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.surfaceVariant),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: hasLocal
                  ? Image.file(localFile, fit: BoxFit.cover)
                  : (hasRemote
                      ? Image.network(
                          displayUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.broken_image, color: Colors.grey)),
                        )
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              isBefore ? Icons.camera_alt_outlined : Icons.add_a_photo_outlined,
                              size: 44,
                              color: isDisabled ? Colors.grey : AppTheme.primary.withValues(alpha: 0.6),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              isDisabled
                                  ? 'Upload Before Photo First'
                                  : (isBefore ? 'No before photo uploaded' : 'No after photo uploaded'),
                              style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                            ),
                          ],
                        )),
            ),
          ),
          const SizedBox(height: 12),

          if (hasRemote)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
              decoration: BoxDecoration(
                color: AppTheme.success.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.check_circle_rounded, color: AppTheme.success, size: 16),
                  SizedBox(width: 6),
                  Text('Uploaded & Saved', style: TextStyle(color: AppTheme.success, fontWeight: FontWeight.bold, fontSize: 12)),
                ],
              ),
            )
          else ...[
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: isDisabled ? null : () => _showImageSourcePicker(isBefore),
                    icon: const Icon(Icons.photo_camera_rounded, size: 16),
                    label: Text(hasLocal ? 'Change Photo' : 'Select Photo', style: const TextStyle(fontSize: 12)),
                  ),
                ),
                if (hasLocal) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: isUploading ? null : onUpload,
                      icon: isUploading
                          ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.cloud_upload_rounded, size: 16),
                      label: Text(isUploading ? 'Uploading...' : 'Upload Photo', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}
