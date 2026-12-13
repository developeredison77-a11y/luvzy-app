import '../services/call_device_services.dart';

/// True once per install: the moment to explain call alerts unasked.
class ClaimCallAlertsAutoPrompt {
  const ClaimCallAlertsAutoPrompt(this._preferences);

  final CallAlertsPreferences _preferences;

  Future<bool> call() => _preferences.claimAutoPrompt();
}
