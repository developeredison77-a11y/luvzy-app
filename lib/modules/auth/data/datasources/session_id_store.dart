import 'dart:math';

import '../../../../core/storage/secure_storage_service.dart';

/// An opaque id for the current sign-in. A new one is made every time a
/// token is issued (login, phone link, registration) and it is forgotten at
/// sign-out, so "the same session" survives app restarts but never a new
/// login. It is not derived from the bearer token.
class SessionIdStore {
  const SessionIdStore(this._storage);

  static const key = 'luvzy_session_id';

  final SecureStorageService _storage;

  /// The id of the current sign-in, or null when none was recorded (signed
  /// out, a session older than this feature, or unreadable storage).
  Future<String?> read() async {
    try {
      final value = await _storage.read(key);
      return value == null || value.isEmpty ? null : value;
    } catch (_) {
      return null;
    }
  }

  /// Starts a new session id.
  Future<void> begin() async {
    final random = Random.secure();
    final bytes = List.generate(
      8,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    try {
      await _storage.write(
        key,
        '${DateTime.now().microsecondsSinceEpoch.toRadixString(16)}-$bytes',
      );
    } catch (_) {}
  }

  Future<void> clear() async {
    try {
      await _storage.delete(key);
    } catch (_) {}
  }
}
