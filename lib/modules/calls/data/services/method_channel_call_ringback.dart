import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../domain/services/call_device_services.dart';

/// [CallRingback] on Android: a looping tone generated natively by
/// `CallRingback.kt` on the `luvzy/ringback` method channel. Other platforms
/// stay silent.
class MethodChannelCallRingback implements CallRingback {
  const MethodChannelCallRingback();

  static const _channel = MethodChannel('luvzy/ringback');

  @override
  Future<void> start({required bool speaker}) =>
      _invoke('start', {'speaker': speaker});

  @override
  Future<void> restart({required bool speaker}) =>
      _invoke('restart', {'speaker': speaker});

  @override
  Future<void> stop() => _invoke('stop');

  Future<void> _invoke(String method, [Map<String, Object?>? arguments]) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>(method, arguments);
    } catch (error) {
      debugPrint('Call ringback "$method" failed: $error');
    }
  }
}
