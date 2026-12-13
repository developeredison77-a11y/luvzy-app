import 'dart:io';

import 'package:permission_handler/permission_handler.dart';

/// The platform side of the notification permission, so the repository can
/// be tested without a plugin.
abstract interface class NotificationPermissionSource {
  Future<PermissionStatus> status();

  Future<PermissionStatus> request();

  Future<void> openSettings();
}

/// [NotificationPermissionSource] through `permission_handler`. Android
/// below 13 has no runtime prompt; there the permission reads as granted
/// unless the member switched notifications off in the phone settings.
/// Platforms without notifications (desktop, tests) read as granted so no
/// prompt is ever offered there.
class PluginNotificationPermissionSource
    implements NotificationPermissionSource {
  const PluginNotificationPermissionSource();

  static bool get _supported => Platform.isAndroid || Platform.isIOS;

  @override
  Future<PermissionStatus> status() async {
    if (!_supported) return PermissionStatus.granted;
    return Permission.notification.status;
  }

  @override
  Future<PermissionStatus> request() async {
    if (!_supported) return PermissionStatus.granted;
    return Permission.notification.request();
  }

  @override
  Future<void> openSettings() async {
    if (!_supported) return;
    await openAppSettings();
  }
}
