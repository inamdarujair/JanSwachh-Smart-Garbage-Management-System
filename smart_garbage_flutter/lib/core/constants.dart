/// App-wide constants for SGMS.
/// API base URL is set via --dart-define=API_BASE_URL=... at build time.
/// Falls back to localhost for development.
class AppConstants {
  AppConstants._();

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://192.168.31.9:5000',
  );

  static const String appName = 'Smart Garbage Management';
  static const String appVersion = '1.0.0';

  // JWT storage keys
  static const String accessTokenKey = 'sgms_access_token';
  static const String refreshTokenKey = 'sgms_refresh_token';
  static const String userRoleKey = 'sgms_user_role';

  // Roles
  static const String roleCitizen = 'citizen';
  static const String roleWorker = 'worker';
  static const String roleAdmin = 'admin';

  // API endpoints
  static const String healthEndpoint = '/health';
  static const String loginEndpoint = '/api/auth/login';
  static const String registerEndpoint = '/api/auth/register';
  static const String refreshEndpoint = '/api/auth/refresh';
  static const String logoutEndpoint = '/api/auth/logout';
  static const String meEndpoint = '/api/auth/me';

  // GVP endpoints (Phase 4)
  static const String gvpEndpoint = '/api/gvp';
  static const String gvpDetectEndpoint = '/api/gvp/detect';
  static const String gvpConfigEndpoint = '/api/gvp/config';
}
