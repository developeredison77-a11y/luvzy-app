import 'dart:io';

import 'package:permission_handler/permission_handler.dart';

import '../../domain/entities/call_alerts.dart';
import '../../domain/services/call_device_services.dart';

/// [CallAlertsPermission] through `permission_handler`.
class PluginCallAlertsPermission implements CallAlertsPermission {
  const PluginCallAlertsPermission();

  @override
  Future<CallAlertsPermissionResult> request() async {
    if (!Platform.isAndroid) return CallAlertsPermissionResult.granted;
    try {
      final status = await Permission.notification.request();
      if (status.isGranted) return CallAlertsPermissionResult.granted;
      return status.isPermanentlyDenied
          ? CallAlertsPermissionResult.permanentlyDenied
          : CallAlertsPermissionResult.denied;
    } catch (_) {
      return CallAlertsPermissionResult.denied;
    }
  }
}
