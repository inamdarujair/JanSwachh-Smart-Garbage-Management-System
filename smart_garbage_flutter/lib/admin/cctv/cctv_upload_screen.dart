import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/theme.dart';
import '../../shared/components/app_card.dart';
import '../../shared/components/app_text_field.dart';
import '../../shared/components/section_header.dart';
import '../../shared/providers/gvp_provider.dart';
import '../../shared/models/gvp_model.dart';
import 'cctv_guard.dart';
import 'providers/cctv_provider.dart';

class CctvUploadScreen extends ConsumerStatefulWidget {
  const CctvUploadScreen({super.key});

  @override
  ConsumerState<CctvUploadScreen> createState() => _CctvUploadScreenState();
}

class _CctvUploadScreenState extends ConsumerState<CctvUploadScreen> {
  final _formKey = GlobalKey<FormState>();
  final _cameraNameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  XFile? _selectedVideo;
  int _videoSizeBytes = 0;
  String? _validationError;
  String? _selectedGvpId;
  bool _isValidating = false;

  static const List<String> _allowedExtensions = ['mp4', 'mov', 'avi', 'mkv'];
  static const int _maxFileSizeBytes = 100 * 1024 * 1024; // 100 MB

  @override
  void dispose() {
    _cameraNameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickVideo() async {
    setState(() {
      _isValidating = true;
      _validationError = null;
    });

    try {
      final XFile? video = await _picker.pickVideo(
        source: ImageSource.gallery,
        maxDuration: const Duration(minutes: 10),
      );

      if (video == null) {
        setState(() => _isValidating = false);
        return;
      }

      final file = File(video.path);
      final size = await file.length();
      final ext = video.name.split('.').last.toLowerCase();

      // Validation
      if (!_allowedExtensions.contains(ext)) {
        setState(() {
          _validationError = 'Unsupported format (.$ext). Supported: MP4, MOV, AVI, MKV.';
          _selectedVideo = null;
          _videoSizeBytes = 0;
          _isValidating = false;
        });
        return;
      }

      if (size > _maxFileSizeBytes) {
        setState(() {
          _validationError = 'File exceeds maximum size limit of 100 MB (${(size / (1024 * 1024)).toStringAsFixed(1)} MB).';
          _selectedVideo = null;
          _videoSizeBytes = 0;
          _isValidating = false;
        });
        return;
      }

      setState(() {
        _selectedVideo = video;
        _videoSizeBytes = size;
        _validationError = null;
        _isValidating = false;
        if (_cameraNameController.text.trim().isEmpty) {
          // Default camera name suggestion from filename
          _cameraNameController.text = 'Camera — ${video.name.replaceAll(RegExp(r'\.[a-zA-Z0-9]+$'), '')}';
        }
      });
    } catch (e) {
      setState(() {
        _validationError = 'Failed to pick video: $e';
        _isValidating = false;
      });
    }
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }



  bool _isUploading = false;

  Future<void> _uploadVideo({required bool triggerAnalyze}) async {
    if (_selectedVideo == null) {
      setState(() => _validationError = 'Please select a recorded video first.');
      return;
    }

    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isUploading = true;
      _validationError = null;
    });

    try {
      final file = File(_selectedVideo!.path);
      final cameraSource = _cameraNameController.text.trim();
      final desc = _descriptionController.text.trim().isEmpty ? null : _descriptionController.text.trim();

      final videoItem = await ref.read(cctvProvider.notifier).uploadVideoFile(
        file: file,
        cameraSource: cameraSource,
        description: desc,
        associatedGvpId: _selectedGvpId,
        triggerAnalyze: triggerAnalyze,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            triggerAnalyze
                ? 'Video "${videoItem.fileName}" uploaded & queued for background AI analysis.'
                : 'Video "${videoItem.fileName}" uploaded successfully.',
          ),
          backgroundColor: AppTheme.primary,
        ),
      );

      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isUploading = false;
        _validationError = 'Upload failed: $e';
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Upload failed: $e'),
          backgroundColor: AppTheme.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final gvpState = ref.watch(gvpListProvider);

    return AdminCctvGuard(
      child: Scaffold(
        backgroundColor: AppTheme.background,
        appBar: AppBar(
          backgroundColor: AppTheme.surface,
          title: const Text(
            'Upload Recorded CCTV',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeader(
                  title: 'Select Video File',
                  subtitle: 'Supported formats: MP4, MOV, AVI, MKV (Max 100 MB)',
                ),
                const SizedBox(height: 12),

                // Video File Picker Card
                AppCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      if (_selectedVideo == null) ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 24),
                          decoration: BoxDecoration(
                            color: AppTheme.surfaceVariant,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppTheme.onSurface.withValues(alpha: 0.15),
                              style: BorderStyle.solid,
                              width: 1.2,
                            ),
                          ),
                          child: Column(
                            children: [
                              _isValidating
                                  ? const CircularProgressIndicator()
                                  : const Icon(
                                      Icons.cloud_upload_outlined,
                                      size: 48,
                                      color: AppTheme.primary,
                                    ),
                              const SizedBox(height: 12),
                              const Text(
                                'Select CCTV footage from device storage',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.onBackground,
                                ),
                              ),
                              const SizedBox(height: 14),
                              ElevatedButton.icon(
                                onPressed: _isValidating ? null : _pickVideo,
                                icon: const Icon(Icons.video_library_rounded, size: 18),
                                label: const Text('Choose Video File'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppTheme.primary,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ] else ...[
                        // Selected File Info Card
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppTheme.primary.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.videocam_rounded,
                                color: AppTheme.primary,
                                size: 30,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _selectedVideo!.name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      color: AppTheme.onBackground,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Size: ${_formatSize(_videoSizeBytes)}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppTheme.onSurface,
                                    ),
                                  ),
                                  Text(
                                    _selectedVideo!.path,
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: AppTheme.onSurface.withValues(alpha: 0.7),
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.change_circle_outlined, color: AppTheme.secondary),
                              tooltip: 'Change Video',
                              onPressed: _pickVideo,
                            ),
                          ],
                        ),
                      ],

                      if (_validationError != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppTheme.error.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.error_outline_rounded, color: AppTheme.error, size: 18),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _validationError!,
                                  style: const TextStyle(fontSize: 12, color: AppTheme.error),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Metadata Form Section
                const SectionHeader(
                  title: 'Metadata & Location Association',
                  subtitle: 'Specify camera source details and optional GVP point',
                ),
                const SizedBox(height: 12),

                AppCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppTextField(
                        label: 'Camera / Source Name',
                        hint: 'e.g. Thane Station West — Gate 2',
                        controller: _cameraNameController,
                        prefixIcon: Icons.camera_alt_rounded,
                        validator: (val) {
                          if (val == null || val.trim().isEmpty) {
                            return 'Camera source name is required';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),

                      AppTextField(
                        label: 'Description / Notes (Optional)',
                        hint: 'e.g. Surveillance clip of evening market dumping activity',
                        controller: _descriptionController,
                        prefixIcon: Icons.notes_rounded,
                        maxLines: 2,
                      ),
                      const SizedBox(height: 16),

                      // GVP Association Dropdown
                      const Text(
                        'Associated GVP Hotspot (Optional)',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppTheme.onBackground),
                      ),
                      const SizedBox(height: 6),
                      gvpState.when(
                        data: (gvps) {
                          return DropdownButtonFormField<String>(
                            isExpanded: true,
                            initialValue: _selectedGvpId,
                            decoration: InputDecoration(
                              hintText: 'Select existing GVP or leave unassigned',
                              prefixIcon: const Icon(Icons.location_on_outlined, color: AppTheme.primary),
                              filled: true,
                              fillColor: AppTheme.surfaceVariant,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide.none,
                              ),
                            ),
                            items: [
                              const DropdownMenuItem<String>(
                                value: null,
                                child: Text('No GVP Association (General)'),
                              ),
                              ...gvps.map((GVPModel gvp) {
                                return DropdownMenuItem<String>(
                                  value: gvp.id,
                                  child: Text(
                                    '${gvp.address} (${gvp.severity})',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                );
                              }),
                            ],
                            onChanged: (val) {
                              setState(() {
                                _selectedGvpId = val;
                              });
                            },
                          );
                        },
                        loading: () => const LinearProgressIndicator(),
                        error: (_, __) => const Text('GVP list unavailable for association'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),

                if (_isUploading) ...[
                  const LinearProgressIndicator(),
                  const SizedBox(height: 12),
                  const Center(
                    child: Text(
                      'Uploading video to JANSwachh CCTV storage...',
                      style: TextStyle(fontSize: 12, color: AppTheme.primary, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // Action Buttons
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _isUploading ? null : () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.onSurface,
                          side: BorderSide(color: AppTheme.onSurface.withValues(alpha: 0.3)),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _isUploading ? null : () => _uploadVideo(triggerAnalyze: false),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.surfaceVariant,
                          foregroundColor: AppTheme.onBackground,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        icon: const Icon(Icons.cloud_upload_outlined, size: 18),
                        label: const Text('Upload Only', style: TextStyle(fontWeight: FontWeight.w600)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Primary Analyze Action Button
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _isUploading ? null : () => _uploadVideo(triggerAnalyze: true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      elevation: 2,
                    ),
                    icon: _isUploading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                          )
                        : const Icon(Icons.auto_awesome_rounded, size: 20),
                    label: Text(
                      _isUploading ? 'Uploading & Queuing...' : 'Upload & Analyze Video',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
