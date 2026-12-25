import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

/// The host platform's developer options switch and the actions around it.
abstract interface class DeveloperOptionsPlatform {
  /// Whether Developer Options are switched on. Throws when the platform
  /// cannot answer.
  Future<bool> isEnabled();

  /// The new value whenever the switch flips while the app is alive (empty
  /// off Android).
  Stream<bool> get changes;

  /// Opens the Developer Options settings page (the main Settings page when
  /// the device has none). False when nothing could be opened.
  Future<bool> openSettings();

  /// Closes the app and removes it from the recent apps.
  Future<void> closeApp();
}

/// `luvzy/developer_options` (Android, `DeveloperOptionsChannel.kt`). Off
/// Android the switch counts as off, [changes] is empty and the actions do
/// nothing. On Android it takes over the channel's method handler to hear
/// `changed` from the native side.
class MethodChannelDeveloperOptionsPlatform
    implements DeveloperOptionsPlatform {
  MethodChannelDeveloperOptionsPlatform({bool? android})
    : _android = android ?? Platform.isAndroid {
    if (_android) {
      _channel.setMethodCallHandler((call) async {
        final value = call.arguments;
        if (call.method == 'changed' && value is bool) _changes.add(value);
        return null;
      });
    }
  }

  static const _channel = MethodChannel('luvzy/developer_options');

  final bool _android;
  final _changes = StreamController<bool>.broadcast();

  @override
  Stream<bool> get changes => _android ? _changes.stream : const Stream.empty();

  @override
  Future<bool> isEnabled() async {
    if (!_android) return false;
    return await _channel.invokeMethod<bool>('isEnabled') ?? false;
  }

  @override
  Future<bool> openSettings() async {
    if (!_android) return false;
    try {
      return await _channel.invokeMethod<bool>('openSettings') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<void> closeApp() async {
    if (!_android) return;
    try {
      await _channel.invokeMethod<void>('closeApp');
    } on PlatformException {
      // Nothing more to do: the member can leave with the system buttons.
    } on MissingPluginException {
      // Same.
    }
  }
}
