import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/auth_provider.dart';
import '../../core/api_client.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../shared/api/users_api.dart';
import '../../shared/components/app_card.dart';
import '../../shared/components/buttons.dart';
import '../../shared/components/section_header.dart';
import '../../shared/components/status_badge.dart';
import '../../shared/providers/admin_profile_providers.dart';
import '../../shared/providers/system_config_provider.dart';
import '../../shared/providers/available_tasks_provider.dart';
import '../worker_manager/worker_manager_screen.dart';
import '../gvp_manager/gvp_manager_screen.dart';
import '../complaints/admin_complaints_screen.dart';

class AdminProfileScreen extends ConsumerStatefulWidget {
  const AdminProfileScreen({super.key});

  @override
  ConsumerState<AdminProfileScreen> createState() => _AdminProfileScreenState();
}

class _AdminProfileScreenState extends ConsumerState<AdminProfileScreen> {
  bool _updatingConfig = false;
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

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Logout', style: TextStyle(fontWeight: FontWeight.bold)),
        content: const Text('Are you sure you want to log out of the Admin Control Center?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.error,
              foregroundColor: Colors.white,
            ),
            child: const Text('Logout'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
      ref.read(authProvider.notifier).logout();
    }
  }

  void _showEditProfileDialog() {
    final user = ref.read(authProvider).user;
    final nameController = TextEditingController(text: user?.name ?? '');
    final avatarController = TextEditingController(text: user?.avatarUrl ?? '');
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Edit Admin Profile', style: TextStyle(fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: 'Full Name', prefixIcon: Icon(Icons.person)),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: avatarController,
                  decoration: const InputDecoration(labelText: 'Profile Photo URL', prefixIcon: Icon(Icons.link)),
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
              onPressed: isSaving
                  ? null
                  : () async {
                      setDialogState(() => isSaving = true);
                      try {
                        final dio = ref.read(apiClientProvider);
                        await dio.put('/api/users/profile', data: {
                          'name': nameController.text.trim(),
                          'avatarUrl': avatarController.text.trim(),
                        });
                        await ref.read(authProvider.notifier).checkAuth();
                        if (ctx.mounted) {
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Profile updated successfully!'), backgroundColor: AppTheme.primary),
                          );
                        }
                      } catch (e) {
                        if (ctx.mounted) {
                          setDialogState(() => isSaving = false);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(e.toString()), backgroundColor: AppTheme.error),
                          );
                        }
                      }
                    },
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primary, foregroundColor: Colors.white, minimumSize: const Size(100, 40)),
              child: isSaving ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  void _showChangePasswordDialog() {
    final currentPassController = TextEditingController();
    final newPassController = TextEditingController();
    final confirmPassController = TextEditingController();
    bool isChanging = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Change Password', style: TextStyle(fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: currentPassController,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Current Password', prefixIcon: Icon(Icons.lock_outline)),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: newPassController,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'New Password (min 6 chars)', prefixIcon: Icon(Icons.lock_rounded)),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: confirmPassController,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Confirm New Password', prefixIcon: Icon(Icons.check_circle_outline)),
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
              onPressed: isChanging
                  ? null
                  : () async {
                      final currentPass = currentPassController.text.trim();
                      final newPass = newPassController.text.trim();
                      final confirmPass = confirmPassController.text.trim();

                      if (currentPass.isEmpty || newPass.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please fill all password fields')));
                        return;
                      }
                      if (newPass.length < 6) {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('New password must be at least 6 characters')));
                        return;
                      }
                      if (newPass != confirmPass) {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('New passwords do not match')));
                        return;
                      }

                      setDialogState(() => isChanging = true);
                      try {
                        final dio = ref.read(apiClientProvider);
                        await dio.put('/api/users/change-password', data: {
                          'currentPassword': currentPass,
                          'newPassword': newPass,
                        });
                        if (ctx.mounted) {
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Password changed successfully!'), backgroundColor: AppTheme.primary),
                          );
                        }
                      } catch (e) {
                        if (ctx.mounted) {
                          setDialogState(() => isChanging = false);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(e.toString()), backgroundColor: AppTheme.error),
                          );
                        }
                      }
                    },
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primary, foregroundColor: Colors.white, minimumSize: const Size(100, 40)),
              child: isChanging ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Update Password'),
            ),
          ],
        ),
      ),
    );
  }

  IconData _getIconData(String iconName) {
    switch (iconName) {
      case 'report_rounded':
        return Icons.report_rounded;
      case 'verified_rounded':
        return Icons.verified_rounded;
      case 'warning_rounded':
        return Icons.warning_rounded;
      case 'location_on_rounded':
        return Icons.location_on_rounded;
      default:
        return Icons.info_rounded;
    }
  }

  BadgeType _getHealthBadgeType(String status) {
    switch (status.toLowerCase()) {
      case 'online':
        return BadgeType.success;
      case 'degraded':
        return BadgeType.warning;
      case 'offline':
      default:
        return BadgeType.error;
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final statsAsync = ref.watch(adminStatsProvider);
    final activityAsync = ref.watch(adminActivityProvider);
    final healthAsync = ref.watch(adminHealthProvider);
    final systemConfigAsync = ref.watch(systemConfigProvider);
    final assignmentStatsAsync = ref.watch(assignmentStatsProvider);

    final allowSelfAssign = systemConfigAsync.value?.allowWorkerSelfAssignment ?? true;

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text(
          'Admin Profile & Control Center',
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
            tooltip: 'Refresh System Info',
            onPressed: () {
              // ignore: unused_result
              ref.refresh(adminStatsProvider);
              // ignore: unused_result
              ref.refresh(adminActivityProvider);
              // ignore: unused_result
              ref.refresh(adminHealthProvider);
              // ignore: unused_result
              ref.refresh(systemConfigProvider);
              // ignore: unused_result
              ref.refresh(assignmentStatsProvider);
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          // ignore: unused_result
          ref.refresh(adminStatsProvider);
          // ignore: unused_result
          ref.refresh(adminActivityProvider);
          // ignore: unused_result
          ref.refresh(adminHealthProvider);
          // ignore: unused_result
          ref.refresh(systemConfigProvider);
          // ignore: unused_result
          ref.refresh(assignmentStatsProvider);
        },
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20.0, 16.0, 20.0, 100.0), // Bottom padding for floating nav
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Admin Profile Header Card
              AppCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Stack(
                          children: [
                            CircleAvatar(
                              radius: 36,
                              backgroundColor: AppTheme.primary.withValues(alpha: 0.1),
                              backgroundImage: AppConstants.getAvatarProvider(user?.avatarUrl),
                              child: AppConstants.getAvatarProvider(user?.avatarUrl) == null
                                  ? Text(
                                      user?.name.isNotEmpty == true ? user!.name.substring(0, 1).toUpperCase() : 'A',
                                      style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: AppTheme.primary),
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
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user?.name ?? 'Admin User',
                                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                user?.email ?? 'admin@sgms.com',
                                style: const TextStyle(color: AppTheme.onSurface, fontSize: 13),
                              ),
                              const SizedBox(height: 8),
                              const Wrap(
                                spacing: 8,
                                children: [
                                  StatusBadge(text: 'ADMIN', type: BadgeType.info),
                                  StatusBadge(text: 'ACTIVE', type: BadgeType.success),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Divider(),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.shield_outlined, size: 16, color: AppTheme.secondary),
                            const SizedBox(width: 6),
                            const Text('System Level: Super Admin', style: TextStyle(fontSize: 12, color: AppTheme.secondary, fontWeight: FontWeight.w600)),
                          ],
                        ),
                        Row(
                          children: [
                            const Icon(Icons.verified_user_outlined, size: 16, color: AppTheme.primary),
                            const SizedBox(width: 6),
                            const Text('JWT Authenticated', style: TextStyle(fontSize: 12, color: AppTheme.primary, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // HYBRID TASK ASSIGNMENT SETTINGS & BREAKDOWN
              const SectionHeader(title: 'Hybrid Task Assignment System', subtitle: 'Admin assignment & Worker self-claim configuration'),
              const SizedBox(height: 12),

              AppCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Allow Worker Self-Assignment',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                allowSelfAssign ? 'Workers can claim available tasks' : 'Self-assignment disabled by Officer',
                                style: TextStyle(fontSize: 12, color: AppTheme.onSurface.withOpacity(0.7)),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: allowSelfAssign,
                          activeColor: AppTheme.primary,
                          onChanged: _updatingConfig
                              ? null
                              : (val) async {
                                  setState(() => _updatingConfig = true);
                                  try {
                                    await ref.read(systemConfigProvider.notifier).updateConfig(allowWorkerSelfAssignment: val);
                                    if (mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text(val ? 'Worker Self-Assignment ENABLED' : 'Worker Self-Assignment DISABLED'),
                                          backgroundColor: val ? AppTheme.primary : AppTheme.warning,
                                        ),
                                      );
                                    }
                                  } catch (e) {
                                    if (mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text('Failed to update setting: $e'), backgroundColor: AppTheme.error),
                                      );
                                    }
                                  } finally {
                                    if (mounted) setState(() => _updatingConfig = false);
                                  }
                                },
                        ),
                      ],
                    ),
                    const Divider(height: 24),

                    // Assignment Source Breakdown Statistics
                    assignmentStatsAsync.when(
                      data: (asData) {
                        final officerCount = asData['officerAssigned'] ?? 0;
                        final workerCount = asData['workerSelfAssigned'] ?? 0;
                        final unassignedCount = asData['unassigned'] ?? 0;

                        return Row(
                          children: [
                            Expanded(
                              child: Column(
                                children: [
                                  Text('$officerCount', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppTheme.primary)),
                                  const SizedBox(height: 2),
                                  const Text('Officer Assigned', style: TextStyle(fontSize: 11)),
                                ],
                              ),
                            ),
                            Container(width: 1, height: 30, color: Colors.grey[300]),
                            Expanded(
                              child: Column(
                                children: [
                                  Text('$workerCount', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppTheme.secondary)),
                                  const SizedBox(height: 2),
                                  const Text('Worker Claimed', style: TextStyle(fontSize: 11)),
                                ],
                              ),
                            ),
                            Container(width: 1, height: 30, color: Colors.grey[300]),
                            Expanded(
                              child: Column(
                                children: [
                                  Text('$unassignedCount', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppTheme.warning)),
                                  const SizedBox(height: 2),
                                  const Text('Unassigned', style: TextStyle(fontSize: 11)),
                                ],
                              ),
                            ),
                          ],
                        );
                      },
                      loading: () => const Center(child: CircularProgressIndicator()),
                      error: (_, __) => const Text('Stats unavailable', style: TextStyle(fontSize: 12)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // System Overview Statistics Section
              const SectionHeader(title: 'System Overview', subtitle: 'Real-time metrics from MongoDB'),
              const SizedBox(height: 12),

              statsAsync.when(
                data: (stats) => GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.45,
                  children: [
                    _buildOverviewCard('Total GVPs', '${stats.totalGvps}', Icons.location_on_rounded, AppTheme.secondary),
                    _buildOverviewCard('Active GVPs', '${stats.activeGvps}', Icons.radar_rounded, AppTheme.primary),
                    _buildOverviewCard('Total Complaints', '${stats.totalComplaints}', Icons.assignment_rounded, AppTheme.accent),
                    _buildOverviewCard('Open Complaints', '${stats.openComplaints}', Icons.report_problem_rounded, AppTheme.error),
                    _buildOverviewCard('Resolved Complaints', '${stats.resolvedComplaints}', Icons.check_circle_rounded, AppTheme.success),
                    _buildOverviewCard('Active Workers', '${stats.activeWorkers}', Icons.engineering_rounded, AppTheme.secondary),
                    _buildOverviewCard('Cleanliness Score', '${stats.cleanlinessScore}%', Icons.analytics_rounded, AppTheme.primary),
                    _buildOverviewCard('AI Pass Rate', '${stats.aiVerificationPassRate}%', Icons.auto_awesome_rounded, AppTheme.success),
                  ],
                ),
                loading: () => const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator())),
                error: (err, _) => AppCard(child: Center(child: Text('Failed to load stats: ${err.toString()}'))),
              ),
              const SizedBox(height: 24),

              // System Performance & Analytics
              const SectionHeader(title: 'System Performance'),
              const SizedBox(height: 12),

              statsAsync.when(
                data: (stats) {
                  final compResRatio = stats.totalComplaints > 0 ? (stats.resolvedComplaints / stats.totalComplaints) : 0.0;
                  final verifPassRatio = stats.totalVerifications > 0 ? (stats.passedVerifications / stats.totalVerifications) : 1.0;
                  final workerActRatio = stats.totalWorkers > 0 ? (stats.activeWorkers / stats.totalWorkers) : 1.0;
                  final gvpActRatio = stats.totalGvps > 0 ? (stats.activeGvps / stats.totalGvps) : 1.0;

                  return AppCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        _buildProgressRow('Complaint Resolution', '${stats.resolvedComplaints} / ${stats.totalComplaints}', compResRatio, AppTheme.primary),
                        const SizedBox(height: 14),
                        _buildProgressRow('AI Verification', '${stats.passedVerifications} / ${stats.totalVerifications}', verifPassRatio, AppTheme.success),
                        const SizedBox(height: 14),
                        _buildProgressRow('Worker Activity', '${stats.activeWorkers} / ${stats.totalWorkers} Active', workerActRatio, AppTheme.secondary),
                        const SizedBox(height: 14),
                        _buildProgressRow('GVP Active Status', '${stats.activeGvps} / ${stats.totalGvps}', gvpActRatio, AppTheme.accent),
                      ],
                    ),
                  );
                },
                loading: () => const SizedBox.shrink(),
                error: (_, __) => const SizedBox.shrink(),
              ),
              const SizedBox(height: 24),

              // Recent System Activity Section
              const SectionHeader(title: 'Recent System Activity'),
              const SizedBox(height: 12),

              activityAsync.when(
                data: (activities) {
                  if (activities.isEmpty) {
                    return const AppCard(padding: EdgeInsets.all(20), child: Center(child: Text('No recent system activity logged.')));
                  }
                  return AppCard(
                    padding: const EdgeInsets.all(0),
                    child: ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: activities.length,
                      separatorBuilder: (ctx, i) => Divider(height: 1, color: AppTheme.onSurface.withValues(alpha: 0.1)),
                      itemBuilder: (context, index) {
                        final act = activities[index];
                        final timeStr = '${act.timestamp.day}/${act.timestamp.month} ${act.timestamp.hour.toString().padLeft(2, '0')}:${act.timestamp.minute.toString().padLeft(2, '0')}';
                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor: AppTheme.primary.withValues(alpha: 0.1),
                            child: Icon(_getIconData(act.icon), color: AppTheme.primary, size: 20),
                          ),
                          title: Text(act.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                          subtitle: Text(act.description, style: const TextStyle(fontSize: 12, color: AppTheme.onSurface)),
                          trailing: Text(timeStr, style: const TextStyle(fontSize: 11, color: Colors.grey)),
                        );
                      },
                    ),
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (err, _) => AppCard(padding: const EdgeInsets.all(16), child: Text(err.toString())),
              ),
              const SizedBox(height: 24),

              // System Health Section
              const SectionHeader(title: 'System Health & Services'),
              const SizedBox(height: 12),

              healthAsync.when(
                data: (health) => AppCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      _buildHealthRow('Backend REST API', health.backendApi.status, health.backendApi.details),
                      const Divider(),
                      _buildHealthRow('MongoDB Database', health.mongoDb.status, health.mongoDb.details),
                      const Divider(),
                      _buildHealthRow('FastAPI Service', health.aiService.status, health.aiService.details),
                      const Divider(),
                      _buildHealthRow('Gemini AI Model', health.gemini.status, health.gemini.details),
                      const Divider(),
                      _buildHealthRow('Image Uploads', health.cloudinary.status, health.cloudinary.details),
                    ],
                  ),
                ),
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (err, _) => AppCard(padding: const EdgeInsets.all(16), child: Text(err.toString())),
              ),
              const SizedBox(height: 24),

              // Quick Actions Section
              const SectionHeader(title: 'Quick Admin Actions'),
              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (ctx) => const WorkerManagerScreen())),
                      icon: const Icon(Icons.people_rounded),
                      label: const Text('Manage Workers'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (ctx) => const GvpManagerScreen())),
                      icon: const Icon(Icons.location_on_rounded),
                      label: const Text('Manage GVPs'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (ctx) => const AdminComplaintsScreen())),
                      icon: const Icon(Icons.report_rounded),
                      label: const Text('View Complaints'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (ctx) => const AdminComplaintsScreen())),
                      icon: const Icon(Icons.auto_awesome_rounded),
                      label: const Text('AI Verification'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 28),

              // Profile Settings Actions
              const SectionHeader(title: 'Account Settings'),
              const SizedBox(height: 12),

              AppCard(
                padding: const EdgeInsets.all(4),
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.edit_rounded, color: AppTheme.primary),
                      title: const Text('Edit Profile'),
                      subtitle: const Text('Update name and profile photo'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: _showEditProfileDialog,
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.lock_rounded, color: AppTheme.secondary),
                      title: const Text('Change Password'),
                      subtitle: const Text('Update security credentials'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: _showChangePasswordDialog,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),

              PrimaryButton(
                text: 'Log Out of Control Center',
                onPressed: _logout,
                backgroundColor: AppTheme.error,
                icon: Icons.logout_rounded,
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOverviewCard(String title, String value, IconData icon, Color color) {
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(icon, color: color, size: 22),
              Text(
                value,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              ),
            ],
          ),
          Text(
            title,
            style: const TextStyle(fontSize: 11, color: AppTheme.onSurface, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Widget _buildProgressRow(String label, String valueText, double progress, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            Text(valueText, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: color)),
          ],
        ),
        const SizedBox(height: 6),
        LinearProgressIndicator(
          value: progress.clamp(0.0, 1.0),
          backgroundColor: color.withValues(alpha: 0.15),
          valueColor: AlwaysStoppedAnimation<Color>(color),
          minHeight: 6,
          borderRadius: BorderRadius.circular(3),
        ),
      ],
    );
  }

  Widget _buildHealthRow(String service, String status, String details) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(service, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                Text(details, style: const TextStyle(fontSize: 12, color: AppTheme.onSurface)),
              ],
            ),
          ),
          StatusBadge(text: status, type: _getHealthBadgeType(status)),
        ],
      ),
    );
  }
}
