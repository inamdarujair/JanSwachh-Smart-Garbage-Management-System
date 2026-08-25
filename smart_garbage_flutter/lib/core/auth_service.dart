import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../shared/models/user_model.dart';
import 'constants.dart';
import 'secure_storage.dart';

/// Auth result returned from register/login/refresh.
class AuthResult {
  final bool success;
  final String message;
  final UserModel? user;
  final String? accessToken;
  final String? refreshToken;

  const AuthResult({
    required this.success,
    required this.message,
    this.user,
    this.accessToken,
    this.refreshToken,
  });
}

/// AuthService — handles all auth API calls.
/// Uses a separate Dio instance (no interceptors) to avoid circular
/// dependencies with the main apiClient's token-refresh interceptor.
class AuthService {
  final Dio _dio;
  final FlutterSecureStorage _storage;

  AuthService(this._dio, this._storage);

  // ─── Register (citizen only) ────────────────────────────────────
  Future<AuthResult> register({
    required String name,
    required String email,
    required String password,
    String? phone,
  }) async {
    try {
      final response = await _dio.post(
        AppConstants.registerEndpoint,
        data: {
          'name': name,
          'email': email,
          'password': password,
          if (phone != null && phone.isNotEmpty) 'phone': phone,
        },
      );

      final data = response.data;
      if (data['success'] == true) {
        final user = UserModel.fromJson(data['user']);
        await saveSession(
          _storage,
          accessToken: data['accessToken'],
          refreshToken: data['refreshToken'],
          role: user.role,
        );
        return AuthResult(
          success: true,
          message: data['message'] ?? 'Registration successful',
          user: user,
          accessToken: data['accessToken'],
          refreshToken: data['refreshToken'],
        );
      }
      return AuthResult(
        success: false,
        message: data['error'] ?? 'Registration failed',
      );
    } on DioException catch (e) {
      return AuthResult(
        success: false,
        message: _extractError(e),
      );
    }
  }

  // ─── Login (all roles) ──────────────────────────────────────────
  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    try {
      print('=== FLUTTER LOGIN DEBUG ===');
      print('URL: ${AppConstants.apiBaseUrl}${AppConstants.loginEndpoint}');
      print('Email: "$email"');
      print('Password: "$password"');
      print('===========================');

      final response = await _dio.post(
        AppConstants.loginEndpoint,
        data: {'email': email, 'password': password},
      );

      print('=== FLUTTER LOGIN RESPONSE ===');
      print('Status: ${response.statusCode}');
      print('Data: ${response.data}');
      print('==============================');

      final data = response.data;
      if (data['success'] == true) {
        final user = UserModel.fromJson(data['user']);
        
        await saveSession(
          _storage,
          accessToken: data['accessToken'],
          refreshToken: data['refreshToken'],
          role: user.role,
        );
        
        return AuthResult(
          success: true,
          message: data['message'] ?? 'Login successful',
          user: user,
          accessToken: data['accessToken'],
          refreshToken: data['refreshToken'],
        );
      }
      
      return AuthResult(
        success: false,
        message: data['error'] ?? 'Login failed',
      );
    } on DioException catch (e) {
      print('=== FLUTTER LOGIN DIO ERROR ===');
      print('Status Code: ${e.response?.statusCode}');
      print('Error Data: ${e.response?.data}');
      print('Message: ${e.message}');
      print('===============================');
      return AuthResult(
        success: false,
        message: _extractError(e),
      );
    }
  }

  // ─── Refresh token ──────────────────────────────────────────────
  Future<AuthResult> refreshToken() async {
    try {
      final storedRefresh = await _storage.read(
        key: AppConstants.refreshTokenKey,
      );
      if (storedRefresh == null) {
        return const AuthResult(
          success: false,
          message: 'No refresh token available',
        );
      }

      final response = await _dio.post(
        AppConstants.refreshEndpoint,
        data: {'refreshToken': storedRefresh},
      );

      final data = response.data;
      if (data['success'] == true) {
        final user = UserModel.fromJson(data['user']);
        await saveSession(
          _storage,
          accessToken: data['accessToken'],
          refreshToken: data['refreshToken'],
          role: user.role,
        );
        return AuthResult(
          success: true,
          message: 'Token refreshed',
          user: user,
          accessToken: data['accessToken'],
          refreshToken: data['refreshToken'],
        );
      }
      return const AuthResult(success: false, message: 'Refresh failed');
    } on DioException catch (e) {
      return AuthResult(success: false, message: _extractError(e));
    }
  }

  // ─── Get current user profile ───────────────────────────────────
  Future<AuthResult> getMe() async {
    try {
      final token = await getAccessToken(_storage);
      if (token == null) {
        return const AuthResult(
          success: false,
          message: 'Not authenticated',
        );
      }

      final response = await _dio.get(
        AppConstants.meEndpoint,
        options: Options(
          headers: {'Authorization': 'Bearer $token'},
        ),
      );

      final data = response.data;
      if (data['success'] == true) {
        final user = UserModel.fromJson(data['user']);
        return AuthResult(success: true, message: 'OK', user: user);
      }
      return const AuthResult(success: false, message: 'Failed to get profile');
    } on DioException catch (e) {
      return AuthResult(success: false, message: _extractError(e));
    }
  }

  // ─── Update duty status (Worker ON_DUTY / OFF_DUTY) ───────────
  Future<AuthResult> updateDutyStatus(String dutyStatus) async {
    try {
      final token = await getAccessToken(_storage);
      if (token == null) {
        return const AuthResult(success: false, message: 'Not authenticated');
      }

      final response = await _dio.put(
        '/api/auth/duty-status',
        data: {'dutyStatus': dutyStatus},
        options: Options(
          headers: {'Authorization': 'Bearer $token'},
        ),
      );

      final data = response.data;
      if (data['success'] == true) {
        final user = UserModel.fromJson(data['user']);
        return AuthResult(
          success: true,
          message: data['message'] ?? 'Duty status updated',
          user: user,
        );
      }
      return AuthResult(success: false, message: data['error'] ?? 'Failed to update duty status');
    } on DioException catch (e) {
      return AuthResult(success: false, message: _extractError(e));
    }
  }

  // ─── Logout ─────────────────────────────────────────────────────
  Future<void> logout() async {
    try {
      await _dio.post(AppConstants.logoutEndpoint);
    } catch (_) {
      // Ignore network errors — clear local tokens regardless
    }
    await clearSession(_storage);
  }

  // ─── Extract user-friendly error from DioException ──────────────
  String _extractError(DioException e) {
    if (e.response?.data is Map) {
      final msg = e.response!.data['error'];
      if (msg is String && msg.isNotEmpty) return msg;
    }
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout) {
      return 'Connection timed out. Check your network.';
    }
    if (e.type == DioExceptionType.connectionError) {
      return 'Cannot connect to server. Is the backend running?';
    }
    return e.message ?? 'An unexpected error occurred';
  }
}

/// Provider for AuthService — uses a bare Dio (no interceptors) plus secure storage.
final authServiceProvider = Provider<AuthService>((ref) {
  final dio = Dio(
    BaseOptions(
      baseUrl: AppConstants.apiBaseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 15),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
    ),
  );
  final storage = ref.watch(secureStorageProvider);
  return AuthService(dio, storage);
});
