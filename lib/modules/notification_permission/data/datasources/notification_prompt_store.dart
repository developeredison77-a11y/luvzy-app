import '../../../../core/storage/secure_storage_service.dart';

/// What this device remembers about asking for permissions.
class NotificationPromptStore {
  const NotificationPromptStore(this._storage);

  /// The system notification prompt was requested at least once; tells
  /// "never asked" from "asked and refused", which the platform reports
  /// alike.
  static const requestedKey = 'luvzy_notif_prompt_requested';

  /// The sign-in (session id) the permissions page was last considered for.
  static const promptedSessionKey = 'luvzy_perm_prompt_session';

  final SecureStorageService _storage;

  Future<bool> requested() async {
    try {
      return await _storage.read(requestedKey) != null;
    } catch (_) {
      return true;
    }
  }

  Future<void> markRequested() async {
    try {
      await _storage.write(requestedKey, '1');
    } catch (_) {}
  }

  /// True when [sessionId] was not recorded yet; records it. Unreadable or
  /// unwritable storage answers false: never open the page on every launch.
  Future<bool> claimSession(String sessionId) async {
    try {
      if (await _storage.read(promptedSessionKey) == sessionId) return false;
      await _storage.write(promptedSessionKey, sessionId);
      return true;
    } catch (_) {
      return false;
    }
  }
}
