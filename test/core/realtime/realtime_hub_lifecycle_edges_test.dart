// Edge cases of the hub's background stop that the main lifecycle test does
// not pin: a ring that ends or a call that is still on at resume, a stop that
// meets a connect in flight, and rapid switches around the stop with exact
// socket and subscription counts. Time is fake_async's clock.
import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/api/session_signal.dart';
import 'package:luvzy_app/core/lifecycle/app_lifecycle.dart';
import 'package:luvzy_app/core/realtime/realtime_hub.dart';

import '../../fakes/core/fake_reverb_client.dart';

const _user = 'private-App.Models.User.7';
const _members = 'private-App.Members.girl';
const _delay = Duration(seconds: 45);

/// Counts every subscribe call and can hold the first one until released.
class _CountingClient extends FakeReverbClient {
  final subscribeCalls = <String>[];
  Completer<void>? gate;

  @override
  Future<void> subscribe(String channel) async {
    subscribeCalls.add(channel);
    final wait = gate?.future;
    if (wait != null) await wait;
    await super.subscribe(channel);
  }
}

class _Rig {
  _Rig({_CountingClient? client}) : client = client ?? _CountingClient() {
    hub = RealtimeHub(
      client: this.client,
      sessionSignals: signals.stream,
      lifecycle: lifecycle,
      callInProgress: () => callInProgress,
    );
  }

  final _CountingClient client;
  final lifecycle = AppLifecycle();
  final signals = StreamController<SessionSignal>.broadcast();
  late final RealtimeHub hub;
  bool callInProgress = false;

  void background(FakeAsync async) {
    lifecycle.didChangeAppLifecycleState(AppLifecycleState.paused);
    async.flushMicrotasks();
  }

  void foreground(FakeAsync async) {
    lifecycle.didChangeAppLifecycleState(AppLifecycleState.resumed);
    async.flushMicrotasks();
  }

  void signIn(FakeAsync async) {
    unawaited(hub.start(userId: 7, role: 'girl', membersChannel: true));
    async.flushMicrotasks();
  }

  void dispose(FakeAsync async) {
    unawaited(hub.dispose());
    unawaited(signals.close());
    lifecycle.dispose();
    async.flushMicrotasks();
  }
}

void main() {
  test('resuming while a call rings keeps the one socket untouched', () {
    fakeAsync((async) {
      final rig = _Rig()..signIn(async);
      rig.callInProgress = true;
      rig.background(async);
      async.elapse(const Duration(minutes: 2));
      expect(rig.client.stops, 0);
      rig.foreground(async);
      async.elapse(const Duration(minutes: 2));
      expect(rig.client.stops, 0, reason: 'a resume never stops the hub');
      expect(rig.client.starts, 1, reason: 'and never restarts a live one');
      expect(rig.client.subscribeCalls, [_user, _members]);
      rig.dispose(async);
    });
  });

  test('the ring ends in the background: stops within one re-check', () {
    fakeAsync((async) {
      final rig = _Rig()..signIn(async);
      rig.callInProgress = true;
      rig.background(async);
      async.elapse(_delay);
      rig.callInProgress = false;
      async.elapse(_delay);
      expect(rig.client.stops, 1);
      rig.foreground(async);
      expect(rig.client.starts, 2);
      expect(rig.client.subscribed, {_user, _members});
      rig.dispose(async);
    });
  });

  test('five quick switches after the stop: one socket, one subscription '
      'per channel', () {
    fakeAsync((async) {
      final rig = _Rig()..signIn(async);
      rig.background(async);
      async.elapse(_delay);
      expect(rig.client.stops, 1);
      rig.client.subscribeCalls.clear();
      for (var i = 0; i < 5; i++) {
        rig.foreground(async);
        rig.background(async);
      }
      rig.foreground(async);
      async.elapse(const Duration(minutes: 3));
      expect(rig.client.running, isTrue);
      expect(rig.client.starts - rig.client.stops, 1);
      expect(rig.client.subscribed, {_user, _members});
      expect(
        rig.client.subscribeCalls.where((c) => c == _user),
        hasLength(1),
        reason: 'exactly one subscribe of the user channel after the stop',
      );
      expect(
        rig.client.subscribeCalls.where((c) => c == _members),
        hasLength(1),
      );
      expect(async.pendingTimers, isEmpty);
      rig.dispose(async);
    });
  });

  test('five full background/foreground rounds past the stop leave exactly '
      'one socket', () {
    fakeAsync((async) {
      final rig = _Rig()..signIn(async);
      for (var i = 0; i < 5; i++) {
        rig.background(async);
        async.elapse(_delay);
        rig.foreground(async);
      }
      async.elapse(const Duration(minutes: 3));
      expect(rig.client.running, isTrue);
      expect(rig.client.starts, 6);
      expect(rig.client.stops, 5);
      expect(rig.client.subscribed, {_user, _members});
      rig.dispose(async);
    });
  });

  // A stop that lands while a connect is still authorizing its channels
  // must not be followed by the connect's own socket start.
  test(
    'a stop that meets a connect in flight leaves no socket open in the '
    'background',
    () {
      fakeAsync((async) {
        final client = _CountingClient()..gate = Completer<void>();
        final rig = _Rig(client: client);
        rig.signIn(async);
        expect(client.running, isFalse, reason: 'connect still in flight');
        rig.background(async);
        async.elapse(_delay);
        client.gate!.complete();
        client.gate = null;
        async.flushMicrotasks();
        async.elapse(const Duration(minutes: 1));
        expect(
          client.running,
          isFalse,
          reason: 'the app is in the background past the delay: no socket',
        );
        rig.foreground(async);
        async.elapse(const Duration(seconds: 1));
        expect(client.running, isTrue);
        // The in-flight connect never opened a socket (the stop beat it), so
        // the resume's open is the only start.
        expect(client.starts, 1);
        expect(client.subscribed, {_user, _members});
        rig.dispose(async);
      });
    },
  );

  test('a resume during a connect in flight opens exactly one socket', () {
    fakeAsync((async) {
      final rig = _Rig()..signIn(async);
      rig.background(async);
      async.elapse(_delay);
      rig.client.gate = Completer<void>();
      rig.foreground(async);
      rig.background(async);
      rig.foreground(async);
      rig.client.gate!.complete();
      rig.client.gate = null;
      async.elapse(const Duration(minutes: 1));
      expect(rig.client.running, isTrue);
      expect(rig.client.starts - rig.client.stops, 1);
      expect(rig.client.subscribed, {_user, _members});
      rig.dispose(async);
    });
  });
}
