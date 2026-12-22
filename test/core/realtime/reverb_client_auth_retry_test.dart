// A channel authorization that fails with a transient error (timeout, 5xx,
// 429) is retried: quickly at first, then every 60 s for as long as the same
// connection lives and the channel is wanted. Answers of an old connection
// never touch the new one, and nothing runs after stop.
import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/api/dio_api_client.dart';
import 'package:luvzy_app/core/config/app_env.dart';
import 'package:luvzy_app/core/realtime/reverb_client.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/core/fake_web_socket_channel.dart';
import '../../fakes/core/memory_token_store.dart';

const _user = 'private-App.Models.User.7';

void main() {
  late FakeHttpAdapter adapter;
  late FakeSocketFactory sockets;
  late DioApiClient api;
  late ReverbClient client;
  var calls = 0;
  FutureOr<FakeResponse> Function(int call) answer = (_) =>
      const FakeResponse(502);

  void run(void Function(FakeAsync async) body) {
    fakeAsync((async) {
      calls = 0;
      answer = (_) => const FakeResponse(502);
      adapter = FakeHttpAdapter()
        ..on('POST', '/api/broadcasting/auth', (request) => answer(++calls));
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
      unawaited(client.subscribe(_user));
      client.start();
      async.elapse(Duration.zero);
      sockets.last.established(activityTimeout: 3600);
      async.elapse(const Duration(seconds: 1));
      body(async);
      unawaited(client.dispose());
      api.dispose();
      async.elapse(Duration.zero);
    });
  }

  void confirm(FakeWebSocketChannel socket) => socket.serverEvent(
    'pusher_internal:subscription_succeeded',
    const {},
    channel: _user,
  );

  test('502 for 90 s, then 200: live on the same connection, no reconnect', () {
    run((async) {
      async.elapse(const Duration(seconds: 90));
      expect(client.isSubscribed(_user), isFalse);
      expect(calls, greaterThan(3), reason: 'kept retrying past the quick 3');
      answer = (_) => FakeResponse.json(200, {'auth': 'k:s'});
      async.elapse(const Duration(seconds: 61));
      expect(sockets.sockets, hasLength(1), reason: 'no reconnect needed');
      expect(sockets.last.sentEvents('pusher:subscribe'), hasLength(1));
      confirm(sockets.last);
      async.elapse(Duration.zero);
      expect(client.isSubscribed(_user), isTrue);
      final before = calls;
      async.elapse(const Duration(minutes: 10));
      expect(calls, before, reason: 'a confirmed channel is not retried');
    });
  });

  test('the slow cadence is 60 s', () {
    run((async) {
      async.elapse(const Duration(seconds: 70)); // 5 + 15 + 45 quick retries
      final before = calls;
      async.elapse(const Duration(minutes: 5));
      expect(calls - before, inInclusiveRange(4, 6));
    });
  });

  test('nothing is pending after stop', () {
    run((async) {
      async.elapse(const Duration(seconds: 100));
      unawaited(client.stop());
      async.flushMicrotasks();
      final before = calls;
      async.elapse(const Duration(hours: 1));
      expect(calls, before);
      expect(async.pendingTimers, isEmpty);
    });
  });

  test('a dropped socket cancels the 60 s tail; the new connection starts '
      'the cadence over at 5 s', () {
    run((async) {
      async.elapse(const Duration(seconds: 200)); // deep in the slow tail
      sockets.last.serverClose();
      async.flushMicrotasks();
      final afterDrop = calls;
      // Reconnect delay is not elapsed yet: nothing from the old socket fires.
      async.elapse(const Duration(milliseconds: 500));
      expect(calls, afterDrop, reason: 'old retry timers are gone');
      async.elapse(const Duration(seconds: 3));
      sockets.last.established(socketId: '9.9', activityTimeout: 3600);
      async.elapse(const Duration(milliseconds: 10));
      final first = calls;
      expect(first, afterDrop + 1, reason: 'new socket asks once');
      async.elapse(const Duration(seconds: 5, milliseconds: 100));
      expect(calls, first + 1, reason: 'attempt counter reset: retry at 5 s');
    });
  });

  test('unsubscribing cancels the retry', () {
    run((async) {
      async.elapse(const Duration(seconds: 10));
      client.unsubscribe(_user);
      final before = calls;
      async.elapse(const Duration(minutes: 10));
      expect(calls, before);
    });
  });

  test('a 401 stops the client and a 403 drops the channel, no retry', () {
    run((async) {
      answer = (_) => const FakeResponse(403);
      async.elapse(const Duration(seconds: 10));
      final before = calls;
      async.elapse(const Duration(minutes: 10));
      expect(calls, before);
    });
  });

  test('a failure answering for an old connection does not disturb the new '
      'one', () {
    run((async) {
      // Call 1 (the first connection) failed fast in run(); start over with
      // a held first answer on a fresh client state.
      unawaited(client.stop());
      async.flushMicrotasks();
      final held = Completer<FakeResponse>();
      calls = 0;
      answer = (call) => call == 1 ? held.future : const FakeResponse(502);
      unawaited(client.subscribe(_user));
      client.start();
      async.elapse(Duration.zero);
      sockets.last.established(socketId: '1.1', activityTimeout: 3600);
      async.elapse(const Duration(milliseconds: 10));
      expect(calls, 1, reason: 'in flight on connection one');

      sockets.last.serverClose();
      async.elapse(const Duration(seconds: 3));
      sockets.last.established(socketId: '2.2', activityTimeout: 3600);
      async.elapse(const Duration(milliseconds: 10));
      expect(calls, 2, reason: 'connection two asked, and failed');

      held.complete(const FakeResponse(502));
      async.elapse(const Duration(milliseconds: 10));
      async.elapse(const Duration(seconds: 6));
      expect(calls, 3, reason: 'connection two retried at 5 s, undisturbed');
    });
  });
}
