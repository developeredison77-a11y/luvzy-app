import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../domain/entities/app_permission.dart';

/// What the Android side knows about this device (`luvzy/permissions`).
class DeviceAccess {
  const DeviceAccess({
    this.androidSdk,
    this.pictureInPictureAvailable = false,
    this.pictureInPictureEnabled = true,
  });

  /// No platform information (iOS, desktop, tests, a failing channel).
  static const none = DeviceAccess();

  /// The Android API level, null off Android.
  final int? androidSdk;

  /// The device has Picture-in-picture (Android 8+ with the system feature).
  final bool pictureInPictureAvailable;

  /// The member did not switch Picture-in-picture off for LUVZY.
  final bool pictureInPictureEnabled;
}

/// The platform side of the permissions page, so the repository can be
/// tested without a plugin.
abstract interface class AppPermissionSource {
  /// The runtime status of [permission] (notifications, camera, microphone,
  /// nearby devices).
  Future<PermissionStatus> status(AppPermission permission);

  Future<PermissionStatus> request(AppPermission permission);

  Future<DeviceAccess> deviceAccess();

  /// The phone settings page of the app.
  Future<void> openAppSettingsPage();

  /// The Picture-in-picture settings of the app (the app page as fallback).
  Future<void> openPictureInPictureSettings();
}

/// [AppPermissionSource] through `permission_handler` and the Android
/// `luvzy/permissions` channel. Platforms without these permissions
/// (desktop, tests) read as granted so nothing is ever offered there.
class PluginAppPermissionSource implements AppPermissionSource {
  const PluginAppPermissionSource();

  static const _channel = MethodChannel('luvzy/permissions');

  static bool get _mobile => Platform.isAndroid || Platform.isIOS;

  /// Null where the permission does not exist (Bluetooth outside Android).
  static Permission? _plugin(AppPermission permission) => switch (permission) {
    AppPermission.notifications => Permission.notification,
    AppPermission.camera => Permission.camera,
    AppPermission.microphone => Permission.microphone,
    AppPermission.nearbyDevices =>
      Platform.isAndroid ? Permission.bluetoothConnect : null,
    AppPermission.fullScreenCalls || AppPermission.pictureInPicture => null,
  };

  @override
  Future<PermissionStatus> status(AppPermission permission) async {
    final plugin = _plugin(permission);
    if (!_mobile || plugin == null) return PermissionStatus.granted;
    return plugin.status;
  }

  @override
  Future<PermissionStatus> request(AppPermission permission) async {
    final plugin = _plugin(permission);
    if (!_mobile || plugin == null) return PermissionStatus.granted;
    return plugin.request();
  }

  @override
  Future<DeviceAccess> deviceAccess() async {
    if (!Platform.isAndroid) return DeviceAccess.none;
    try {
      final raw = await _channel.invokeMethod<Object?>('access');
      if (raw is! Map) return DeviceAccess.none;
      final sdk = raw['sdk'];
      return DeviceAccess(
        androidSdk: sdk is num ? sdk.toInt() : null,
        pictureInPictureAvailable: raw['pipAvailable'] == true,
        pictureInPictureEnabled: raw['pipEnabled'] != false,
      );
    } catch (error) {
      debugPrint('Permission access check failed: $error');
      return DeviceAccess.none;
    }
  }

  @override
  Future<void> openAppSettingsPage() async {
    if (!_mobile) return;
    await openAppSettings();
  }

  @override
  Future<void> openPictureInPictureSettings() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('openPipSettings');
    } catch (error) {
      debugPrint('Picture-in-picture settings failed: $error');
      await openAppSettingsPage();
    }
  }
}
