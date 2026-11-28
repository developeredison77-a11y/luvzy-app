import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Keeps the microphone (and camera for video) alive while the app is in the
/// background during a call. Android only: a foreground service owned by
/// `CallForegroundService.kt`.
///
/// Implementations never throw; a failure is logged and the call goes on.
abstract class CallBackgroundService {
  Future<void> start({required bool video});
  Future<void> stop();
}

final callBackgroundServiceProvider = Provider<CallBackgroundService>(
  (ref) => const MethodChannelCallBackgroundService(),
);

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
