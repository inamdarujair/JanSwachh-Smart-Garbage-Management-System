import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/auth_provider.dart';
import '../../core/auth_service.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../shared/api/users_api.dart';
import '../../shared/components/app_card.dart';
import '../../shared/components/status_badge.dart';
import '../../shared/providers/gvp_provider.dart';
import '../../shared/providers/complaint_provider.dart';

class WorkerProfileScreen extends ConsumerStatefulWidget {
  const WorkerProfileScreen({super.key});

  @override
  ConsumerState<WorkerProfileScreen> createState() => _WorkerProfileScreenState();
}

class _WorkerProfileScreenState extends ConsumerState<WorkerProfileScreen> {
  bool _updatingDuty = false;
  bool _isUploadingPhoto = false;

  Future<void> _pickAndUploadPhoto(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: source, maxWidth: 1024, maxHeight: 1024, imageQuality: 85);
      if (picked == null) return;

      setState(() => _isUploadingPhoto = true);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Uploading profile photo...'), duration: Duration(seconds: 2)),
        );
      }

      final updatedUser = await ref.read(usersApiProvider).uploadProfilePhoto(File(picked.path));
      ref.read(authProvider.notifier).updateUser(updatedUser);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile photo updated successfully!'), backgroundColor: AppTheme.success),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to upload photo: $e'), backgroundColor: AppTheme.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploadingPhoto = false);
    }
  }

  Future<void> _removePhoto() async {
    try {
      setState(() => _isUploadingPhoto = true);
      final updatedUser = await ref.read(usersApiProvider).removeProfilePhoto();
      ref.read(authProvider.notifier).updateUser(updatedUser);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: const Text('Profile photo removed'), backgroundColor: AppTheme.secondary),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to remove photo: $e'), backgroundColor: AppTheme.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploadingPhoto = false);
    }
  }

  void _showPhotoOptions(BuildContext context) {
    final user = ref.read(authProvider).user;
    final hasPhoto = user?.avatarUrl != null && user!.avatarUrl!.trim().isNotEmpty;

    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Profile Photo', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(Icons.photo_camera_rounded, color: AppTheme.primary),
                title: const Text('Take Photo'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAndUploadPhoto(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_rounded, color: AppTheme.secondary),
                title: const Text('Choose from Gallery'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAndUploadPhoto(ImageSource.gallery);
                },
              ),
              if (hasPhoto)
                ListTile(
                  leading: const Icon(Icons.delete_outline_rounded, color: AppTheme.error),
                  title: const Text('Remove Photo', style: TextStyle(color: AppTheme.error)),
                  onTap: () {
                    Navigator.pop(ctx);
                    _removePhoto();
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  BadgeType _workloadBadgeType(String workload) {
    switch (workload.toUpperCase()) {
      case 'HIGH':
        return BadgeType.error;
      case 'MEDIUM':
        return BadgeType.warning;
      case 'LOW':
      default:
        return BadgeType.success;
    }
  }

  Future<void> _toggleDutyStatus(bool currentIsOnDuty) async {
    final nextStatus = currentIsOnDuty ? 'OFF_DUTY' : 'ON_DUTY';
    setState(() => _updatingDuty = true);

    try {
      final res = await ref.read(authServiceProvider).updateDutyStatus(nextStatus);
      if (res.success) {
        await ref.read(authProvider.notifier).checkAuth();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Duty status updated to ${nextStatus == 'ON_DUTY' ? '🟢 ON DUTY' : '⚪ OFF DUTY'}'),
              backgroundColor: nextStatus == 'ON_DUTY' ? AppTheme.primary : Colors.grey[700],
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(res.message), backgroundColor: AppTheme.error),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update duty status: $e'), backgroundColor: AppTheme.error),
        );
      }
    } finally {
      if (mounted) setState(() => _updatingDuty = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final gvpsAsync = ref.watch(gvpListProvider);
    final complaintsAsync = ref.watch(complaintListProvider);

    final gvpCount = gvpsAsync.value?.length ?? 0;
    final complaints = complaintsAsync.value ?? [];
    final completedCount = complaints.where((c) => c.status == 'Resolved').length;
    final inProgressCount = complaints.where((c) => c.status == 'In Progress').length;
    final pendingCount = complaints.where((c) => c.status != 'Resolved' && c.status != 'In Progress').length;
    final totalTasks = gvpCount + complaints.length;
    final activeCount = pendingCount + inProgressCount;
    final completionRate = totalTasks > 0 ? ((completedCount / totalTasks) * 100).round() : 100;

    String workload = 'LOW';
    if (activeCount > 7) {
      workload = 'HIGH';
    } else if (activeCount >= 4) {
      workload = 'MEDIUM';
    }

    final experience = user != null && user.experience > 0 ? user.experience : 3;
    final isOnDuty = user?.isOnDuty ?? true;

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text(
          'My Profile & Performance',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: AppTheme.onBackground),
        ),
        backgroundColor: AppTheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 1,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 100), // Bottom padding for floating nav
        children: [
          // Header Profile Card
          AppCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Stack(
                  children: [
                    CircleAvatar(
                      radius: 36,
                      backgroundColor: AppTheme.primary.withValues(alpha: 0.12),
                      backgroundImage: AppConstants.getAvatarProvider(user?.avatarUrl),
                      child: AppConstants.getAvatarProvider(user?.avatarUrl) == null
                          ? Text(
                              user?.name.isNotEmpty == true ? user!.name.substring(0, 1).toUpperCase() : 'W',
                              style: const TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.primary,
                              ),
                            )
                          : null,
                    ),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: GestureDetector(
                        onTap: () => _showPhotoOptions(context),
                        child: Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            color: AppTheme.primary,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.15),
                                blurRadius: 4,
                              )
                            ],
                          ),
                          child: _isUploadingPhoto
                              ? const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : const Icon(Icons.camera_alt_rounded, size: 12, color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  user?.name ?? 'Worker Account',
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppTheme.onBackground),
                ),
                const SizedBox(height: 2),
                Text(
                  user?.email ?? 'worker@sgms.com',
                  style: TextStyle(color: AppTheme.onSurface.withValues(alpha: 0.7), fontSize: 13),
                ),
                const SizedBox(height: 14),

                // Duty Toggle Card inside Profile Header
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: (isOnDuty ? AppTheme.primary : AppTheme.onSurface.withValues(alpha: 0.5)).withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: (isOnDuty ? AppTheme.primary : AppTheme.onSurface.withValues(alpha: 0.3)).withValues(alpha: 0.2),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isOnDuty ? AppTheme.success : AppTheme.onSurface.withValues(alpha: 0.4),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            isOnDuty ? 'ON DUTY' : 'OFF DUTY',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              color: isOnDuty ? AppTheme.success : AppTheme.onSurface.withValues(alpha: 0.7),
                            ),
                          ),
                        ],
                      ),
                      Switch(
                        value: isOnDuty,
                        activeColor: AppTheme.primary,
                        onChanged: _updatingDuty ? null : (val) => _toggleDutyStatus(isOnDuty),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    StatusBadge(text: '$workload WORKLOAD', type: _workloadBadgeType(workload)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Info Cards
          Row(
            children: [
              Expanded(
                child: AppCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Text('Role', style: TextStyle(fontSize: 12, color: AppTheme.onSurface.withValues(alpha: 0.7), fontWeight: FontWeight.w500)),
                      const SizedBox(height: 4),
                      Text(user?.role.toUpperCase() ?? 'WORKER', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppTheme.onBackground)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Text('Experience', style: TextStyle(fontSize: 12, color: AppTheme.onSurface.withValues(alpha: 0.7), fontWeight: FontWeight.w500)),
                      const SizedBox(height: 4),
                      Text('$experience Years', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppTheme.secondary)),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          const Text(
            'My Performance Summary',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppTheme.onBackground),
          ),
          const SizedBox(height: 12),

          // Completion Progress Box
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Completion Rate', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppTheme.onBackground)),
                    Text('$completionRate%', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.primary)),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: completionRate / 100.0,
                    minHeight: 8,
                    backgroundColor: AppTheme.surfaceVariant,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      completionRate >= 80
                          ? AppTheme.success
                          : (completionRate >= 50 ? AppTheme.warning : AppTheme.error),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Stats Grid
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 2.0,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            children: [
              _statCard('Assigned GVPs', '$gvpCount', Icons.location_on_rounded, AppTheme.secondary),
              _statCard('Completed', '$completedCount', Icons.check_circle_rounded, AppTheme.primary),
              _statCard('In Progress', '$inProgressCount', Icons.autorenew_rounded, AppTheme.warning),
              _statCard('Pending', '$pendingCount', Icons.pending_actions_rounded, AppTheme.accent),
            ],
          ),
          const SizedBox(height: 28),

          // Logout Button
          ElevatedButton.icon(
            onPressed: () async {
              final confirm = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Logout'),
                  content: const Text('Are you sure you want to logout?'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                    ElevatedButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      style: ElevatedButton.styleFrom(backgroundColor: AppTheme.error),
                      child: const Text('Logout'),
                    ),
                  ],
                ),
              );
              if (confirm == true && mounted) {
                Navigator.of(context).popUntil((route) => route.isFirst);
                ref.read(authProvider.notifier).logout();
              }
            },
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Logout Account'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.error,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statCard(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(width: 10),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: color)),
              Text(label, style: const TextStyle(fontSize: 11, color: AppTheme.onSurface)),
            ],
          ),
        ],
      ),
    );
  }
}
