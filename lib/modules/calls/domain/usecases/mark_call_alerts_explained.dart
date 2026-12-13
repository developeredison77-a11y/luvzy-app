import '../services/call_device_services.dart';

class MarkCallAlertsExplained {
  const MarkCallAlertsExplained(this._preferences);

  final CallAlertsPreferences _preferences;

  Future<void> call() => _preferences.markExplained();
}
