import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../worker/assignments/worker_assignments_screen.dart';
import '../../worker/route_map/worker_route_screen.dart';
import '../../worker/cleaning_proof/cleaning_proof_screen.dart';
import '../../worker/gvp/worker_gvp_screen.dart';
import '../../worker/profile/worker_profile_screen.dart';
import '../../worker/assignments/available_tasks_screen.dart';
import '../../core/auth_provider.dart';
import '../../core/auth_service.dart';
import '../../core/theme.dart';

class WorkerShell extends ConsumerStatefulWidget {
  const WorkerShell({super.key});

  @override
  ConsumerState<WorkerShell> createState() => _WorkerShellState();
}

class _WorkerShellState extends ConsumerState<WorkerShell> {
  int _currentIndex = 0;
  bool _updatingDuty = false;

  final List<Widget> _screens = const [
    WorkerAssignmentsScreen(),
    AvailableTasksScreen(),
    WorkerRouteScreen(),
    CleaningProofScreen(),
    WorkerGVPScreen(),
    WorkerProfileScreen(),
  ];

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

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Logout', style: TextStyle(fontWeight: FontWeight.bold)),
        content: const Text('Are you sure you want to logout?'),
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
              minimumSize: const Size(80, 40),
            ),
            child: const Text('Logout'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      ref.read(authProvider.notifier).logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final isOnDuty = user?.isOnDuty ?? true;

    return Scaffold(
      extendBody: true,
      appBar: _currentIndex != 5
          ? AppBar(
              backgroundColor: AppTheme.surface,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              scrolledUnderElevation: 1,
              title: GestureDetector(
                onTap: () => setState(() => _currentIndex = 5),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: AppTheme.primary.withValues(alpha: 0.12),
                      child: Text(
                        user?.name.isNotEmpty == true ? user!.name.substring(0, 1).toUpperCase() : 'W',
                        style: const TextStyle(color: AppTheme.primary, fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          user?.name ?? 'Worker',
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppTheme.onBackground),
                        ),
                        Row(
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isOnDuty ? AppTheme.success : AppTheme.onSurface.withValues(alpha: 0.4),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              isOnDuty ? 'ON DUTY' : 'OFF DUTY',
                              style: TextStyle(
                                fontSize: 10,
                                color: isOnDuty ? AppTheme.success : AppTheme.onSurface.withValues(alpha: 0.6),
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.2,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              actions: [
                // Interactive ON DUTY / OFF DUTY Toggle Button
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: _updatingDuty ? null : () => _toggleDutyStatus(isOnDuty),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: isOnDuty ? AppTheme.primary.withValues(alpha: 0.1) : AppTheme.surfaceVariant,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: isOnDuty ? AppTheme.primary.withValues(alpha: 0.3) : AppTheme.onSurface.withValues(alpha: 0.1),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _updatingDuty
                                ? const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2))
                                : Icon(
                                    isOnDuty ? Icons.toggle_on_rounded : Icons.toggle_off_rounded,
                                    color: isOnDuty ? AppTheme.primary : AppTheme.onSurface.withValues(alpha: 0.6),
                                    size: 18,
                                  ),
                            const SizedBox(width: 4),
                            Text(
                              isOnDuty ? 'ON' : 'OFF',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: isOnDuty ? AppTheme.primary : AppTheme.onSurface.withValues(alpha: 0.7),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.person_outline_rounded, color: AppTheme.onBackground, size: 20),
                  tooltip: 'Profile',
                  onPressed: () => setState(() => _currentIndex = 5),
                ),
                IconButton(
                  icon: const Icon(Icons.logout_rounded, color: AppTheme.onBackground, size: 20),
                  tooltip: 'Logout',
                  onPressed: _logout,
                ),
                const SizedBox(width: 4),
              ],
            )
          : null,
      body: _screens[_currentIndex],
      bottomNavigationBar: SafeArea(
        child: Container(
          margin: const EdgeInsets.only(left: 12, right: 12, bottom: 12),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: AppTheme.primary.withValues(alpha: 0.08),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
            border: Border.all(
              color: AppTheme.onSurface.withValues(alpha: 0.06),
              width: 1,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: BottomNavigationBar(
              currentIndex: _currentIndex,
              type: BottomNavigationBarType.fixed,
              backgroundColor: Colors.transparent,
              elevation: 0,
              selectedItemColor: AppTheme.primary,
              unselectedItemColor: AppTheme.onSurface.withValues(alpha: 0.5),
              selectedLabelStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
              unselectedLabelStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.w500),
              onTap: (i) => setState(() => _currentIndex = i),
              items: const [
                BottomNavigationBarItem(
                  icon: Icon(Icons.assignment_outlined, size: 20),
                  activeIcon: Icon(Icons.assignment_rounded, size: 20),
                  label: 'My Tasks',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.add_task_outlined, size: 20),
                  activeIcon: Icon(Icons.add_task_rounded, size: 20),
                  label: 'Available',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.map_outlined, size: 20),
                  activeIcon: Icon(Icons.map_rounded, size: 20),
                  label: 'Route',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.camera_alt_outlined, size: 20),
                  activeIcon: Icon(Icons.camera_alt_rounded, size: 20),
                  label: 'Proof',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.location_on_outlined, size: 20),
                  activeIcon: Icon(Icons.location_on_rounded, size: 20),
                  label: 'GVPs',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.person_outline_rounded, size: 20),
                  activeIcon: Icon(Icons.person_rounded, size: 20),
                  label: 'Profile',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
