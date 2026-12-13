import '../entities/call_alerts.dart';
import '../services/call_device_services.dart';

class GetCallAlertsReadiness {
  const GetCallAlertsReadiness(this._systemUi);

  final IncomingCallSystemUi _systemUi;

  Future<CallAlertsReadiness> call() => _systemUi.readiness();
}
