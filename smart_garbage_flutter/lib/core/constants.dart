import 'package:flutter/widgets.dart';

/// App-wide constants for JanSwachh.
/// Defaults to the live production Render backend over HTTPS.
/// Can be overridden at build time via:
///   --dart-define=API_BASE_URL=https://...
///   --dart-define=DEV_HOST=10.0.2.2 (or LAN IP for local dev)
class AppConstants {
  AppConstants._();

  static const String productionApiBaseUrl =
      'https://janswachh-smart-garbage-management-system.onrender.com';

  static String get apiBaseUrl {
    // 1. Fully explicit override
    const exactUrl = String.fromEnvironment('API_BASE_URL');
    if (exactUrl.isNotEmpty) {
      return exactUrl.replaceFirst(RegExp(r'/+$'), '');
    }

    // 2. Local development host override (e.g. 10.0.2.2 for emulator or LAN IP)
    const devHost = String.fromEnvironment('DEV_HOST');
    if (devHost.isNotEmpty) return 'http://$devHost:5000';

    // 3. Default live production backend (HTTPS)
    return productionApiBaseUrl;
  }

  static const String appName = 'JanSwachh';
  static const String appSubtitle = 'Smart Waste Management & Civic Cleanliness Platform';
  static const String appVersion = '1.0.0';

  static ImageProvider? getAvatarProvider(String? avatarUrl) {
    if (avatarUrl == null || avatarUrl.trim().isEmpty) return null;
    final url = avatarUrl.trim();
    if (url.startsWith('http://') || url.startsWith('https://')) {
      return NetworkImage(url);
    }
    if (url.startsWith('/')) {
      return NetworkImage('$apiBaseUrl$url');
    }
    return NetworkImage('$apiBaseUrl/$url');
  }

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
