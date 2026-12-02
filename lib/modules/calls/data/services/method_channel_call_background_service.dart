import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../domain/services/call_device_services.dart';

/// [CallBackgroundService] on Android: the foreground service owned by
/// `CallForegroundService.kt`, reached through the `luvzy/call_service`
/// method channel. Other platforms do nothing.
class MethodChannelCallBackgroundService implements CallBackgroundService {
  const MethodChannelCallBackgroundService();

  static const _channel = MethodChannel('luvzy/call_service');

  @override
  Future<void> start({required bool video}) =>
      _invoke('start', {'video': video});

  @override
  Future<void> stop() => _invoke('stop');

  Future<void> _invoke(String method, [Map<String, Object?>? arguments]) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>(method, arguments);
    } catch (error) {
      debugPrint('Call background service "$method" failed: $error');
    }
  }
}
