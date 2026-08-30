import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'constants.dart';

/// Secure storage provider — one instance across the app.
final secureStorageProvider = Provider<FlutterSecureStorage>((_) {
  return const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );
});

String? _cachedAccessToken;
String? _cachedRefreshToken;
String? _cachedRole;

/// Reads the stored role from secure storage (in-memory fast path + storage fallback).
Future<String?> getStoredRole(FlutterSecureStorage storage) async {
  if (_cachedRole != null) return _cachedRole;
  _cachedRole = await storage.read(key: AppConstants.userRoleKey);
  return _cachedRole;
}

/// Reads the access token (in-memory fast path + storage fallback).
Future<String?> getAccessToken(FlutterSecureStorage storage) async {
  if (_cachedAccessToken != null) return _cachedAccessToken;
  _cachedAccessToken = await storage.read(key: AppConstants.accessTokenKey);
  return _cachedAccessToken;
}

/// Reads the refresh token (in-memory fast path + storage fallback).
Future<String?> getRefreshToken(FlutterSecureStorage storage) async {
  if (_cachedRefreshToken != null) return _cachedRefreshToken;
  _cachedRefreshToken = await storage.read(key: AppConstants.refreshTokenKey);
  return _cachedRefreshToken;
}

/// Saves tokens and role after login. Updates in-memory cache instantly.
Future<void> saveSession(
  FlutterSecureStorage storage, {
  required String accessToken,
  required String refreshToken,
  required String role,
}) async {
  _cachedAccessToken = accessToken;
  _cachedRefreshToken = refreshToken;
  _cachedRole = role;
  await Future.wait([
    storage.write(key: AppConstants.accessTokenKey, value: accessToken),
    storage.write(key: AppConstants.refreshTokenKey, value: refreshToken),
    storage.write(key: AppConstants.userRoleKey, value: role),
  ]);
}

/// Clears all stored session data on logout.
Future<void> clearSession(FlutterSecureStorage storage) async {
  _cachedAccessToken = null;
  _cachedRefreshToken = null;
  _cachedRole = null;
  await storage.deleteAll();
}
