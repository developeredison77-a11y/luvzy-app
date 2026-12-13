import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../domain/entities/ongoing_call_ui.dart';
import '../../domain/services/call_device_services.dart';

/// [CallPictureInPicture] on Android: the window state owned by the native
/// side, reached through the `luvzy/call_ui` method channel and the
/// `luvzy/call_ui/pip` event channel. Other platforms report "unavailable".
class MethodChannelCallPictureInPicture implements CallPictureInPicture {
  MethodChannelCallPictureInPicture({bool? android})
    : _android = android ?? Platform.isAndroid;

  static const _channel = MethodChannel('luvzy/call_ui');
  static const _events = EventChannel('luvzy/call_ui/pip');

  final bool _android;

  @override
  Future<CallPipStatus> status() async {
    if (!_android) return CallPipStatus.unavailable;
    try {
      final raw = await _channel.invokeMethod<Object?>('status');
      if (raw is! Map) return CallPipStatus.unavailable;
      return CallPipStatus(
        available: true,
        pipSupported: raw['pipSupported'] == true,
        inPip: raw['inPip'] == true,
      );
    } catch (error) {
      debugPrint('Call PiP status failed: $error');
      return CallPipStatus.unavailable;
    }
  }

  /// One shared broadcast stream: every `receiveBroadcastStream()` call
  /// replaces the channel's single message handler, so a second call would
  /// silently starve the first listener (ActiveCallBloc and CallPipBloc both
  /// listen).
  late final Stream<CallPipChange> _changes = _events
      .receiveBroadcastStream()
      .map(_parse)
      .where((change) => change != null)
      .cast<CallPipChange>()
      .handleError(
        (Object error) => debugPrint('Call PiP changes failed: $error'),
      );

  @override
  Stream<CallPipChange> get changes =>
      _android ? _changes : const Stream.empty();

  @override
  Future<void> setAllowed(bool allowed) async {
    if (!_android) return;
    try {
      await _channel.invokeMethod<void>('setPipAllowed', {'allowed': allowed});
    } catch (error) {
      debugPrint('Call PiP setAllowed failed: $error');
    }
  }

  @override
  Future<CallMinimizeResult> minimize() async {
    if (!_android) return CallMinimizeResult.unavailable;
    try {
      final raw = await _channel.invokeMethod<Object?>('minimize');
      return switch (raw) {
        'pip' => CallMinimizeResult.pictureInPicture,
        'background' => CallMinimizeResult.background,
        _ => CallMinimizeResult.unavailable,
      };
    } catch (error) {
      debugPrint('Call minimize failed: $error');
      return CallMinimizeResult.unavailable;
    }
  }

  static CallPipChange? _parse(Object? raw) {
    if (raw is! Map) return null;
    return CallPipChange(
      inPip: raw['inPip'] == true,
      dismissed: raw['dismissed'] == true,
    );
  }
}
