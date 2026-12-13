import '../services/call_device_services.dart';

class HasExplainedCallAlerts {
  const HasExplainedCallAlerts(this._preferences);

  final CallAlertsPreferences _preferences;

  Future<bool> call() => _preferences.explained();
}
