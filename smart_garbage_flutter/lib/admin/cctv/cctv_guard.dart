import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/auth_provider.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';

/// Access guard for Phase 1 CCTV Surveillance screens.
/// Guarantees that only users with role == [AppConstants.roleAdmin] can view CCTV contents.
/// If an unauthorized or unauthenticated user reaches this screen, a secure fallback is displayed.
class AdminCctvGuard extends ConsumerWidget {
  final Widget child;

  const AdminCctvGuard({
    super.key,
    required this.child,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authProvider);
    final user = authState.user;
    final isAdmin = authState.isAuthenticated && user != null && user.role == AppConstants.roleAdmin;

    if (!isAdmin) {
      return Scaffold(
        backgroundColor: AppTheme.background,
        appBar: AppBar(
          title: const Text('Access Denied'),
          backgroundColor: AppTheme.surface,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.error.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.security_rounded,
                    color: AppTheme.error,
                    size: 48,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Admin Authorization Required',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.onBackground,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                const Text(
                  'The CCTV Surveillance module is restricted to Municipal Administrators. Server-side role validation must also be enforced in Phase 2.',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppTheme.onSurface,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.arrow_back_rounded),
                  label: const Text('Return to Safe Dashboard'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return child;
  }
}
