import '../services/call_device_services.dart';

class DismissBatteryAdvice {
  const DismissBatteryAdvice(this._preferences);

  final CallAlertsPreferences _preferences;

  Future<void> call() => _preferences.dismissBatteryAdvice();
}
