import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'constants.dart';
import 'secure_storage.dart';

import 'auth_provider.dart';

/// Dio singleton — used by all services.
/// Includes JWT auth interceptor that:
///   1. Injects Authorization header on every request
///   2. On 401 — attempts token refresh, retries original request
final apiClientProvider = Provider<Dio>((ref) {
  final storage = ref.watch(secureStorageProvider);

  final dio = Dio(
    BaseOptions(
      baseUrl: AppConstants.apiBaseUrl,
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 45),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
    ),
  );

  // ─── Auth interceptor ────────────────────────────────────────────
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) async {
        // Inject JWT token into every request
        final token = await getAccessToken(storage);
        if (token != null) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        handler.next(options);
      },
      onError: (error, handler) async {
        // On 401 — attempt token refresh
        if (error.response?.statusCode == 401) {
          final refreshed = await _tryRefreshToken(storage, dio);
          if (refreshed) {
            // Retry the failed request with the new token
            final token = await getAccessToken(storage);
            final opts = error.requestOptions;
            opts.headers['Authorization'] = 'Bearer $token';
            try {
              final response = await dio.fetch(opts);
              return handler.resolve(response);
            } catch (e) {
              return handler.next(error);
            }
          } else {
            // Token refresh failed or session is invalid — logout user safely
            ref.read(authProvider.notifier).logout();
          }
        }
        handler.next(error);
      },
    ),
  );

  // Request logging in debug builds only (never expose tokens/bodies in release APK)
  if (kDebugMode) {
    dio.interceptors.add(
      LogInterceptor(
        requestBody: false,
        responseBody: false,
        logPrint: (obj) => debugPrint('[API] $obj'),
      ),
    );
  }

  return dio;
});

/// Attempts to refresh the access token using the stored refresh token.
/// Returns true if successful.
Future<bool> _tryRefreshToken(
  FlutterSecureStorage storage,
  Dio dio,
) async {
  try {
    final refreshToken = await storage.read(key: AppConstants.refreshTokenKey);
    if (refreshToken == null) return false;

    // Use a separate Dio call to avoid interceptor loops
    final freshDio = Dio(
      BaseOptions(
        baseUrl: AppConstants.apiBaseUrl,
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 30),
      ),
    );
    final response = await freshDio.post(
      AppConstants.refreshEndpoint,
      data: {'refreshToken': refreshToken},
    );

    if (response.data['success'] == true) {
      await saveSession(
        storage,
        accessToken: response.data['accessToken'],
        refreshToken: response.data['refreshToken'],
        role: response.data['user']['role'],
      );
      return true;
    }
    return false;
  } catch (_) {
    return false;
  }
}

// ignore: avoid_print
void debugPrint(String message) => print(message);

