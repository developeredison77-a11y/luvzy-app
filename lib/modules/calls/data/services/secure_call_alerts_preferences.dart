import '../../../../core/storage/secure_storage_service.dart';
import '../../domain/services/call_device_services.dart';

/// [CallAlertsPreferences] in the app's key/value store.
class SecureCallAlertsPreferences implements CallAlertsPreferences {
  const SecureCallAlertsPreferences(this._storage);

  static const autoPromptKey = 'luvzy_call_alerts_auto_prompted';
  static const explainedKey = 'luvzy_call_alerts_explained';

  final SecureStorageService _storage;

  @override
  Future<bool> claimAutoPrompt() async {
    try {
      if (await _storage.read(autoPromptKey) != null) return false;
      await _storage.write(autoPromptKey, '1');
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> explained() async {
    try {
      return await _storage.read(explainedKey) != null;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> markExplained() async {
    try {
      await _storage.write(explainedKey, '1');
    } catch (_) {}
  }
}
