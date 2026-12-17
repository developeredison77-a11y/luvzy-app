import 'dart:async';

import 'package:luvzy_app/core/phone/phone_auth_service.dart';

/// A [PhoneAuthService] a test drives by hand. Sessions and the replay of a
/// code that arrives before anyone listens follow the real service.
class FakePhoneAuthService implements PhoneAuthService {
  FakePhoneAuthService({this.hint, this.hintCompleter}) {
    _codes = StreamController<String>.broadcast(onListen: _replay);
  }

  /// What [phoneHint] answers; ignored when [hintCompleter] is set.
  String? hint;
  Completer<String?>? hintCompleter;

  late final StreamController<String> _codes;
  String? _pending;
  int _latest = 0;
  int hintCalls = 0;
  int starts = 0;

  /// Stops that took effect (the session was the latest).
  int stops = 0;

  /// Every `stop` call, effective or not.
  final stopCalls = <int>[];

  /// Ordered `start` / `stop` calls, for ordering checks against a request.
  final log = <String>[];

  void emitCode(String code) {
    if (_codes.hasListener) {
      _codes.add(code);
    } else {
      _pending = code;
    }
  }

  void _replay() {
    final code = _pending;
    if (code == null) return;
    _pending = null;
    scheduleMicrotask(() => _codes.add(code));
  }

  @override
  Future<String?> phoneHint() {
    hintCalls++;
    return hintCompleter?.future ?? Future.value(hint);
  }

  @override
  Stream<String> get codes => _codes.stream;

  @override
  Future<int> start() async {
    starts++;
    log.add('start');
    _pending = null;
    return ++_latest;
  }

  @override
  Future<void> stop(int session) async {
    stopCalls.add(session);
    log.add('stop');
    if (session != _latest) return;
    stops++;
    _pending = null;
  }
}
