import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../domain/entities/ongoing_call_ui.dart';
import '../../domain/services/call_device_services.dart';

/// [OngoingCallControls] on Android: the call notification and its actions,
/// owned by the native side, reached through the `luvzy/call_ui` method
/// channel and the `luvzy/call_ui/actions` event channel. Other platforms do
/// nothing.
class MethodChannelOngoingCallControls implements OngoingCallControls {
  MethodChannelOngoingCallControls({bool? android})
    : _android = android ?? Platform.isAndroid;

  static const _channel = MethodChannel('luvzy/call_ui');
  static const _events = EventChannel('luvzy/call_ui/actions');

  final bool _android;

  /// One shared broadcast stream: a second `receiveBroadcastStream()` call
  /// would replace the channel's single message handler and starve the first
  /// listener.
  late final Stream<CallControlAction> _actions = _events
      .receiveBroadcastStream()
      .map(_parse)
      .where((action) => action != null)
      .cast<CallControlAction>()
      .handleError(
        (Object error) => debugPrint('Call control actions failed: $error'),
      );

  @override
  Stream<CallControlAction> get actions =>
      _android ? _actions : const Stream.empty();

  @override
  Future<void> update(OngoingCallSnapshot snapshot) async {
    if (!_android) return;
    try {
      await _channel.invokeMethod<void>('update', {
        'phase': snapshot.phase.name,
        'video': snapshot.video,
        'muted': snapshot.muted,
        'cameraOff': snapshot.cameraOff,
        'peerName': snapshot.peerName,
        'ongoingSinceMs': snapshot.ongoingSince?.millisecondsSinceEpoch,
      });
    } catch (error) {
      debugPrint('Call controls update failed: $error');
    }
  }

  static CallControlAction? _parse(Object? raw) => switch (raw) {
    'hangUp' => CallControlAction.hangUp,
    'mute' => CallControlAction.mute,
    'unmute' => CallControlAction.unmute,
    'cameraOff' => CallControlAction.cameraOff,
    'cameraOn' => CallControlAction.cameraOn,
    _ => null,
  };
}
