import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'constants.dart';

/// Secure storage provider — one instance across the app.
final secureStorageProvider = Provider<FlutterSecureStorage>((_) {
  return const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );
});

/// Reads the stored role from secure storage.
/// Returns null if no token is present (user not logged in).
Future<String?> getStoredRole(FlutterSecureStorage storage) async {
  return storage.read(key: AppConstants.userRoleKey);
}

/// Reads the access token.
Future<String?> getAccessToken(FlutterSecureStorage storage) async {
  return storage.read(key: AppConstants.accessTokenKey);
}

/// Saves tokens and role after login.
Future<void> saveSession(
  FlutterSecureStorage storage, {
  required String accessToken,
  required String refreshToken,
  required String role,
}) async {
  await Future.wait([
    storage.write(key: AppConstants.accessTokenKey, value: accessToken),
    storage.write(key: AppConstants.refreshTokenKey, value: refreshToken),
    storage.write(key: AppConstants.userRoleKey, value: role),
  ]);
}

/// Clears all stored session data on logout.
Future<void> clearSession(FlutterSecureStorage storage) async {
  await storage.deleteAll();
}
