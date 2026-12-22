// The socket does not outlive the app's foreground: it closes 45 s after the
// app goes to the background (unless a call is ringing or running) and opens
// again, once, when the app comes back. Time is fake_async's clock.
import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/api/session_signal.dart';
import 'package:luvzy_app/core/config/app_env.dart';
import 'package:luvzy_app/core/lifecycle/app_lifecycle.dart';
import 'package:luvzy_app/core/realtime/realtime_hub.dart';
import 'package:luvzy_app/core/realtime/realtime_resource.dart';
import 'package:luvzy_app/core/realtime/reverb_client.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_record.dart';
import 'package:luvzy_app/modules/calls/domain/repositories/call_repository.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/get_call.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/get_incoming_call.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/reject_call.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/report_call_activity.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/watch_call_changes.dart';
import 'package:luvzy_app/modules/calls/incoming/presentation/bloc/incoming_call_bloc.dart';
import 'package:luvzy_app/modules/calls/incoming/presentation/bloc/incoming_call_event.dart';

import '../../fakes/calls/call_fakes.dart';
import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/core/fake_reverb_client.dart';
import '../../fakes/core/fake_web_socket_channel.dart';
import '../../fakes/core/memory_token_store.dart';

const _user = 'private-App.Models.User.7';
const _members = 'private-App.Members.girl';
const _delay = Duration(seconds: 45);

/// A client whose `stop` waits for the test.
class _SlowStopClient extends FakeReverbClient {
  Completer<void>? gate;

  @override
  Future<void> stop() async {
    final wait = gate?.future;
    await super.stop();
    if (wait != null) await wait;
  }
}

class _Rig {
  _Rig({FakeReverbClient? client, this.callInProgress = false})
    : client = client ?? FakeReverbClient() {
    hub = RealtimeHub(
      client: this.client,
      sessionSignals: signals.stream,
      lifecycle: lifecycle,
      callInProgress: () => callInProgress,
    );
  }

  final FakeReverbClient client;
  final lifecycle = AppLifecycle();
  final signals = StreamController<SessionSignal>.broadcast();
  late final RealtimeHub hub;
  bool callInProgress;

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

void _rig(
  void Function(FakeAsync async, _Rig rig) body, {
  bool callInProgress = false,
  FakeReverbClient? client,
}) {
  fakeAsync((async) {
    final rig = _Rig(client: client, callInProgress: callInProgress)
      ..signIn(async);
    body(async, rig);
    rig.dispose(async);
  });
}

void main() {
  test('stops 45 s after the app goes to the background, not before', () {
    _rig((async, rig) {
      expect(rig.client.running, isTrue);
      rig.background(async);
      async.elapse(_delay - const Duration(seconds: 1));
      expect(rig.client.stops, 0);
      expect(rig.client.running, isTrue);
      async.elapse(const Duration(seconds: 1));
      expect(rig.client.stops, 1);
      expect(rig.client.running, isFalse);
    });
  });

  test('coming back within 45 s cancels the stop', () {
    _rig((async, rig) {
      rig.background(async);
      async.elapse(const Duration(seconds: 44));
      rig.foreground(async);
      async.elapse(const Duration(minutes: 5));
      expect(rig.client.stops, 0);
      expect(rig.client.starts, 1, reason: 'no restart either');
      expect(rig.client.running, isTrue);
    });
  });

  test('a ringing or running call keeps the socket; it stops after the '
      'call, still in the background', () {
    _rig(callInProgress: true, (async, rig) {
      rig.background(async);
      async.elapse(const Duration(minutes: 3));
      expect(rig.client.stops, 0, reason: 'a call is in progress');
      rig.callInProgress = false;
      async.elapse(_delay - const Duration(seconds: 1));
      expect(rig.client.stops, 0, reason: 're-checked every 45 s');
      async.elapse(const Duration(seconds: 1));
      expect(rig.client.stops, 1);
    });
  });

  test('the call state is read when the timer fires, not when it armed', () {
    _rig((async, rig) {
      rig.background(async);
      async.elapse(const Duration(seconds: 30));
      rig.callInProgress = true;
      async.elapse(const Duration(seconds: 15));
      expect(rig.client.stops, 0);
    });
  });

  test('coming back after the stop restarts exactly one socket', () {
    _rig((async, rig) {
      rig.background(async);
      async.elapse(_delay);
      expect(rig.client.stops, 1);
      rig.foreground(async);
      expect(rig.client.starts, 2);
      expect(rig.client.running, isTrue);
      expect(rig.client.subscribed, {_user, _members});
      expect(
        rig.client.announced,
        [false, true],
        reason: 'the restart announces the connection so watchers reload',
      );
      // Same lifecycle again: nothing duplicates.
      rig.foreground(async);
      async.elapse(const Duration(minutes: 2));
      expect(rig.client.starts, 2);
      expect(rig.client.stops, 1);
      expect(rig.client.subscribed, {_user, _members});
    });
  });

  test('rapid background and foreground switches never stop or restart', () {
    _rig((async, rig) {
      for (var i = 0; i < 6; i++) {
        rig.background(async);
        async.elapse(const Duration(seconds: 20));
        rig.foreground(async);
        async.elapse(const Duration(seconds: 5));
      }
      async.elapse(const Duration(minutes: 5));
      expect(rig.client.stops, 0);
      expect(rig.client.starts, 1);
    });
  });

  test('the timer restarts from zero at each background', () {
    _rig((async, rig) {
      rig.background(async);
      async.elapse(const Duration(seconds: 40));
      rig.foreground(async);
      rig.background(async);
      async.elapse(const Duration(seconds: 40));
      expect(rig.client.stops, 0, reason: '80 s in total, but not in a row');
      async.elapse(const Duration(seconds: 5));
      expect(rig.client.stops, 1);
    });
  });

  test('back and forth around the stop leaves one live socket', () {
    _rig((async, rig) {
      rig.background(async);
      async.elapse(_delay);
      rig.foreground(async);
      rig.background(async);
      rig.foreground(async);
      rig.background(async);
      rig.foreground(async);
      async.elapse(const Duration(minutes: 3));
      expect(rig.client.running, isTrue);
      expect(rig.client.subscribed, {_user, _members});
      expect(rig.client.starts - rig.client.stops, 1);
    });
  });

  test('coming back while the socket is still closing waits for it', () {
    final client = _SlowStopClient();
    _rig(client: client, (async, rig) {
      client.gate = Completer<void>();
      rig.background(async);
      async.elapse(_delay);
      expect(client.stops, 1, reason: 'closing, not closed yet');
      rig.foreground(async);
      expect(client.starts, 1, reason: 'not before the close finished');
      client.gate!.complete();
      async.flushMicrotasks();
      expect(client.starts, 2);
      expect(client.running, isTrue);
      expect(client.subscribed, {_user, _members});
    });
  });

  test('disposing with a stop pending leaves nothing behind', () {
    fakeAsync((async) {
      final rig = _Rig()..signIn(async);
      rig.background(async);
      async.elapse(const Duration(seconds: 10));
      rig.dispose(async);
      final stopsAtDispose = rig.client.stops;
      async.elapse(const Duration(minutes: 5));
      expect(rig.client.stops, stopsAtDispose, reason: 'the timer is gone');
      expect(rig.client.starts, 1);
      expect(async.pendingTimers.length, 0);
    });
  });

  test('disposing while suspended and coming back does not reconnect', () {
    fakeAsync((async) {
      final rig = _Rig()..signIn(async);
      rig.background(async);
      async.elapse(_delay);
      rig.dispose(async);
      rig.lifecycle.didChangeAppLifecycleState(AppLifecycleState.resumed);
      async.flushMicrotasks();
      expect(rig.client.starts, 1);
    });
  });

  test('a session that ended while in the background is not restarted', () {
    _rig((async, rig) {
      rig.background(async);
      async.elapse(const Duration(seconds: 10));
      unawaited(rig.hub.stop());
      async.flushMicrotasks();
      expect(rig.client.stops, 1);
      async.elapse(const Duration(minutes: 2));
      rig.foreground(async);
      expect(rig.client.starts, 1, reason: 'signed out: nothing to resume');
      expect(rig.client.subscribed, isEmpty);
    });
  });

  test('no session, no socket: a background change does nothing', () {
    fakeAsync((async) {
      final rig = _Rig();
      rig.background(async);
      async.elapse(const Duration(minutes: 2));
      rig.foreground(async);
      expect(rig.client.starts, 0);
      expect(rig.client.stops, 0);
      expect(async.pendingTimers.length, 0);
      rig.dispose(async);
    });
  });

  test('signing in while the app is in the background connects, then '
      'stops after the delay', () {
    fakeAsync((async) {
      final rig = _Rig();
      rig.background(async);
      rig.signIn(async);
      expect(rig.client.running, isTrue);
      async.elapse(_delay);
      expect(rig.client.running, isFalse);
      rig.foreground(async);
      expect(rig.client.running, isTrue);
      expect(rig.client.subscribed, {_user, _members});
      rig.dispose(async);
    });
  });

  test('a gate change while suspended is remembered, not connected', () {
    fakeAsync((async) {
      final rig = _Rig()..signIn(async);
      rig.background(async);
      async.elapse(_delay);
      unawaited(rig.hub.start(userId: 7, role: 'girl', membersChannel: false));
      async.flushMicrotasks();
      expect(rig.client.running, isFalse);
      rig.foreground(async);
      expect(rig.client.running, isTrue);
      expect(rig.client.subscribed, {_user}, reason: 'the newest gate wins');
      rig.dispose(async);
    });
  });

  test('a hub without lifecycle never stops on its own', () {
    fakeAsync((async) {
      final client = FakeReverbClient();
      final signals = StreamController<SessionSignal>.broadcast();
      final hub = RealtimeHub(client: client, sessionSignals: signals.stream);
      unawaited(hub.start(userId: 7, role: 'girl', membersChannel: true));
      async.elapse(const Duration(minutes: 10));
      expect(client.stops, 0);
      unawaited(hub.dispose());
      unawaited(signals.close());
      async.flushMicrotasks();
    });
  });

  group('with the real socket client', () {
    test('one socket per foreground stretch, each channel subscribed once, '
        'and watchers hear about the restart', () {
      fakeAsync((async) {
        final adapter = FakeHttpAdapter()
          ..reply('POST', '/api/broadcasting/auth', 200, {'auth': 'k:s'});
        final api = testClient(adapter, tokens: MemoryTokenStore('tok'));
        final sockets = FakeSocketFactory();
        final real = ReverbClient(
          api: api,
          env: const AppEnv(
            apiBaseUrl: testApiBase,
            reverbAppKey: 'k',
            reverbHost: 'ws.test',
          ),
          connect: sockets.call,
        );
        final lifecycle = AppLifecycle();
        final hub = RealtimeHub(
          client: real,
          sessionSignals: api.sessionSignals,
          lifecycle: lifecycle,
        );
        var changes = 0;
        hub.changesOf({RealtimeResource.calls}).listen((_) => changes++);

        unawaited(hub.start(userId: 7, role: 'girl', membersChannel: true));
        async.elapse(Duration.zero);
        sockets.last.established();
        async.elapse(const Duration(seconds: 1));
        expect(sockets.sockets, hasLength(1));
        expect(changes, 0, reason: 'a first connection is not a reconnect');

        lifecycle.didChangeAppLifecycleState(AppLifecycleState.paused);
        async.elapse(_delay);
        expect(sockets.single.clientClosed, isTrue);
        expect(hub.isLive, isFalse);

        lifecycle.didChangeAppLifecycleState(AppLifecycleState.resumed);
        async.elapse(Duration.zero);
        expect(sockets.sockets, hasLength(2));
        sockets.last.established(socketId: '9.9');
        async.elapse(const Duration(seconds: 1));
        sockets.last.serverEvent(
          'pusher_internal:subscription_succeeded',
          const {},
          channel: _user,
        );
        async.elapse(Duration.zero);
        expect(hub.isLive, isTrue);
        expect(
          sockets.last
              .sentEvents('pusher:subscribe')
              .map((e) => (e['data']! as Map)['channel']),
          [_user, _members],
        );
        expect(changes, 1, reason: 'the restart refreshes watchers once');

        lifecycle.didChangeAppLifecycleState(AppLifecycleState.paused);
        lifecycle.didChangeAppLifecycleState(AppLifecycleState.resumed);
        async.elapse(const Duration(minutes: 1));
        expect(sockets.sockets, hasLength(2), reason: 'no extra socket');

        unawaited(hub.dispose());
        lifecycle.dispose();
        api.dispose();
        async.elapse(Duration.zero);
      });
    });
  });

  test('after the restart the incoming-call bloc polls at once', () {
    fakeAsync((async) {
      final client = FakeReverbClient();
      final lifecycle = AppLifecycle();
      final signals = StreamController<SessionSignal>.broadcast();
      final hub = RealtimeHub(
        client: client,
        sessionSignals: signals.stream,
        lifecycle: lifecycle,
      );
      final calls = _Calls(hub);
      final bloc = IncomingCallBloc(
        getIncomingCall: GetIncomingCall(calls),
        rejectCall: RejectCall(calls),
        watchChanges: WatchCallChanges(calls),
        reportActivity: ReportCallActivity(calls),
        getCall: GetCall(calls),
        systemUi: FakeIncomingCallSystemUi(),
      )..add(const IncomingCallStarted());
      unawaited(hub.start(userId: 7, role: 'girl', membersChannel: true));
      async.flushMicrotasks();
      bloc.add(const IncomingCallSessionStarted(canReceive: true));
      async.flushMicrotasks();
      expect(calls.polls, 1, reason: 'start poll');

      lifecycle.didChangeAppLifecycleState(AppLifecycleState.paused);
      async.elapse(_delay);
      expect(client.running, isFalse);
      lifecycle.didChangeAppLifecycleState(AppLifecycleState.resumed);
      async.flushMicrotasks();
      expect(client.running, isTrue);
      final before = calls.polls;

      // The client announces its first connection after the restart.
      client.reconnectedController.add(null);
      async.elapse(const Duration(milliseconds: 300));
      expect(calls.polls, before + 1, reason: 'one immediate poll');

      unawaited(bloc.close());
      unawaited(hub.dispose());
      unawaited(signals.close());
      lifecycle.dispose();
      async.flushMicrotasks();
    });
  });
}

/// Only what the incoming-call bloc touches, over the hub's own channel.
class _Calls implements CallRepository {
  _Calls(this.hub);

  final RealtimeHub hub;
  int polls = 0;

  @override
  bool get isLive => hub.isLive;

  @override
  Stream<void> watchChanges() =>
      hub.changesOf(const {RealtimeResource.calls}, ownChannelOnly: true);

  @override
  Future<CallRecord?> incoming() async {
    polls++;
    return null;
  }

  @override
  void reportActivity(Object? activity) {}

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}
