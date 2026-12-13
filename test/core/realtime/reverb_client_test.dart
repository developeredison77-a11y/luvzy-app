import 'dart:math';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/api/dio_api_client.dart';
import 'package:luvzy_app/core/config/app_env.dart';
import 'package:luvzy_app/core/realtime/reverb_client.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/core/fake_web_socket_channel.dart';
import '../../fakes/core/memory_token_store.dart';

/// No jitter, so backoff delays are exact.
class _NoJitter implements Random {
  @override
  bool nextBool() => false;
  @override
  double nextDouble() => 0;
  @override
  int nextInt(int max) => 0;
}

const _env = AppEnv(
  apiBaseUrl: testApiBase,
  reverbAppKey: 'app-key',
  reverbHost: 'ws.test',
  reverbPort: 443,
  reverbScheme: 'https',
  reverbOrigin: 'https://luvzy.test',
);
const _user = 'private-App.Models.User.3';
const _members = 'private-App.Members.boy';
const _authPath = '/api/broadcasting/auth';

void main() {
  late FakeHttpAdapter adapter;
  late MemoryTokenStore tokens;
  late DioApiClient api;
  late FakeSocketFactory sockets;

  ReverbClient build({AppEnv env = _env}) => ReverbClient(
    api: api,
    env: env,
    connect: sockets.call,
    random: _NoJitter(),
  );

  setUp(() {
    adapter = FakeHttpAdapter()
      ..on('POST', _authPath, (request) {
        final form = Uri.splitQueryString(request.body!);
        return FakeResponse.json(200, {
          'auth': 'app-key:sig-${form['channel_name']}',
        });
      });
    tokens = MemoryTokenStore('tok');
    api = testClient(adapter, tokens: tokens);
    sockets = FakeSocketFactory();
  });

  tearDown(() => api.dispose());

  /// Starts [client] subscribed to [channels] and completes the handshake.
  void connect(
    FakeAsync async,
    ReverbClient client, [
    List<String> channels = const [_user],
  ]) {
    for (final channel in channels) {
      client.subscribe(channel);
    }
    client.start();
    async.elapse(Duration.zero);
    sockets.last.established();
    async.elapse(Duration.zero);
  }

  test('connects with the Pusher URL and Origin, then subscribes', () {
    fakeAsync((async) {
      final client = build();
      connect(async, client);
      final socket = sockets.single;
      expect(
        socket.uri.toString(),
        'wss://ws.test:443/app/app-key?protocol=7&client=dart&version=1.0',
      );
      expect(socket.headers, {'Origin': 'https://luvzy.test'});
      expect(client.isConnected, isTrue);

      final auth = adapter.requests.single;
      expect(auth.uri.toString(), 'https://api.test/api/broadcasting/auth');
      expect(auth.headers['authorization'], 'Bearer tok');
      expect(Uri.splitQueryString(auth.body!), {
        'socket_id': '123.456',
        'channel_name': _user,
      });
      expect(socket.sentEvents('pusher:subscribe').single['data'], {
        'auth': 'app-key:sig-$_user',
        'channel': _user,
      });
    });
  });

  test('answers server pings and ignores protocol events', () {
    fakeAsync((async) {
      final client = build();
      final events = <ReverbEvent>[];
      client.events.listen(events.add);
      connect(async, client);
      sockets.last
        ..serverEvent('pusher:ping', {})
        ..serverEvent(
          'pusher_internal:subscription_succeeded',
          {},
          channel: _user,
        );
      async.elapse(Duration.zero);
      expect(sockets.last.sentEvents('pusher:pong'), hasLength(1));
      expect(events, isEmpty);
    });
  });

  test('channel events arrive with their JSON data decoded', () {
    fakeAsync((async) {
      final client = build();
      final events = <ReverbEvent>[];
      client.events.listen(events.add);
      connect(async, client);
      sockets.last.serverEvent('member.page.updated', {
        'resources': ['chat', 'wallet'],
      }, channel: _user);
      async.elapse(Duration.zero);
      expect(events, [
        const ReverbEvent(
          channel: _user,
          event: 'member.page.updated',
          data: {
            'resources': ['chat', 'wallet'],
          },
        ),
      ]);
    });
  });

  test('a dropped socket reconnects with growing backoff and resubscribes', () {
    fakeAsync((async) {
      final client = build();
      var reconnects = 0;
      client.reconnected.listen((_) => reconnects++);
      connect(async, client);

      sockets.last.serverClose(1006);
      async.elapse(const Duration(milliseconds: 999));
      expect(sockets.sockets, hasLength(1));
      async.elapse(const Duration(milliseconds: 1));
      expect(sockets.sockets, hasLength(2));

      // Fails again before the handshake: the next wait doubles.
      sockets.last.serverClose(1006);
      async.elapse(const Duration(milliseconds: 1999));
      expect(sockets.sockets, hasLength(2));
      async.elapse(const Duration(milliseconds: 1));
      expect(sockets.sockets, hasLength(3));

      sockets.last.established(socketId: '9.9');
      async.elapse(Duration.zero);
      expect(reconnects, 1);
      expect(sockets.last.sentEvents('pusher:subscribe'), hasLength(1));
      expect(
        Uri.splitQueryString(adapter.requests.last.body!)['socket_id'],
        '9.9',
      );

      // A successful handshake resets the backoff to 1 s.
      sockets.last.serverClose(1006);
      async.elapse(const Duration(seconds: 1));
      expect(sockets.sockets, hasLength(4));
    });
  });

  test('backoff never exceeds 30 s', () {
    fakeAsync((async) {
      final client = build();
      client.start();
      for (var i = 0; i < 8; i++) {
        sockets.last.serverClose(1006);
        async.elapse(Duration.zero);
        async.elapse(const Duration(seconds: 30));
      }
      expect(sockets.sockets, hasLength(9));
    });
  });

  test('error codes: 4000-4099 stop, 4100-4199 back off, 4200-4299 retry', () {
    fakeAsync((async) {
      final client = build();
      connect(async, client);
      sockets.last.serverEvent('pusher:error', {
        'code': 4201,
        'message': 'Generic reconnect immediately',
      });
      async.elapse(Duration.zero);
      expect(sockets.sockets, hasLength(2));

      sockets.last.established();
      async.elapse(Duration.zero);
      sockets.last.serverEvent('pusher:error', {'code': 4100});
      async.elapse(const Duration(milliseconds: 999));
      expect(sockets.sockets, hasLength(2));
      async.elapse(const Duration(milliseconds: 1));
      expect(sockets.sockets, hasLength(3));

      sockets.last.established();
      async.elapse(Duration.zero);
      sockets.last.serverEvent('pusher:error', {'code': 4001});
      async.elapse(const Duration(minutes: 2));
      expect(sockets.sockets, hasLength(3));
      expect(client.isRunning, isFalse);
      expect(sockets.last.clientClosed, isTrue);
    });
  });

  test('a close with a 4000-range code stops for good', () {
    fakeAsync((async) {
      final client = build();
      connect(async, client);
      sockets.last.serverClose(4009);
      async.elapse(const Duration(minutes: 2));
      expect(sockets.sockets, hasLength(1));
      expect(client.isRunning, isFalse);
    });
  });

  test('a forbidden channel is dropped; the others stay subscribed', () {
    fakeAsync((async) {
      adapter.on('POST', _authPath, (request) {
        final channel = Uri.splitQueryString(request.body!)['channel_name'];
        return channel == _members
            ? FakeResponse.json(403, {'message': 'Forbidden'})
            : FakeResponse.json(200, {'auth': 'app-key:ok'});
      });
      final client = build();
      connect(async, client, [_user, _members]);
      expect(client.channels, {_user});
      expect(client.isRunning, isTrue);
      expect(
        sockets.last.sentEvents('pusher:subscribe').single['data'],
        containsPair('channel', _user),
      );
    });
  });

  test('channel auth rejecting the token stops the client', () {
    fakeAsync((async) {
      adapter.reply('POST', _authPath, 401, {'message': 'Unauthenticated.'});
      final client = build();
      connect(async, client);
      expect(client.isRunning, isFalse);
      expect(client.channels, isEmpty);
      expect(tokens.token, isNull);
    });
  });

  test('silence triggers a ping; no pong reconnects', () {
    fakeAsync((async) {
      final client = build();
      connect(async, client);
      async.elapse(const Duration(seconds: 30));
      expect(sockets.last.sentEvents('pusher:ping'), hasLength(1));
      sockets.last.serverEvent('pusher:pong', {});
      async.elapse(const Duration(seconds: 29));
      expect(sockets.sockets, hasLength(1), reason: 'pong arrived in time');

      async.elapse(const Duration(seconds: 1));
      expect(sockets.last.sentEvents('pusher:ping'), hasLength(2));
      async.elapse(const Duration(seconds: 31));
      expect(sockets.sockets, hasLength(2));
    });
  });

  test('stop closes the socket and forgets the channels', () {
    fakeAsync((async) {
      final client = build();
      connect(async, client);
      client.stop();
      async.elapse(Duration.zero);
      expect(sockets.last.clientClosed, isTrue);
      expect(client.channels, isEmpty);
      expect(client.isConnected, isFalse);
      async.elapse(const Duration(minutes: 1));
      expect(sockets.sockets, hasLength(1));
    });
  });

  test('without Reverb configuration start does nothing', () {
    fakeAsync((async) {
      final client = build(env: const AppEnv(apiBaseUrl: testApiBase));
      client.start();
      async.elapse(const Duration(seconds: 5));
      expect(sockets.sockets, isEmpty);
      expect(client.isRunning, isFalse);
    });
  });

  test('unsubscribe tells the server', () {
    fakeAsync((async) {
      final client = build();
      connect(async, client);
      client.unsubscribe(_user);
      expect(sockets.last.sentEvents('pusher:unsubscribe').single['data'], {
        'channel': _user,
      });
    });
  });

  group('secure socket requirement', () {
    const insecure = AppEnv(
      apiBaseUrl: testApiBase,
      reverbAppKey: 'app-key',
      reverbHost: 'ws.test',
      reverbPort: 80,
      reverbScheme: 'http',
      reverbOrigin: 'http://luvzy.test',
    );

    test('release mode never opens a plain ws socket', () {
      final client = ReverbClient(
        api: api,
        env: insecure,
        connect: sockets.call,
        random: _NoJitter(),
        requireSecure: true,
      )..start();
      expect(sockets.sockets, isEmpty);
      expect(client.isRunning, isFalse);
    });

    test('release mode still opens wss', () {
      ReverbClient(
        api: api,
        env: _env,
        connect: sockets.call,
        random: _NoJitter(),
        requireSecure: true,
      ).start();
      expect(sockets.sockets, hasLength(1));
      expect(sockets.single.uri.scheme, 'wss');
    });

    test('debug mode may use ws for local development', () {
      ReverbClient(
        api: api,
        env: insecure,
        connect: sockets.call,
        random: _NoJitter(),
        requireSecure: false,
      ).start();
      expect(sockets.single.uri.scheme, 'ws');
    });
  });
}
