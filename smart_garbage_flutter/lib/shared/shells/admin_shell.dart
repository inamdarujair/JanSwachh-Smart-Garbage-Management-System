import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../admin/dashboard/admin_dashboard_screen.dart';
import '../../admin/gvp_manager/gvp_manager_screen.dart';
import '../../admin/complaint_review/complaint_review_screen.dart';
import '../../admin/worker_manager/worker_manager_screen.dart';
import '../../admin/map/admin_map_screen.dart';
import '../../admin/profile/admin_profile_screen.dart';
import '../../admin/routes/admin_routes_screen.dart';
import '../../core/auth_provider.dart';
import '../../core/theme.dart';

class AdminShell extends ConsumerStatefulWidget {
  const AdminShell({super.key});

  @override
  ConsumerState<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends ConsumerState<AdminShell> {
  int _currentIndex = 0;

  final List<Widget> _screens = const [
    AdminDashboardScreen(),
    GvpManagerScreen(),
    ComplaintReviewScreen(),
    WorkerManagerScreen(),
    AdminMapScreen(),
    AdminRoutesScreen(),
  ];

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

    return Scaffold(
      extendBody: true,
      backgroundColor: AppTheme.background,
      appBar: _currentIndex == 0
          ? AppBar(
              backgroundColor: AppTheme.surface,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              scrolledUnderElevation: 1,
              title: InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const AdminProfileScreen()),
                  );
                },
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4.0, horizontal: 4.0),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: AppTheme.primary.withValues(alpha: 0.12),
                        backgroundImage: (user?.avatarUrl != null && user!.avatarUrl!.startsWith('http'))
                            ? NetworkImage(user.avatarUrl!)
                            : null,
                        child: (user?.avatarUrl == null || !user!.avatarUrl!.startsWith('http'))
                            ? const Icon(Icons.admin_panel_settings_rounded, color: AppTheme.primary, size: 20)
                            : null,
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            user?.name ?? 'Admin',
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppTheme.onBackground),
                          ),
                          Row(
                            children: [
                              Text(
                                'Control Center',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: AppTheme.onSurface.withValues(alpha: 0.7),
                                ),
                              ),
                              Icon(Icons.chevron_right_rounded, size: 14, color: AppTheme.onSurface.withValues(alpha: 0.7)),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                IconButton(
                  icon: const Icon(Icons.account_circle_rounded, color: AppTheme.onBackground),
                  tooltip: 'Admin Profile',
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const AdminProfileScreen()),
                    );
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.logout_rounded, color: AppTheme.error),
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
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: AppTheme.primary.withValues(alpha: 0.12),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: BottomNavigationBar(
              currentIndex: _currentIndex,
              onTap: (i) => setState(() => _currentIndex = i),
              type: BottomNavigationBarType.fixed,
              backgroundColor: AppTheme.surface,
              selectedItemColor: AppTheme.primary,
              unselectedItemColor: AppTheme.onSurface.withValues(alpha: 0.5),
              selectedFontSize: 11,
              unselectedFontSize: 11,
              elevation: 0,
              items: const [
                BottomNavigationBarItem(
                  icon: Icon(Icons.dashboard_outlined),
                  activeIcon: Icon(Icons.dashboard_rounded),
                  label: 'Overview',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.location_on_outlined),
                  activeIcon: Icon(Icons.location_on_rounded),
                  label: 'GVPs',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.report_outlined),
                  activeIcon: Icon(Icons.report_rounded),
                  label: 'Issues',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.people_outlined),
                  activeIcon: Icon(Icons.people_rounded),
                  label: 'Team',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.map_outlined),
                  activeIcon: Icon(Icons.map_rounded),
                  label: 'Maps',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.alt_route_outlined),
                  activeIcon: Icon(Icons.alt_route_rounded),
                  label: 'Routes',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
