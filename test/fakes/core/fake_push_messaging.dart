import 'dart:async';

import 'package:luvzy_app/core/push/push_messaging.dart';

/// A scripted native push side.
class FakePushMessaging implements PushMessaging {
  FakePushMessaging([
    this.current = const PushRegistration(id: 'fid-1', appVersion: '1.2.3'),
  ]);

  /// What `register` returns; null simulates an unsupported platform.
  PushRegistration? current;
  int registers = 0;
  int unregisters = 0;
  final _events = StreamController<String>.broadcast();

  bool get listening => _events.hasListener;

  /// The native side registering again with [id].
  void emitRegistration(String id) => _events.add(id);

  @override
  Future<PushRegistration?> register() async {
    registers++;
    return current;
  }

  @override
  Future<void> unregister() async => unregisters++;

  @override
  Stream<String> get registrations => _events.stream;
}
