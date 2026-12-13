import '../entities/call_alerts.dart';
import '../services/call_device_services.dart';

class OpenCallAlertsSettings {
  const OpenCallAlertsSettings(this._systemUi);

  final IncomingCallSystemUi _systemUi;

  Future<void> call(CallAlertsSetting setting) =>
      _systemUi.openSettings(setting);
}
