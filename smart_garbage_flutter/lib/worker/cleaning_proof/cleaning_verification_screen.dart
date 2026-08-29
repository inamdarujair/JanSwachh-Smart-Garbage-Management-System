import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import '../../core/theme.dart';
import '../../shared/components/app_card.dart';
import '../../shared/components/buttons.dart';
import '../../shared/components/section_header.dart';
import '../../shared/components/status_badge.dart';
import '../../shared/models/complaint_model.dart';
import '../../shared/models/verification_model.dart';
import '../../shared/providers/verification_provider.dart';
import '../../shared/providers/complaint_provider.dart';

class CleaningVerificationScreen extends ConsumerStatefulWidget {
  final ComplaintModel complaint;

  const CleaningVerificationScreen({super.key, required this.complaint});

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
          SnackBar(content: Text('Failed to select image: ${e.toString()}'), backgroundColor: AppTheme.error),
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
      await ref.read(verificationProvider(widget.complaint.id).notifier).uploadBeforeImage(_beforeImage!.path);
      // Refresh complaints list
      ref.read(complaintListProvider.notifier).fetchComplaints();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Before photo uploaded successfully!'), backgroundColor: AppTheme.primary),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: AppTheme.error),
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
      await ref.read(verificationProvider(widget.complaint.id).notifier).uploadAfterImage(_afterImage!.path);
      // Refresh complaints list
      ref.read(complaintListProvider.notifier).fetchComplaints();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('After photo uploaded successfully!'), backgroundColor: AppTheme.primary),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: AppTheme.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploadingAfter = false);
    }
  }

  Future<void> _analyze() async {
    setState(() => _isAnalyzing = true);
    try {
      await ref.read(verificationProvider(widget.complaint.id).notifier).analyzeVerification();
      // Refresh complaint list to update status if cleaned
      ref.read(complaintListProvider.notifier).fetchComplaints();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gemini AI Analysis Complete!'), backgroundColor: AppTheme.primary),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('AI Verification failed: ${e.toString()}'), backgroundColor: AppTheme.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isAnalyzing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final verificationState = ref.watch(verificationProvider(widget.complaint.id));

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text('AI Cleaning Verification'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: verificationState.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, size: 48, color: AppTheme.error),
                const SizedBox(height: 16),
                Text(err.toString(), textAlign: TextAlign.center),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () => ref.refresh(verificationProvider(widget.complaint.id)),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
        data: (verification) {
          final hasBeforeDb = verification != null && verification.beforeImageUrl.isNotEmpty;
          final hasAfterDb = verification != null && verification.afterImageUrl.isNotEmpty && verification.afterImageUrl != 'pending';
          final aiResult = verification?.aiResult ?? 'pending';

          // Determine current step index (1..4)
          int currentStep = 1;
          if (hasBeforeDb) currentStep = 2;
          if (hasBeforeDb && (_afterImage != null || hasAfterDb)) currentStep = 3;
          if (aiResult != 'pending') currentStep = 4;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Step Progress Header
                _buildStepHeader(currentStep),
                const SizedBox(height: 24),

                // Complaint Context Summary Card
                AppCard(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.network(
                          widget.complaint.imageUrl,
                          width: 60,
                          height: 60,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) => Container(
                            width: 60,
                            height: 60,
                            color: Colors.grey[200],
                            child: const Icon(Icons.broken_image, color: Colors.grey),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(widget.complaint.category, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                            const SizedBox(height: 2),
                            Text(widget.complaint.description, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppTheme.onSurface, fontSize: 12)),
                            const SizedBox(height: 6),
                            StatusBadge(text: widget.complaint.status),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Step 1: Before Image
                _buildImageStep(
                  stepNumber: 1,
                  title: 'Before Cleaning Photo',
                  description: 'Capture a photo of the garbage area before you start cleaning.',
                  imageFile: _beforeImage,
                  imageUrl: hasBeforeDb ? verification.beforeImageUrl : null,
                  onSelectPhoto: () => _showImageSourcePicker(true),
                  onUpload: _uploadBefore,
                  isUploading: _isUploadingBefore,
                  isUploaded: hasBeforeDb,
                ),

                // Step 2: Cleaning In Progress Banner & Instructions
                if (hasBeforeDb && !hasAfterDb && _afterImage == null) ...[
                  const SizedBox(height: 20),
                  AppCard(
                    padding: const EdgeInsets.all(18),
                    color: AppTheme.primary.withValues(alpha: 0.06),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.cleaning_services_rounded, color: AppTheme.primary, size: 22),
                            SizedBox(width: 8),
                            Text(
                              'Cleaning in Progress',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppTheme.primary),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Instructions for Field Workers:',
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppTheme.onBackground),
                        ),
                        const SizedBox(height: 8),
                        _buildInstructionBullet('Clean the surrounding area properly.'),
                        _buildInstructionBullet('Remove visible garbage.'),
                        _buildInstructionBullet('Collect waste safely.'),
                        _buildInstructionBullet('Follow applicable waste segregation procedures.'),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          height: 44,
                          child: ElevatedButton.icon(
                            onPressed: () => _showImageSourcePicker(false),
                            icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
                            label: const Text('I HAVE COMPLETED CLEANING', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.primary,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // Step 3: After Image & Side-by-Side Comparison
                if (hasBeforeDb) ...[
                  const SizedBox(height: 20),
                  _buildImageStep(
                    stepNumber: 2,
                    title: 'After Cleaning Photo',
                    description: 'Capture a photo of the cleaned area from the same angle.',
                    imageFile: _afterImage,
                    imageUrl: hasAfterDb ? verification.afterImageUrl : null,
                    onSelectPhoto: () => _showImageSourcePicker(false),
                    onUpload: _uploadAfter,
                    isUploading: _isUploadingAfter,
                    isUploaded: hasAfterDb,
                  ),
                ],

                // Side-by-Side Comparison Preview
                if (hasBeforeDb && (hasAfterDb || _afterImage != null)) ...[
                  const SizedBox(height: 24),
                  const SectionHeader(title: 'Side-by-Side Comparison'),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.network(verification.beforeImageUrl, height: 120, width: double.infinity, fit: BoxFit.cover),
                            ),
                            const SizedBox(height: 4),
                            const Text('BEFORE', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppTheme.secondary)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          children: [
                            if (hasAfterDb)
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.network(verification.afterImageUrl, height: 120, width: double.infinity, fit: BoxFit.cover),
                              )
                            else if (_afterImage != null)
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.file(_afterImage!, height: 120, width: double.infinity, fit: BoxFit.cover),
                              ),
                            const SizedBox(height: 4),
                            const Text('AFTER', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppTheme.primary)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],

                const SizedBox(height: 28),

                // Step 4: AI Analysis Trigger / Loading / Results
                if (hasBeforeDb && hasAfterDb)
                  if (_isAnalyzing)
                    const AppCard(
                      padding: EdgeInsets.all(24),
                      child: Column(
                        children: [
                          CircularProgressIndicator(color: AppTheme.primary),
                          SizedBox(height: 16),
                          Text('🤖 Gemini AI Analyzing...', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                          SizedBox(height: 6),
                          Text('Comparing Before & After photos for waste reduction', style: TextStyle(color: AppTheme.onSurface, fontSize: 13)),
                        ],
                      ),
                    )
                  else if (aiResult == 'pending')
                    PrimaryButton(
                      text: 'Verify Cleaning with Gemini AI',
                      onPressed: _analyze,
                      isLoading: _isAnalyzing,
                      icon: Icons.auto_awesome_rounded,
                    )
                  else
                    _buildResultCard(verification),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildStepHeader(int currentStep) {
    final steps = ['1. Before', '2. Clean', '3. After', '4. Verify'];
    return Row(
      children: List.generate(steps.length, (index) {
        final stepNum = index + 1;
        final isActive = stepNum <= currentStep;
        return Expanded(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 2),
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: isActive ? AppTheme.primary : AppTheme.surfaceVariant,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              steps[index],
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isActive ? Colors.white : AppTheme.onSurface,
                fontSize: 11,
                fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildImageStep({
    required int stepNumber,
    required String title,
    required String description,
    File? imageFile,
    String? imageUrl,
    required VoidCallback onSelectPhoto,
    required VoidCallback onUpload,
    required bool isUploading,
    required bool isUploaded,
  }) {
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(title: title),
          const SizedBox(height: 4),
          Text(description, style: const TextStyle(color: AppTheme.onSurface, fontSize: 13)),
          const SizedBox(height: 14),

          if (imageUrl != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.network(imageUrl, height: 160, width: double.infinity, fit: BoxFit.cover),
            )
          else if (imageFile != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.file(imageFile, height: 160, width: double.infinity, fit: BoxFit.cover),
            )
          else
            GestureDetector(
              onTap: onSelectPhoto,
              child: Container(
                height: 140,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade300, style: BorderStyle.solid),
                ),
                child: const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add_a_photo_rounded, size: 36, color: AppTheme.primary),
                      SizedBox(height: 8),
                      Text('Tap to select photo (Camera / Gallery)', style: TextStyle(color: AppTheme.primary, fontWeight: FontWeight.bold, fontSize: 13)),
                    ],
                  ),
                ),
              ),
            ),

          const SizedBox(height: 14),

          if (!isUploaded && imageFile != null)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: onSelectPhoto,
                    child: const Text('Change Photo'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: PrimaryButton(
                    text: 'Upload Photo',
                    onPressed: onUpload,
                    isLoading: isUploading,
                  ),
                ),
              ],
            )
          else if (isUploaded)
            Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: AppTheme.success, size: 20),
                const SizedBox(width: 6),
                const Text('Uploaded & Saved', style: TextStyle(color: AppTheme.success, fontWeight: FontWeight.bold, fontSize: 13)),
                const Spacer(),
                TextButton.icon(
                  onPressed: onSelectPhoto,
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('Retake'),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildResultCard(VerificationModel verification) {
    final isPass = verification.aiResult == 'pass' || verification.verified;

    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Icon(
            isPass ? Icons.verified_rounded : Icons.cancel_rounded,
            color: isPass ? AppTheme.success : AppTheme.error,
            size: 64,
          ),
          const SizedBox(height: 12),
          Text(
            isPass ? '✅ Cleaning Verified by Gemini AI' : '❌ Cleaning Not Verified',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: isPass ? AppTheme.success : AppTheme.error,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),

          // Confidence & Garbage Metrics
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildStatItem('AI Confidence', '${(verification.confidence * 100).toStringAsFixed(1)}%'),
              _buildStatItem('Garbage Before', '${verification.garbageBefore}'),
              _buildStatItem('Garbage After', '${verification.garbageAfter}'),
            ],
          ),
          const SizedBox(height: 16),

          if (verification.cleaningStartedAt != null || verification.cleaningCompletedAt != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
              decoration: BoxDecoration(
                color: AppTheme.surfaceVariant.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  if (verification.cleaningStartedAt != null)
                    Text(
                      'Started: ${_formatTime(verification.cleaningStartedAt!)}',
                      style: TextStyle(fontSize: 11, color: AppTheme.onSurface.withValues(alpha: 0.7), fontWeight: FontWeight.w600),
                    ),
                  if (verification.cleaningCompletedAt != null)
                    Text(
                      'Completed: ${_formatTime(verification.cleaningCompletedAt!)}',
                      style: TextStyle(fontSize: 11, color: AppTheme.onSurface.withValues(alpha: 0.7), fontWeight: FontWeight.w600),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.surfaceVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('AI Remarks:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                const SizedBox(height: 4),
                Text(
                  verification.remarks.isNotEmpty ? verification.remarks : (isPass ? 'Garbage substantially reduced.' : 'Garbage area still requires further cleaning.'),
                  style: const TextStyle(fontStyle: FontStyle.italic, fontSize: 13),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          if (isPass)
            ElevatedButton.icon(
              onPressed: () {
                // Return to task list
                Navigator.pop(context);
              },
              icon: const Icon(Icons.check_circle_outline_rounded),
              label: const Text('Marked as Resolved'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.success,
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 44),
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _showImageSourcePicker(false),
                    icon: const Icon(Icons.camera_alt_rounded),
                    label: const Text('Retake After Photo'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _analyze,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Retry Verification'),
                    style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primary, foregroundColor: Colors.white),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildStatItem(String label, String value) {
    return Column(
      children: [
        Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        const SizedBox(height: 4),
        Text(label, style: const TextStyle(color: AppTheme.onSurface, fontSize: 11)),
      ],
    );
  }

  String _formatTime(DateTime dt) {
    return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  Widget _buildInstructionBullet(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('• ', style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primary, fontSize: 14)),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 13, color: AppTheme.onSurface.withValues(alpha: 0.85)),
            ),
          ),
        ],
      ),
    );
  }
}
