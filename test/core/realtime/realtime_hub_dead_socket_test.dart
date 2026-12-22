// A socket whose network died while the phone slept may never finish
// closing. Closing it must not block the client or the hub: when the app
// comes back, a new socket opens and watchers refresh. Seen on a device: the
// background close hung and the socket never came back after wake.
import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/config/app_env.dart';
import 'package:luvzy_app/core/lifecycle/app_lifecycle.dart';
import 'package:luvzy_app/core/realtime/realtime_hub.dart';
import 'package:luvzy_app/core/realtime/realtime_resource.dart';
import 'package:luvzy_app/core/realtime/reverb_client.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/core/fake_web_socket_channel.dart';
import '../../fakes/core/memory_token_store.dart';

const _user = 'private-App.Models.User.7';
const _env = AppEnv(
  apiBaseUrl: testApiBase,
  reverbAppKey: 'k',
  reverbHost: 'ws.test',
);

void main() {
  test('stop completes when the socket never finishes closing', () {
    fakeAsync((async) {
      final adapter = FakeHttpAdapter()
        ..reply('POST', '/api/broadcasting/auth', 200, {'auth': 'k:s'});
      final api = testClient(adapter, tokens: MemoryTokenStore('tok'));
      final sockets = FakeSocketFactory();
      final client = ReverbClient(api: api, env: _env, connect: sockets.call);

      unawaited(client.subscribe(_user));
      client.start();
      async.elapse(Duration.zero);
      sockets.last.established();
      async.elapse(const Duration(seconds: 1));

      sockets.last.closeHangs = true;
      var stopped = false;
      unawaited(client.stop().then((_) => stopped = true));
      async.elapse(const Duration(seconds: 5));
      expect(sockets.last.clientClosed, isTrue);
      expect(stopped, isTrue, reason: 'a dead socket is dropped, not awaited');

      unawaited(client.subscribe(_user));
      client.start();
      async.elapse(Duration.zero);
      expect(sockets.sockets, hasLength(2), reason: 'a new socket opens');

      unawaited(client.dispose());
      api.dispose();
      async.elapse(const Duration(seconds: 5));
    });
  });

  test('the hub reopens on resume when the background close hangs', () {
    fakeAsync((async) {
      final adapter = FakeHttpAdapter()
        ..reply('POST', '/api/broadcasting/auth', 200, {'auth': 'k:s'});
      final api = testClient(adapter, tokens: MemoryTokenStore('tok'));
      final sockets = FakeSocketFactory();
      final client = ReverbClient(api: api, env: _env, connect: sockets.call);
      final lifecycle = AppLifecycle();
      final hub = RealtimeHub(
        client: client,
        sessionSignals: api.sessionSignals,
        lifecycle: lifecycle,
      );
      var changes = 0;
      hub.changesOf({RealtimeResource.calls}).listen((_) => changes++);

      unawaited(hub.start(userId: 7, role: 'girl', membersChannel: false));
      async.elapse(Duration.zero);
      sockets.last.established();
      async.elapse(const Duration(seconds: 1));
      expect(sockets.sockets, hasLength(1));

      // The phone sleeps: the network is gone before the background close.
      sockets.last.closeHangs = true;
      lifecycle.didChangeAppLifecycleState(AppLifecycleState.paused);
      async.elapse(const Duration(seconds: 45));
      expect(sockets.single.clientClosed, isTrue);
      async.elapse(const Duration(minutes: 30));

      lifecycle.didChangeAppLifecycleState(AppLifecycleState.resumed);
      async.elapse(const Duration(seconds: 5));
      expect(sockets.sockets, hasLength(2), reason: 'the socket reopens');
      expect(hub.reopenPending, isTrue);

      sockets.last.established(socketId: '9.9');
      async.elapse(const Duration(seconds: 1));
      sockets.last.serverEvent(
        'pusher_internal:subscription_succeeded',
        const {},
        channel: _user,
      );
      async.elapse(Duration.zero);
      expect(hub.isLive, isTrue);
      expect(hub.reopenPending, isFalse);
      expect(changes, 1, reason: 'watchers refresh once after the reopen');

      unawaited(hub.dispose());
      lifecycle.dispose();
      api.dispose();
      async.elapse(const Duration(seconds: 5));
    });
  });
}
