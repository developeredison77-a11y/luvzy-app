// `isLive` means hints can arrive: the socket is connected AND the member's
// own private channel is subscribed. A connected socket whose channel
// authorization failed is not live (watchers keep their fast polls), and a
// failed authorization is retried. Also: a gate change that lands between a
// resume and its queued reopen must not lose the announced reconnect.
import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/api/session_signal.dart';
import 'package:luvzy_app/core/config/app_env.dart';
import 'package:luvzy_app/core/lifecycle/app_lifecycle.dart';
import 'package:luvzy_app/core/realtime/realtime_hub.dart';
import 'package:luvzy_app/core/realtime/reverb_client.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/core/fake_reverb_client.dart';
import '../../fakes/core/fake_web_socket_channel.dart';
import '../../fakes/core/memory_token_store.dart';

const _user = 'private-App.Models.User.7';
const _members = 'private-App.Members.girl';

class _SlowStopClient extends FakeReverbClient {
  Completer<void>? gate;

  @override
  Future<void> stop() async {
    final wait = gate?.future;
    await super.stop();
    if (wait != null) await wait;
  }
}

void main() {
  group('isLive with the real client', () {
    late FakeHttpAdapter adapter;
    late FakeSocketFactory sockets;
    var authCalls = 0;
    var authStatus = 500;

    void run(
      void Function(FakeAsync async, RealtimeHub hub, ReverbClient client) body,
    ) {
      fakeAsync((async) {
        authCalls = 0;
        authStatus = 500;
        adapter = FakeHttpAdapter()
          ..on('POST', '/api/broadcasting/auth', (request) {
            authCalls++;
            return authStatus == 200
                ? FakeResponse.json(200, {'auth': 'k:s'})
                : FakeResponse.json(authStatus, {'message': 'Boom.'});
          });
        final api = testClient(adapter, tokens: MemoryTokenStore('tok'));
        sockets = FakeSocketFactory();
        final client = ReverbClient(
          api: api,
          env: const AppEnv(
            apiBaseUrl: testApiBase,
            reverbAppKey: 'k',
            reverbHost: 'ws.test',
          ),
          connect: sockets.call,
        );
        final hub = RealtimeHub(
          client: client,
          sessionSignals: api.sessionSignals,
        );
        unawaited(hub.start(userId: 7, role: 'girl', membersChannel: true));
        async.elapse(Duration.zero);
        sockets.last.established();
        async.elapse(const Duration(seconds: 1));
        body(async, hub, client);
        unawaited(hub.dispose());
        api.dispose();
        async.elapse(Duration.zero);
      });
    }

    void subscribed(FakeWebSocketChannel socket, String channel) =>
        socket.serverEvent(
          'pusher_internal:subscription_succeeded',
          const {},
          channel: channel,
        );

    test('connected but the own channel failed to authorize: not live', () {
      run((async, hub, client) {
        expect(client.isConnected, isTrue);
        expect(hub.isLive, isFalse);
      });
    });

    test('the server confirming the own channel makes it live; a drop '
        'makes it not live', () {
      run((async, hub, client) {
        authStatus = 200;
        async.elapse(const Duration(seconds: 10));
        expect(
          sockets.last.sentEvents('pusher:subscribe'),
          isNotEmpty,
          reason: 'the failed authorization was retried',
        );
        expect(hub.isLive, isFalse, reason: 'sent, not confirmed yet');
        subscribed(sockets.last, _user);
        async.elapse(Duration.zero);
        expect(hub.isLive, isTrue);
        subscribed(sockets.last, _members);
        async.elapse(Duration.zero);
        expect(hub.isLive, isTrue);

        sockets.last.serverClose();
        async.elapse(Duration.zero);
        expect(hub.isLive, isFalse, reason: 'the connection dropped');
      });
    });

    test('only the member\x27s own channel counts, not the shared one', () {
      run((async, hub, client) {
        subscribed(sockets.last, _members);
        async.elapse(Duration.zero);
        expect(hub.isLive, isFalse);
      });
    });

    test('after a reconnect it is live again only when the new connection '
        'confirms the channel', () {
      run((async, hub, client) {
        authStatus = 200;
        async.elapse(const Duration(seconds: 10));
        subscribed(sockets.last, _user);
        async.elapse(Duration.zero);
        expect(hub.isLive, isTrue);

        sockets.last.serverClose();
        async.elapse(const Duration(seconds: 3));
        expect(sockets.sockets, hasLength(2));
        sockets.last.established(socketId: '9.9');
        async.elapse(const Duration(milliseconds: 10));
        expect(client.isConnected, isTrue);
        expect(hub.isLive, isFalse, reason: 'not confirmed on this socket');
        async.elapse(const Duration(seconds: 1));
        subscribed(sockets.last, _user);
        async.elapse(Duration.zero);
        expect(hub.isLive, isTrue);
      });
    });

    test('a retry never outlives the connection', () {
      run((async, hub, client) {
        unawaited(hub.stop());
        async.elapse(const Duration(hours: 1));
        expect(
          authCalls,
          2,
          reason: 'one try per channel, no retry after stop',
        );
      });
    });
  });

  test(
    'the hub is live only while the client confirms the own channel',
    () async {
      final client = FakeReverbClient();
      final signals = StreamController<SessionSignal>.broadcast();
      final hub = RealtimeHub(client: client, sessionSignals: signals.stream);
      addTearDown(() async {
        await hub.dispose();
        await signals.close();
      });
      await hub.start(userId: 7, role: 'girl', membersChannel: true);
      expect(hub.isLive, isTrue);
      client.failedAuth.add(_user);
      expect(hub.isLive, isFalse, reason: 'connected, but not subscribed');
      client.failedAuth.clear();
      client.running = false;
      expect(hub.isLive, isFalse);
    },
  );

  test('a gate change between a resume and its queued reopen still '
      'announces the reconnect', () {
    fakeAsync((async) {
      final client = _SlowStopClient();
      final lifecycle = AppLifecycle();
      final signals = StreamController<SessionSignal>.broadcast();
      final hub = RealtimeHub(
        client: client,
        sessionSignals: signals.stream,
        lifecycle: lifecycle,
      );
      unawaited(hub.start(userId: 7, role: 'girl', membersChannel: false));
      async.flushMicrotasks();

      client.gate = Completer<void>();
      lifecycle.didChangeAppLifecycleState(AppLifecycleState.paused);
      async.elapse(const Duration(seconds: 45));
      expect(client.stops, 1, reason: 'still closing');
      lifecycle.didChangeAppLifecycleState(AppLifecycleState.resumed);
      async.flushMicrotasks();
      // The account became active: the gate hook starts the hub again.
      unawaited(hub.start(userId: 7, role: 'girl', membersChannel: true));
      async.flushMicrotasks();
      client.gate!.complete();
      client.gate = null;
      async.flushMicrotasks();
      async.elapse(const Duration(seconds: 1));

      expect(client.running, isTrue);
      expect(client.subscribed, {_user, _members});
      expect(
        client.announced.last,
        isTrue,
        reason: 'the reopen after a background stop announces itself',
      );
      expect(client.starts - client.stops, 1);
      unawaited(hub.dispose());
      unawaited(signals.close());
      lifecycle.dispose();
      async.flushMicrotasks();
    });
  });

  group('reopenPending', () {
    void run(
      void Function(
        FakeAsync async,
        FakeReverbClient client,
        AppLifecycle lifecycle,
        RealtimeHub hub,
      )
      body, {
      FakeReverbClient? client,
    }) {
      fakeAsync((async) {
        final fake = client ?? FakeReverbClient();
        final lifecycle = AppLifecycle();
        final signals = StreamController<SessionSignal>.broadcast();
        final hub = RealtimeHub(
          client: fake,
          sessionSignals: signals.stream,
          lifecycle: lifecycle,
        );
        unawaited(hub.start(userId: 7, role: 'girl', membersChannel: true));
        async.flushMicrotasks();
        body(async, fake, lifecycle, hub);
        unawaited(hub.dispose());
        unawaited(signals.close());
        lifecycle.dispose();
        async.flushMicrotasks();
      });
    }

    test('true from the background stop until the announced reconnect '
        'arrives', () {
      run((async, client, lifecycle, hub) {
        expect(hub.reopenPending, isFalse);
        lifecycle.didChangeAppLifecycleState(AppLifecycleState.paused);
        async.elapse(const Duration(seconds: 44));
        expect(hub.reopenPending, isFalse, reason: 'not stopped yet');
        async.elapse(const Duration(seconds: 1));
        expect(hub.reopenPending, isTrue, reason: 'suspended');
        lifecycle.didChangeAppLifecycleState(AppLifecycleState.resumed);
        async.flushMicrotasks();
        expect(client.running, isTrue);
        expect(hub.reopenPending, isTrue, reason: 'opened, not announced yet');
        client.reconnectedController.add(null);
        async.flushMicrotasks();
        expect(hub.reopenPending, isFalse, reason: 'the announce arrived');
      });
    });

    test('false when the socket never opens (realtime not configured)', () {
      run(client: _NeverOpensClient(), (async, client, lifecycle, hub) {
        lifecycle.didChangeAppLifecycleState(AppLifecycleState.paused);
        async.elapse(const Duration(seconds: 45));
        lifecycle.didChangeAppLifecycleState(AppLifecycleState.resumed);
        async.flushMicrotasks();
        expect(client.running, isFalse);
        expect(hub.reopenPending, isFalse, reason: 'no announce can come');
      });
    });

    test('false after a quick background and foreground', () {
      run((async, client, lifecycle, hub) {
        lifecycle.didChangeAppLifecycleState(AppLifecycleState.paused);
        async.elapse(const Duration(seconds: 20));
        lifecycle.didChangeAppLifecycleState(AppLifecycleState.resumed);
        async.flushMicrotasks();
        expect(hub.reopenPending, isFalse);
      });
    });

    test('stop() while the announce is in flight clears it; a new start '
        'does not announce', () {
      run((async, client, lifecycle, hub) {
        lifecycle.didChangeAppLifecycleState(AppLifecycleState.paused);
        async.elapse(const Duration(seconds: 45));
        lifecycle.didChangeAppLifecycleState(AppLifecycleState.resumed);
        async.flushMicrotasks();
        expect(client.running, isTrue);
        expect(hub.reopenPending, isTrue, reason: 'announce in flight');
        unawaited(hub.stop());
        async.flushMicrotasks();
        expect(hub.reopenPending, isFalse);
        unawaited(hub.start(userId: 7, role: 'girl', membersChannel: true));
        async.flushMicrotasks();
        expect(client.announced.last, isFalse);
        expect(hub.reopenPending, isFalse);
      });
    });

    test('in flight but the client is no longer running: false', () {
      run((async, client, lifecycle, hub) {
        lifecycle.didChangeAppLifecycleState(AppLifecycleState.paused);
        async.elapse(const Duration(seconds: 45));
        lifecycle.didChangeAppLifecycleState(AppLifecycleState.resumed);
        async.flushMicrotasks();
        expect(hub.reopenPending, isTrue);
        client.running = false; // client stopped itself (for example a 401)
        expect(hub.reopenPending, isFalse);
      });
    });

    test('a sign-out clears the pending announce: the next sign-in does not '
        'announce', () {
      run((async, client, lifecycle, hub) {
        lifecycle.didChangeAppLifecycleState(AppLifecycleState.paused);
        async.elapse(const Duration(seconds: 45));
        expect(hub.reopenPending, isTrue);
        unawaited(hub.stop());
        async.flushMicrotasks();
        expect(hub.reopenPending, isFalse);
        lifecycle.didChangeAppLifecycleState(AppLifecycleState.resumed);
        async.flushMicrotasks();
        unawaited(hub.start(userId: 7, role: 'girl', membersChannel: true));
        async.flushMicrotasks();
        expect(client.announced.last, isFalse);
        expect(hub.reopenPending, isFalse);
      });
    });
  });
}

/// A client whose `start` does nothing, as without Reverb configuration.
class _NeverOpensClient extends FakeReverbClient {
  @override
  void start({bool announceConnect = false}) {
    starts++;
    announced.add(announceConnect);
  }
}
