import 'dart:async';
import 'dart:io';

import 'package:permission_handler/permission_handler.dart';

import '../../domain/entities/call_outcomes.dart';
import '../../domain/services/call_device_services.dart';

/// [CallPermissions] through `permission_handler`.
class PluginCallPermissions implements CallPermissions {
  /// The collaborators are replaceable for tests only.
  PluginCallPermissions({
    Future<Map<Permission, PermissionStatus>> Function(List<Permission>)?
    requestAll,
    Future<Object?> Function()? requestBluetooth,
    bool? isAndroid,
  }) : _requestAll = requestAll ?? ((list) => list.request()),
       _requestBluetooth =
           requestBluetooth ?? (() => Permission.bluetoothConnect.request()),
       _isAndroid = isAndroid ?? Platform.isAndroid;

  final Future<Map<Permission, PermissionStatus>> Function(List<Permission>)
  _requestAll;
  final Future<Object?> Function() _requestBluetooth;
  final bool _isAndroid;

  @override
  Future<CallPermissionResult> request({required bool video}) async {
    final statuses = await _requestAll([
      Permission.microphone,
      if (video) Permission.camera,
    ]);
    if (statuses.values.every((status) => status.isGranted)) {
      // Needed on Android 12+ to route audio to Bluetooth headsets. Calls
      // work without it, so it is asked only once the call can start and is
      // never awaited: its system dialog must not delay placing or answering.
      if (_isAndroid) unawaited(_askBluetooth());
      return CallPermissionResult.granted;
    }
    return statuses.values.any((status) => status.isPermanentlyDenied)
        ? CallPermissionResult.permanentlyDenied
        : CallPermissionResult.denied;
  }

  Future<void> _askBluetooth() async {
    try {
      await _requestBluetooth();
    } on Object {
      // The answer is ignored and never blocks the call.
    }
  }

  @override
  Future<void> openSettings() async {
    await openAppSettings();
  }
}
