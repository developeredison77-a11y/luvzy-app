// Probes for the battery fix: the real hub and the real socket client wired
// together. A resume after a background stop gives each watcher exactly one
// refresh; a connected-but-unconfirmed socket is not live (incoming-call poll
// stays at 3 s) until the server confirms the own channel; the authorization
// retry runs at 5/15/45 s per channel, stops after three tries, on close and
// on a 401, and leaves no timer behind.
import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/api/session_signal.dart';
import 'package:luvzy_app/core/api/dio_api_client.dart';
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
const _authPath = '/api/broadcasting/auth';

/// A fake client that announces its start like the real one does.
class _AnnouncingClient extends FakeReverbClient {
  @override
  void start({bool announceConnect = false}) {
    super.start(announceConnect: announceConnect);
    if (announceConnect) reconnectedController.add(null);
  }
}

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

class _Wire {
  _Wire(this.async) {
    adapter = FakeHttpAdapter()
      ..on('POST', _authPath, (request) {
        authTimes.add(async.elapsed);
        final channel = Uri.splitQueryString(request.body!)['channel_name'];
        channels.add(channel!);
        return authStatus == 200
            ? FakeResponse.json(200, {'auth': 'k:s'})
            : FakeResponse.json(authStatus, {'message': 'x'});
      });
    api = testClient(adapter, tokens: MemoryTokenStore('tok'));
    sockets = FakeSocketFactory();
    client = ReverbClient(
      api: api,
      env: const AppEnv(
        apiBaseUrl: testApiBase,
        reverbAppKey: 'k',
        reverbHost: 'ws.test',
      ),
      connect: sockets.call,
    );
    lifecycle = AppLifecycle();
    hub = RealtimeHub(
      client: client,
      sessionSignals: api.sessionSignals,
      lifecycle: lifecycle,
    );
  }

  final FakeAsync async;
  int authStatus = 500;
  late final FakeHttpAdapter adapter;
  late final DioApiClient api;
  late final FakeSocketFactory sockets;
  late final ReverbClient client;
  late final AppLifecycle lifecycle;
  late final RealtimeHub hub;
  final authTimes = <Duration>[];
  final channels = <String>[];

  void signIn() {
    unawaited(hub.start(userId: 7, role: 'girl', membersChannel: true));
    async.elapse(Duration.zero);
    sockets.last.established(activityTimeout: 100000);
    async.elapse(const Duration(milliseconds: 10));
  }

  void confirm(String channel) {
    sockets.last.serverEvent(
      'pusher_internal:subscription_succeeded',
      const {},
      channel: channel,
    );
    async.elapse(Duration.zero);
  }

  void dispose() {
    unawaited(hub.dispose());
    lifecycle.dispose();
    api.dispose();
    async.elapse(Duration.zero);
  }
}

void main() {
  test('auth retries run at 5, 15 and 45 s per channel, then every 60 s', () {
    fakeAsync((async) {
      final w = _Wire(async)..signIn();
      expect(w.authTimes, hasLength(2), reason: 'first try per channel');
      async.elapse(const Duration(minutes: 5));
      expect(
        w.authTimes,
        hasLength(14),
        reason: '2 channels x (1 + 6 retries)',
      );
      final own = [
        for (var i = 0; i < w.channels.length; i++)
          if (w.channels[i] == _user) w.authTimes[i],
      ];
      final gaps = [for (var i = 1; i < own.length; i++) own[i] - own[i - 1]];
      expect(gaps, const [
        Duration(seconds: 5),
        Duration(seconds: 15),
        Duration(seconds: 45),
        Duration(seconds: 60),
        Duration(seconds: 60),
        Duration(seconds: 60),
      ]);
      expect(w.hub.isLive, isFalse);
      w.dispose();
    });
  });

  test('retries stop when the socket closes; no auth timer is left after '
      'stop', () {
    fakeAsync((async) {
      final w = _Wire(async)..signIn();
      unawaited(w.hub.stop());
      async.elapse(Duration.zero);
      expect(w.hub.isLive, isFalse);
      expect(
        async.pendingTimers,
        isEmpty,
        reason: 'nothing (retry, activity, reconnect) outlives a stop',
      );
      async.elapse(const Duration(hours: 1));
      expect(w.authTimes, hasLength(2));
      w.dispose();
    });
  });

  test('a server close cancels the pending retries; the new connection '
      'starts its own count', () {
    fakeAsync((async) {
      final w = _Wire(async)..signIn();
      async.elapse(const Duration(seconds: 6)); // first retry done
      expect(w.authTimes, hasLength(4));
      w.sockets.last.serverClose();
      async.elapse(Duration.zero);
      // Reconnect backoff is 1 s; the old 15 s retry must not fire on it.
      async.elapse(const Duration(seconds: 3));
      expect(w.sockets.sockets, hasLength(2));
      final before = w.authTimes.length;
      async.elapse(const Duration(seconds: 20));
      expect(
        w.authTimes,
        hasLength(before),
        reason: 'new socket not established: no authorization, no stale retry',
      );
      w.sockets.last.established(socketId: '9.9', activityTimeout: 100000);
      async.elapse(const Duration(milliseconds: 10));
      expect(w.authTimes, hasLength(before + 2), reason: 'both re-authorized');
      async.elapse(const Duration(minutes: 5));
      expect(
        w.authTimes,
        hasLength(before + 14),
        reason: 'fresh quick retries, then every 60 s',
      );
      w.dispose();
    });
  });

  test('a 401 during a retry stops the client as before', () {
    fakeAsync((async) {
      final w = _Wire(async)..signIn();
      expect(w.client.isRunning, isTrue);
      w.authStatus = 401;
      async.elapse(const Duration(seconds: 6));
      expect(w.client.isRunning, isFalse);
      expect(w.client.channels, isEmpty);
      expect(w.hub.isLive, isFalse);
      final calls = w.authTimes.length;
      async.elapse(const Duration(hours: 1));
      expect(w.authTimes, hasLength(calls), reason: 'no further retries');
      w.dispose();
    });
  });

  test('reconnect after a failed-auth connection re-subscribes and can '
      'become live', () {
    fakeAsync((async) {
      final w = _Wire(async)..signIn();
      async.elapse(const Duration(hours: 1)); // gave up on socket 1
      expect(w.hub.isLive, isFalse);
      w.authStatus = 200;
      w.sockets.last.serverClose();
      async.elapse(const Duration(seconds: 3));
      expect(w.sockets.sockets, hasLength(2));
      w.sockets.last.established(socketId: '9.9', activityTimeout: 100000);
      async.elapse(const Duration(milliseconds: 10));
      final subscribed = w.sockets.last
          .sentEvents('pusher:subscribe')
          .map((e) => (e['data']! as Map)['channel'])
          .toSet();
      expect(subscribed, {_user, _members});
      expect(w.hub.isLive, isFalse, reason: 'sent, not confirmed');
      w.confirm(_user);
      expect(w.hub.isLive, isTrue);
      w.dispose();
    });
  });

  test('connected but unconfirmed: incoming-call poll stays at 3 s; it '
      'slows only after the server confirms the own channel', () {
    fakeAsync((async) {
      final w = _Wire(async)..signIn();
      final calls = _Calls(w.hub);
      final bloc = IncomingCallBloc(
        getIncomingCall: GetIncomingCall(calls),
        rejectCall: RejectCall(calls),
        watchChanges: WatchCallChanges(calls),
        reportActivity: ReportCallActivity(calls),
        getCall: GetCall(calls),
        systemUi: FakeIncomingCallSystemUi(),
      )..add(const IncomingCallStarted());
      async.flushMicrotasks();
      bloc.add(const IncomingCallSessionStarted(canReceive: true));
      async.flushMicrotasks();
      expect(w.client.isConnected, isTrue);
      expect(w.hub.isLive, isFalse);

      var before = calls.polls;
      async.elapse(const Duration(seconds: 30));
      expect(
        calls.polls - before,
        greaterThanOrEqualTo(9),
        reason: 'unconfirmed: fast 3 s cadence',
      );

      w.authStatus = 200;
      async.elapse(const Duration(seconds: 61)); // retries succeed, sent
      w.confirm(_user);
      expect(w.hub.isLive, isTrue);
      async.elapse(const Duration(seconds: 4)); // next tick sees live
      before = calls.polls;
      async.elapse(const Duration(seconds: 28));
      expect(
        calls.polls - before,
        lessThanOrEqualTo(1),
        reason: 'confirmed: safety poll only',
      );

      unawaited(bloc.close());
      w.dispose();
    });
  });

  group('resume after the hub stopped', () {
    test('one refresh per section even when several hints arrived in the '
        'background', () {
      fakeAsync((async) {
        final client = _AnnouncingClient();
        final lifecycle = AppLifecycle();
        final signals = StreamController<SessionSignal>.broadcast();
        final hub = RealtimeHub(
          client: client,
          sessionSignals: signals.stream,
          lifecycle: lifecycle,
          debounce: const Duration(milliseconds: 300),
        );
        final seen = <String, int>{'home': 0, 'explore': 0, 'calls': 0};
        final subs = [
          hub
              .changesOf({RealtimeResource.home})
              .listen((_) => seen['home'] = seen['home']! + 1),
          hub
              .changesOf({RealtimeResource.explore})
              .listen((_) => seen['explore'] = seen['explore']! + 1),
          hub
              .changesOf({RealtimeResource.calls}, ownChannelOnly: true)
              .listen((_) => seen['calls'] = seen['calls']! + 1),
        ];
        unawaited(hub.start(userId: 7, role: 'girl', membersChannel: true));
        async.flushMicrotasks();

        lifecycle.didChangeAppLifecycleState(AppLifecycleState.paused);
        async.flushMicrotasks();
        for (var i = 0; i < 3; i++) {
          client.eventController.add(
            const ReverbEvent(
              channel: _user,
              event: 'member.page.updated',
              data: {
                'resources': ['home', 'explore', 'calls'],
              },
            ),
          );
        }
        async.elapse(const Duration(seconds: 1));
        expect(
          seen.values,
          everyElement(greaterThan(0)),
          reason: 'hints flush while the socket is still open',
        );
        final base = Map.of(seen);
        // A last hint lands right before the 45 s stop (inside the debounce).
        async.elapse(const Duration(milliseconds: 43800));
        client.eventController.add(
          const ReverbEvent(
            channel: _user,
            event: 'member.page.updated',
            data: {
              'resources': ['home', 'explore', 'calls'],
            },
          ),
        );
        async.elapse(const Duration(seconds: 10));
        expect(client.running, isFalse);
        expect(seen, base, reason: 'dropped with the socket, not flushed');

        lifecycle.didChangeAppLifecycleState(AppLifecycleState.resumed);
        async.elapse(const Duration(seconds: 2));
        expect(client.running, isTrue);
        expect(client.announced.last, isTrue);
        expect(seen['home'], base['home']! + 1);
        expect(seen['explore'], base['explore']! + 1);
        expect(seen['calls'], base['calls']! + 1);
        async.elapse(const Duration(minutes: 1));
        expect(seen['home'], base['home']! + 1, reason: 'exactly one');

        for (final s in subs) {
          unawaited(s.cancel());
        }
        unawaited(hub.dispose());
        unawaited(signals.close());
        lifecycle.dispose();
        async.flushMicrotasks();
      });
    });
  });
}
