import '../services/call_device_services.dart';

class HasDismissedBatteryAdvice {
  const HasDismissedBatteryAdvice(this._preferences);

  final CallAlertsPreferences _preferences;

  Future<bool> call() => _preferences.batteryAdviceDismissed();
}
