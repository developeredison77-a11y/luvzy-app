import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../domain/services/call_device_services.dart';

/// [CallKeyguard] on Android through the `luvzy/incoming_call` method channel
/// (the native side owns the lock-screen flags). Other platforms report an
/// unlocked device and do nothing.
class MethodChannelCallKeyguard implements CallKeyguard {
  MethodChannelCallKeyguard({
    bool? android,
    this.dismissTimeout = const Duration(seconds: 30),
  }) : _android = android ?? Platform.isAndroid;

  static const _channel = MethodChannel('luvzy/incoming_call');

  final bool _android;

  /// How long an unlock request may stay unanswered before it counts as
  /// cancelled.
  final Duration dismissTimeout;

  /// A failed check counts as locked (fail closed): the call screen stays
  /// where it is. A non-Android device is never locked.
  @override
  Future<bool> isLocked() async {
    if (!_android) return false;
    return await _ask('isKeyguardLocked', failed: true) ?? true;
  }

  /// A failed, unanswered or timed-out request counts as "still locked".
  @override
  Future<bool> requestDismiss() async {
    if (!_android) return false;
    return await _ask(
          'requestDismissKeyguard',
          failed: false,
          timeout: dismissTimeout,
        ) ??
        false;
  }

  @override
  Future<void> setCallScreenVisible(bool visible) async {
    if (!_android) return;
    try {
      await _channel.invokeMethod<void>('setCallScreenVisible', {
        'visible': visible,
      });
    } catch (error) {
      debugPrint('Call screen visibility failed: $error');
    }
  }

  Future<bool?> _ask(
    String method, {
    required bool failed,
    Duration? timeout,
  }) async {
    try {
      final call = _channel.invokeMethod<bool>(method);
      return await (timeout == null
          ? call
          : call.timeout(timeout, onTimeout: () => failed));
    } catch (error) {
      debugPrint('Keyguard "$method" failed: $error');
      return failed;
    }
  }
}
