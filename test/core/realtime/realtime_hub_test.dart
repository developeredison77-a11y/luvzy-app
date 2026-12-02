import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/api/session_signal.dart';
import 'package:luvzy_app/core/config/app_env.dart';
import 'package:luvzy_app/core/realtime/realtime_hub.dart';
import 'package:luvzy_app/core/realtime/realtime_resource.dart';
import 'package:luvzy_app/core/realtime/reverb_client.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/core/fake_reverb_client.dart';
import '../../fakes/core/fake_web_socket_channel.dart';
import '../../fakes/core/memory_token_store.dart';

const _user = 'private-App.Models.User.7';

ReverbEvent _update(List<String> resources) => ReverbEvent(
  channel: _user,
  event: 'member.page.updated',
  data: {'resources': resources},
);

void main() {
  late FakeReverbClient client;
  late StreamController<SessionSignal> signals;
  late RealtimeHub hub;

  setUp(() {
    client = FakeReverbClient();
    signals = StreamController<SessionSignal>.broadcast();
    hub = RealtimeHub(client: client, sessionSignals: signals.stream);
  });

  tearDown(() async {
    await hub.dispose();
    await signals.close();
  });

  test('the user channel always, the role channel only when active', () async {
    await hub.start(userId: 7, role: 'girl', membersChannel: false);
    expect(client.subscribed, {_user});
    expect(client.starts, 1);

    await hub.start(userId: 7, role: 'girl', membersChannel: true);
    expect(client.subscribed, {_user, 'private-App.Members.girl'});

    await hub.start(userId: 7, role: 'girl', membersChannel: false);
    expect(client.subscribed, {_user});
    expect(client.unsubscribed, ['private-App.Members.girl']);

    await hub.start(userId: 7, role: 'admin', membersChannel: true);
    expect(client.subscribed, {_user}, reason: 'only boy/girl roles exist');
  });

  test('another member restarts the subscriptions', () async {
    await hub.start(userId: 7, role: 'boy', membersChannel: true);
    await hub.start(userId: 8, role: 'boy', membersChannel: true);
    expect(client.stops, 1);
    expect(client.subscribed, {
      'private-App.Models.User.8',
      'private-App.Members.boy',
    });
  });

  test('updates are batched for 300 ms; unknown resources are ignored', () {
    fakeAsync((async) {
      final client = FakeReverbClient();
      final hub = RealtimeHub(client: client, sessionSignals: signals.stream);
      final batches = <Set<RealtimeResource>>[];
      hub.updates.listen(batches.add);
      client.eventController
        ..add(_update(['chat']))
        ..add(_update(['wallet', 'not-a-resource']));
      async.elapse(const Duration(milliseconds: 200));
      client.eventController.add(_update(['chat', 'home']));
      async.elapse(const Duration(milliseconds: 299));
      expect(batches, isEmpty);
      async.elapse(const Duration(milliseconds: 1));
      expect(batches, [
        {RealtimeResource.chat, RealtimeResource.wallet, RealtimeResource.home},
      ]);
      client.eventController.add(_update(['nothing-known']));
      async.elapse(const Duration(seconds: 1));
      expect(batches, hasLength(1));
      hub.dispose();
      async.flushMicrotasks();
    });
  });

  test('changesOf fires for watched resources and after a reconnect', () {
    fakeAsync((async) {
      final client = FakeReverbClient();
      final hub = RealtimeHub(client: client, sessionSignals: signals.stream);
      var changes = 0;
      final subscription = hub
          .changesOf({RealtimeResource.chat})
          .listen((_) => changes++);
      client.eventController.add(_update(['wallet']));
      async.elapse(const Duration(milliseconds: 300));
      expect(changes, 0);
      client.eventController.add(_update(['chat']));
      async.elapse(const Duration(milliseconds: 300));
      expect(changes, 1);
      client.reconnectedController.add(null);
      async.flushMicrotasks();
      expect(changes, 2);
      subscription.cancel();
      hub.dispose();
      async.flushMicrotasks();
    });
  });

  test('an expired session stops the socket; a gate does not', () async {
    await hub.start(userId: 7, role: 'boy', membersChannel: true);
    signals.add(const AccessGated(code: AccessGated.verificationPending));
    await Future<void>.delayed(Duration.zero);
    expect(client.stops, 0);
    signals.add(const SessionExpired());
    await Future<void>.delayed(Duration.zero);
    expect(client.stops, 1);
    expect(client.subscribed, isEmpty);
  });

  test('end to end over the Pusher protocol', () {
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
      final liveHub = RealtimeHub(
        client: real,
        sessionSignals: api.sessionSignals,
      );
      final batches = <Set<RealtimeResource>>[];
      liveHub.updates.listen(batches.add);
      liveHub.start(userId: 7, role: 'boy', membersChannel: true);
      async.elapse(Duration.zero);
      sockets.last.established();
      async.elapse(Duration.zero);
      expect(
        sockets.last
            .sentEvents('pusher:subscribe')
            .map((e) => (e['data']! as Map)['channel']),
        {_user, 'private-App.Members.boy'},
      );
      sockets.last.serverEvent('member.page.updated', {
        'resources': ['notifications'],
      }, channel: 'private-App.Members.boy');
      async.elapse(const Duration(milliseconds: 300));
      expect(batches, [
        {RealtimeResource.notifications},
      ]);
      liveHub.stop();
      async.elapse(Duration.zero);
      expect(sockets.last.clientClosed, isTrue);
      liveHub.dispose();
      api.dispose();
      async.elapse(Duration.zero);
    });
  });
}
