import '../../../../core/storage/secure_storage_service.dart';
import '../../domain/services/call_device_services.dart';

/// [CallAlertsPreferences] in the app's key/value store.
class SecureCallAlertsPreferences implements CallAlertsPreferences {
  const SecureCallAlertsPreferences(this._storage, {this.appVersion});

  static const autoPromptKey = 'luvzy_call_alerts_auto_prompted';
  static const explainedKey = 'luvzy_call_alerts_explained';
  static const batteryDismissedKey = 'luvzy_call_alerts_battery_dismissed';

  final SecureStorageService _storage;

  /// The running app version; the battery advice stays dismissed only for
  /// the version it was dismissed in. Without it the dismissal is per
  /// install.
  final Future<String> Function()? appVersion;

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

  Future<String> _version() async {
    try {
      return await appVersion?.call() ?? '';
    } catch (_) {
      return '';
    }
  }

  @override
  Future<bool> batteryAdviceDismissed() async {
    try {
      return await _storage.read(batteryDismissedKey) == await _version();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> dismissBatteryAdvice() async {
    try {
      await _storage.write(batteryDismissedKey, await _version());
    } catch (_) {}
  }
}
