import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../domain/entities/call_alerts.dart';
import '../../domain/entities/incoming_call_system_action.dart';
import '../../domain/services/call_device_services.dart';

/// [IncomingCallSystemUi] on Android: the call notification owned by the
/// native side, reached through the `luvzy/incoming_call` method channel and
/// the `luvzy/incoming_call/actions` event channel. Other platforms do
/// nothing.
class MethodChannelIncomingCallSystemUi implements IncomingCallSystemUi {
  MethodChannelIncomingCallSystemUi({bool? android})
    : _android = android ?? Platform.isAndroid;

  static const _channel = MethodChannel('luvzy/incoming_call');
  static const _events = EventChannel('luvzy/incoming_call/actions');

  final bool _android;

  @override
  Future<IncomingCallSystemAction?> takeLaunchAction() async {
    if (!_android) return null;
    try {
      return _parse(await _channel.invokeMethod<Object?>('takeLaunchAction'));
    } catch (error) {
      debugPrint('Incoming call launch action failed: $error');
      return null;
    }
  }

  @override
  Stream<IncomingCallSystemAction> get actions {
    if (!_android) return const Stream.empty();
    return _events
        .receiveBroadcastStream()
        .map(_parse)
        .where((action) => action != null)
        .cast<IncomingCallSystemAction>()
        .handleError(
          (Object error) => debugPrint('Incoming call actions failed: $error'),
        );
  }

  @override
  Future<void> dismiss(int callId) => _invoke('dismiss', {'callId': '$callId'});

  @override
  Future<void> startRing(int callId) =>
      _invoke('startRing', {'callId': '$callId'});

  @override
  Future<void> stopRing(int callId) =>
      _invoke('stopRing', {'callId': '$callId'});

  @override
  Future<void> setCallInProgress(bool active) =>
      _invoke('setCallInProgress', {'active': active});

  @override
  Future<CallAlertsReadiness> readiness() async {
    if (!_android) return CallAlertsReadiness.ready;
    try {
      final raw = await _channel.invokeMethod<Object?>('readiness');
      if (raw is! Map) return CallAlertsReadiness.ready;
      return CallAlertsReadiness(
        notifications: raw['notifications'] != false,
        fullScreen: raw['fullScreen'] != false,
        callChannel: raw['callChannel'] != false,
        batteryOptimized: _flag(raw['batteryOptimized']),
        backgroundRestricted: _flag(raw['backgroundRestricted']),
        powerSaveMode: _flag(raw['powerSaveMode']),
        manufacturer: _maker(raw['manufacturer']),
      );
    } catch (error) {
      debugPrint('Incoming call readiness failed: $error');
      return CallAlertsReadiness.ready;
    }
  }

  @override
  Future<void> openSettings(CallAlertsSetting setting) =>
      _invoke(switch (setting) {
        CallAlertsSetting.notifications => 'openNotificationSettings',
        CallAlertsSetting.fullScreen => 'openFullScreenSettings',
        CallAlertsSetting.battery => 'openBatterySettings',
      }, const {});

  Future<void> _invoke(String method, Map<String, Object?> arguments) async {
    if (!_android) return;
    try {
      await _channel.invokeMethod<void>(method, arguments);
    } catch (error) {
      debugPrint('Incoming call "$method" failed: $error');
    }
  }

  /// A missing or non-boolean value is unknown (null), never a problem.
  static bool? _flag(Object? value) => value is bool ? value : null;

  static String _maker(Object? value) =>
      value is String ? value.trim().toLowerCase() : '';

  static IncomingCallSystemAction? _parse(Object? raw) {
    if (raw is! Map) return null;
    final kind = IncomingCallSystemActionKind.parse(raw['action']);
    final id = raw['callId'];
    final callId = id is num ? id.toInt() : int.tryParse('$id');
    if (kind == null || callId == null) return null;
    return IncomingCallSystemAction(kind, callId);
  }
}
