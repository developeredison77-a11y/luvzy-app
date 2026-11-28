import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

enum CallPermissionResult { granted, denied, permanentlyDenied }

/// Runtime microphone/camera access, requested right before a call starts.
abstract class CallPermissions {
  Future<CallPermissionResult> request({required bool video});
}

final callPermissionsProvider = Provider<CallPermissions>(
  (ref) => const PluginCallPermissions(),
);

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
}
