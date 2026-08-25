import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'secure_storage.dart';

/// Watches the stored role in secure storage.
/// Returns null → user is not logged in → show AuthScreen.
/// Returns role string → route to appropriate shell.
final sessionRoleProvider = FutureProvider<String?>((ref) async {
  final storage = ref.watch(secureStorageProvider);
  return getStoredRole(storage);
});
