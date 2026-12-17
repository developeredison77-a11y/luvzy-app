import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Android sign-in helpers that need no SMS permission: Google's phone number
/// hint and the SMS User Consent API.
///
/// Never throws. Where the platform has no such side every call does nothing.
abstract class PhoneAuthService {
  /// The device's own number in E.164 form from Google's number picker, or
  /// null when the member cancels, there is no number or anything fails.
  Future<String?> phoneHint();

  /// The 6-digit codes the member allowed this app to read. The full SMS text
  /// never reaches Dart. A code that arrives while nobody listens is kept and
  /// handed once to the next listener.
  Stream<String> get codes;

  /// Starts listening for one SMS (Google stops after 5 minutes) and returns
  /// the session to pass to [stop]. Google only sees SMS that arrive after the
  /// start, so call it before the code is requested. Starting while a listen
  /// is already running keeps that listen going; every call still gets its
  /// own session.
  Future<int> start();

  /// Stops listening, but only when [session] is the latest one: an older
  /// owner closing late cannot stop a newer flow. Safe to call twice.
  Future<void> stop(int session);
}

/// [PhoneAuthService] on Android over the `luvzy/phone_auth` method channel.
/// Off Android every call does nothing.
class MethodChannelPhoneAuthService implements PhoneAuthService {
  MethodChannelPhoneAuthService({bool? android})
    : _android = android ?? Platform.isAndroid {
    _codes = StreamController<String>.broadcast(onListen: _replay);
  }

  static const _channel = MethodChannel('luvzy/phone_auth');
  static final _code = RegExp(r'^\d{6}$');

  final bool _android;
  late final StreamController<String> _codes;
  bool _handlerSet = false;
  int _latest = 0;
  String? _pending;

  @override
  Stream<String> get codes => _codes.stream;

  void _replay() {
    final code = _pending;
    if (code == null) return;
    _pending = null;
    scheduleMicrotask(() {
      if (_codes.hasListener) {
        _codes.add(code);
      } else {
        _pending = code;
      }
    });
  }

  @override
  Future<String?> phoneHint() async {
    if (!_android) return null;
    try {
      return await _channel.invokeMethod<String>('requestPhoneHint');
    } catch (error) {
      debugPrint('Phone hint failed: $error');
      return null;
    }
  }

  @override
  Future<int> start() async {
    final session = ++_latest;
    _pending = null;
    if (!_android) return session;
    if (!_handlerSet) {
      _handlerSet = true;
      _channel.setMethodCallHandler(_onCall);
    }
    try {
      // The native side keeps a running listen instead of restarting it.
      await _channel.invokeMethod<void>('startSmsConsent');
    } catch (error) {
      debugPrint('SMS consent start failed: $error');
    }
    return session;
  }

  @override
  Future<void> stop(int session) async {
    if (session != _latest) return;
    _pending = null;
    if (!_android) return;
    try {
      await _channel.invokeMethod<void>('stopSmsConsent');
    } catch (error) {
      debugPrint('SMS consent stop failed: $error');
    }
  }

  Future<void> _onCall(MethodCall call) async {
    if (call.method != 'smsCode') return;
    final value = call.arguments;
    if (value is! String || !_code.hasMatch(value)) return;
    if (_codes.hasListener) {
      _codes.add(value);
    } else {
      _pending = value;
    }
  }
}
