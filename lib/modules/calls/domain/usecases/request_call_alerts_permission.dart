import '../entities/call_alerts.dart';
import '../services/call_device_services.dart';

class RequestCallAlertsPermission {
  const RequestCallAlertsPermission(this._permission);

  final CallAlertsPermission _permission;

  Future<CallAlertsPermissionResult> call() => _permission.request();
}
