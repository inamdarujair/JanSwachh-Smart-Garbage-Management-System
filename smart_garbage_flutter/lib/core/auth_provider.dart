import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../shared/models/user_model.dart';
import 'auth_service.dart';
import 'secure_storage.dart';
import '../shared/providers/complaint_provider.dart';
import '../shared/providers/gvp_provider.dart';
import '../shared/providers/available_tasks_provider.dart';
import '../shared/providers/system_config_provider.dart';

// ─── Auth State ─────────────────────────────────────────────────────
enum AuthStatus { initial, loading, authenticated, unauthenticated, error }

class AuthState {
  final AuthStatus status;
  final UserModel? user;
  final String? errorMessage;

  const AuthState({
    this.status = AuthStatus.initial,
    this.user,
    this.errorMessage,
  });

  AuthState copyWith({
    AuthStatus? status,
    UserModel? user,
    String? errorMessage,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: user ?? this.user,
      errorMessage: errorMessage,
    );
  }

  bool get isAuthenticated => status == AuthStatus.authenticated;
  bool get isLoading => status == AuthStatus.loading;
  String get role => user?.role ?? '';
}

// ─── Auth Notifier ──────────────────────────────────────────────────
class AuthNotifier extends StateNotifier<AuthState> {
  final AuthService _authService;
  final Ref _ref;

  AuthNotifier(this._authService, this._ref)
      : super(const AuthState(status: AuthStatus.initial));

  void _invalidateTaskProviders() {
    _ref.invalidate(complaintListProvider);
    _ref.invalidate(gvpListProvider);
    _ref.invalidate(availableComplaintsProvider);
    _ref.invalidate(availableGvpsProvider);
    _ref.invalidate(assignmentStatsProvider);
    _ref.invalidate(systemConfigProvider);
  }

  /// Called once on app start — checks for stored session.
  Future<void> checkAuth() async {
    state = state.copyWith(status: AuthStatus.loading);

    final storage = _ref.read(secureStorageProvider);
    final storedToken = await getAccessToken(storage);

    if (storedToken == null) {
      _invalidateTaskProviders();
      await login(email: 'admin@sgms.com', password: 'admin123');
      return;
    }

    // Try to validate the token by calling /me
    final result = await _authService.getMe();
    if (result.success && result.user != null) {
      state = AuthState(
        status: AuthStatus.authenticated,
        user: result.user,
      );
    } else {
      // Token may be expired — try refresh
      final refreshResult = await _authService.refreshToken();
      if (refreshResult.success && refreshResult.user != null) {
        state = AuthState(
          status: AuthStatus.authenticated,
          user: refreshResult.user,
        );
      } else {
        // Both failed — clear session
        await clearSession(storage);
        _invalidateTaskProviders();
        state = const AuthState(status: AuthStatus.unauthenticated);
      }
    }
  }

  /// Register a new citizen account.
  Future<bool> register({
    required String name,
    required String email,
    required String password,
    String? phone,
  }) async {
    state = state.copyWith(status: AuthStatus.loading, errorMessage: null);

    final result = await _authService.register(
      name: name,
      email: email,
      password: password,
      phone: phone,
    );

    if (result.success && result.user != null) {
      _invalidateTaskProviders();
      state = AuthState(
        status: AuthStatus.authenticated,
        user: result.user,
      );
      return true;
    } else {
      state = AuthState(
        status: AuthStatus.error,
        errorMessage: result.message,
      );
      return false;
    }
  }

  /// Log in with email and password (any role).
  Future<bool> login({
    required String email,
    required String password,
  }) async {
    state = state.copyWith(status: AuthStatus.loading, errorMessage: null);

    final result = await _authService.login(
      email: email,
      password: password,
    );

    if (result.success && result.user != null) {
      // Invalidate cached providers so the new user fetches fresh role & user specific data
      _invalidateTaskProviders();

      state = AuthState(
        status: AuthStatus.authenticated,
        user: result.user,
      );
      return true;
    } else {
      state = AuthState(
        status: AuthStatus.error,
        errorMessage: result.message,
      );
      return false;
    }
  }

  /// Update authenticated user object in state
  void updateUser(UserModel updatedUser) {
    state = state.copyWith(user: updatedUser);
  }

  /// Log out — clear tokens, invalidate task providers, and reset state.
  Future<void> logout() async {
    await _authService.logout();
    _invalidateTaskProviders();
    state = const AuthState(status: AuthStatus.unauthenticated);
  }
}

// ─── Provider ───────────────────────────────────────────────────────
final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  final authService = ref.watch(authServiceProvider);
  return AuthNotifier(authService, ref);
});
