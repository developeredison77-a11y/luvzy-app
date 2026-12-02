import 'dart:io';

import 'package:permission_handler/permission_handler.dart';

import '../../domain/entities/call_outcomes.dart';
import '../../domain/services/call_device_services.dart';

/// [CallPermissions] through `permission_handler`.
class PluginCallPermissions implements CallPermissions {
  const PluginCallPermissions();

  @override
  Future<CallPermissionResult> request({required bool video}) async {
    final statuses = await [
      Permission.microphone,
      if (video) Permission.camera,
    ].request();
    if (Platform.isAndroid) {
      // Needed on Android 12+ to route audio to Bluetooth headsets. Calls
      // still work without it, so the answer is intentionally ignored.
      await Permission.bluetoothConnect.request();
    }
    if (statuses.values.every((status) => status.isGranted)) {
      return CallPermissionResult.granted;
    }
    return statuses.values.any((status) => status.isPermanentlyDenied)
        ? CallPermissionResult.permanentlyDenied
        : CallPermissionResult.denied;
  }

  @override
  Future<void> openSettings() async {
    await openAppSettings();
  }
}
