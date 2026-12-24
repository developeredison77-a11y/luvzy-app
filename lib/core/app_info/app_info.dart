import 'dart:io';

import 'package:flutter/services.dart';

/// The installed app's identity and its store page, from the host platform.
abstract interface class AppInfo {
  /// Installed `versionName` (for example `1.4.2`), or null when unknown.
  Future<String?> installedVersion();

  /// Opens [url] in the Play Store. False when it was refused (not a Play
  /// Store https link), nothing could open it, or the platform has no store.
  Future<bool> openStore(String url);
}

/// `luvzy/app_info` (Android, `AppInfoChannel.kt`). Off Android every call
/// answers null/false.
class MethodChannelAppInfo implements AppInfo {
  MethodChannelAppInfo({bool? android})
    : _android = android ?? Platform.isAndroid;

  static const _channel = MethodChannel('luvzy/app_info');

  final bool _android;

  @override
  Future<String?> installedVersion() async {
    if (!_android) return null;
    try {
      final result = await _channel.invokeMapMethod<String, Object?>('version');
      final name = result?['name'];
      return name is String && name.trim().isNotEmpty ? name.trim() : null;
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<bool> openStore(String url) async {
    if (!_android) return false;
    try {
      return await _channel.invokeMethod<bool>('openStore', url) ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
