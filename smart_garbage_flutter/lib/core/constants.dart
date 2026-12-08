import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';

/// App-wide constants for JanSwachh.
/// API base URL is set via --dart-define=API_BASE_URL=... at build time.
/// Falls back to 10.0.2.2 for Android emulator and 127.0.0.1 for web/desktop.
class AppConstants {
  AppConstants._();

  static String get apiBaseUrl {
    // 1. Fully explicit override (e.g. Production URL)
    const exactUrl = String.fromEnvironment('API_BASE_URL');
    if (exactUrl.isNotEmpty) return exactUrl;

    // 2. Clean Dev Config for Physical Devices (Wi-Fi/Hotspot or USB ADB Reverse)
    // Usage: --dart-define=DEV_HOST=192.168.x.x or --dart-define=DEV_HOST=127.0.0.1
    const devHost = String.fromEnvironment('DEV_HOST');
    if (devHost.isNotEmpty) return 'http://$devHost:5000';

    // 3. Defaults
    if (kIsWeb) return 'http://127.0.0.1:5000';
    try {
      // Emulator default
      if (Platform.isAndroid) return 'http://10.0.2.2:5000';
    } catch (_) {}
    return 'http://127.0.0.1:5000';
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
