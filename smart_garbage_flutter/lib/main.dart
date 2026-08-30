import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/theme.dart';
import 'core/constants.dart';
import 'core/auth_provider.dart';
import 'auth/auth_screen.dart';
import 'shared/shells/citizen_shell.dart';
import 'shared/shells/worker_shell.dart';
import 'shared/shells/admin_shell.dart';

void main() {
  runApp(
    const ProviderScope(
      child: SGMSApp(),
    ),
  );
}

class SGMSApp extends StatelessWidget {
  const SGMSApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: const AuthGate(),
    );
  }
}

/// AuthGate reads auth state from AuthNotifier.
/// - loading   → Splash screen
/// - authenticated → Route to role-specific shell
/// - unauthenticated / error → AuthScreen
class AuthGate extends ConsumerStatefulWidget {
  const AuthGate({super.key});

  @override
  ConsumerState<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends ConsumerState<AuthGate> {
  @override
  void initState() {
    super.initState();
    // Check for existing session on app start
    Future.microtask(() {
      ref.read(authProvider.notifier).checkAuth();
    });
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);

    switch (authState.status) {
      case AuthStatus.initial:
        return const _SplashScreen();

      case AuthStatus.loading:
        if (authState.user != null) {
          return _getShellForUserRole(authState.user!.role);
        }
        return const AuthScreen();

      case AuthStatus.authenticated:
        final role = authState.user?.role ?? '';
        return _getShellForUserRole(role);

      case AuthStatus.unauthenticated:
      case AuthStatus.error:
        return const AuthScreen();
    }
  }

  Widget _getShellForUserRole(String role) {
    switch (role) {
      case AppConstants.roleCitizen:
        return const CitizenShell();
      case AppConstants.roleWorker:
        return const WorkerShell();
      case AppConstants.roleAdmin:
        return const AdminShell();
      default:
        return const AuthScreen();
    }
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.recycling_rounded, size: 64, color: AppTheme.primary),
            const SizedBox(height: 24),
            const Text(
              AppConstants.appName,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: AppTheme.primary,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              AppConstants.appSubtitle,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppTheme.onBackground.withValues(alpha: 0.6),
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            const CircularProgressIndicator(color: AppTheme.primary, strokeWidth: 2),
          ],
        ),
      ),
    );
  }
}
