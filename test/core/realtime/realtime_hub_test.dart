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

  test(
    'member.session.ended on the user channel reports the server text',
    () async {
      final ended = <(String?, String?)>[];
      final endingHub = RealtimeHub(
        client: client,
        sessionSignals: signals.stream,
        onSessionEnded: ({code, message}) async => ended.add((code, message)),
      );
      await endingHub.start(userId: 7, role: 'girl', membersChannel: true);
      ReverbEvent ending(String channel) => ReverbEvent(
        channel: channel,
        event: 'member.session.ended',
        data: const {
          'code': 'verification_removed',
          'message':
              'Your account is no longer verified. Please sign in again.',
        },
      );
      client.eventController.add(ending('private-App.Members.girl'));
      await Future<void>.delayed(Duration.zero);
      expect(ended, isEmpty, reason: 'only the member\x27s own channel counts');
      client.eventController.add(ending(_user));
      await Future<void>.delayed(Duration.zero);
      expect(ended, [
        (
          'verification_removed',
          'Your account is no longer verified. Please sign in again.',
        ),
      ]);
      await endingHub.dispose();
    },
  );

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
      expect(changes, 1, reason: 'a reconnect waits for the debounce');
      async.elapse(const Duration(milliseconds: 300));
      expect(changes, 2);
      subscription.cancel();
      hub.dispose();
      async.flushMicrotasks();
    });
  });

  test('a reconnect burst gives one emission per watcher', () {
    fakeAsync((async) {
      final client = FakeReverbClient();
      final hub = RealtimeHub(client: client, sessionSignals: signals.stream);
      var changes = 0;
      var ownChanges = 0;
      final a = hub.changesOf({RealtimeResource.chat}).listen((_) => changes++);
      final b = hub
          .changesOf({RealtimeResource.wallet}, ownChannelOnly: true)
          .listen((_) => ownChanges++);
      client.reconnectedController
        ..add(null)
        ..add(null);
      async.elapse(const Duration(milliseconds: 100));
      client.reconnectedController.add(null);
      client.eventController.add(_update(['chat']));
      async.elapse(const Duration(milliseconds: 299));
      expect(changes, 0);
      expect(ownChanges, 0);
      async.elapse(const Duration(milliseconds: 1));
      expect(changes, 1);
      expect(ownChanges, 1);
      async.elapse(const Duration(seconds: 1));
      expect(changes, 1);
      expect(ownChanges, 1);
      a.cancel();
      b.cancel();
      hub.dispose();
      async.flushMicrotasks();
    });
  });

  test('ownChannelOnly ignores hints from the shared members channel', () {
    fakeAsync((async) {
      final client = FakeReverbClient();
      final hub = RealtimeHub(client: client, sessionSignals: signals.stream);
      hub.start(userId: 7, role: 'boy', membersChannel: true);
      async.flushMicrotasks();
      var shared = 0;
      var own = 0;
      final a = hub
          .changesOf({RealtimeResource.presence})
          .listen((_) => shared++);
      final b = hub
          .changesOf({RealtimeResource.presence}, ownChannelOnly: true)
          .listen((_) => own++);
      ReverbEvent on(String channel) => ReverbEvent(
        channel: channel,
        event: 'member.page.updated',
        data: const {
          'resources': ['presence'],
        },
      );
      client.eventController.add(on('private-App.Members.boy'));
      async.elapse(const Duration(milliseconds: 300));
      expect((shared, own), (1, 0));
      client.eventController.add(on(_user));
      async.elapse(const Duration(milliseconds: 300));
      expect((shared, own), (2, 1));
      client.eventController
        ..add(on('private-App.Members.boy'))
        ..add(_update(['presence']));
      async.elapse(const Duration(milliseconds: 300));
      expect((shared, own), (3, 2), reason: 'one batch, one emission');
      a.cancel();
      b.cancel();
      hub.dispose();
      async.flushMicrotasks();
    });
  });

  group('presence', () {
    ReverbEvent withMembers(
      Object? members, {
      List<String>? resources,
      String event = 'member.page.updated',
    }) => ReverbEvent(
      channel: _user,
      event: event,
      data: {
        if (resources != null) 'resources': resources,
        if (members != null) 'members': members,
      },
    );

    test('valid members are parsed and arrive before the resources', () {
      fakeAsync((async) {
        final client = FakeReverbClient();
        final hub = RealtimeHub(client: client, sessionSignals: signals.stream);
        final log = <Object>[];
        hub.presence.listen(log.add);
        hub.updates.listen(log.add);
        client.eventController.add(
          withMembers(
            [
              {'id': 4, 'online': true},
              {'id': 9, 'online': false},
            ],
            resources: ['home'],
          ),
        );
        async.elapse(const Duration(milliseconds: 300));
        expect(log, [
          {4: true, 9: false},
          {RealtimeResource.home},
        ]);
        hub.dispose();
        async.flushMicrotasks();
      });
    });

    test('malformed entries are skipped without throwing', () {
      fakeAsync((async) {
        final client = FakeReverbClient();
        final hub = RealtimeHub(client: client, sessionSignals: signals.stream);
        final batches = <Map<int, bool>>[];
        hub.presence.listen(batches.add);
        client.eventController.add(
          withMembers([
            {'id': 1, 'online': true},
            {'id': '2', 'online': true},
            {'id': 3, 'online': 'yes'},
            {'id': 0, 'online': true},
            {'id': -5, 'online': true},
            {'id': 1.5, 'online': true},
            {'id': 6},
            {'online': true},
            'junk',
            42,
            null,
          ]),
        );
        async.elapse(const Duration(milliseconds: 300));
        expect(batches, [
          {1: true},
        ]);
        client.eventController
          ..add(withMembers('not-a-list'))
          ..add(withMembers({'id': 1, 'online': true}))
          ..add(
            withMembers([
              {'id': 'x'},
            ]),
          );
        async.elapse(const Duration(seconds: 1));
        expect(batches, hasLength(1));
        hub.dispose();
        async.flushMicrotasks();
      });
    });

    test('a missing field emits no presence but resources still arrive', () {
      fakeAsync((async) {
        final client = FakeReverbClient();
        final hub = RealtimeHub(client: client, sessionSignals: signals.stream);
        final presence = <Map<int, bool>>[];
        final batches = <Set<RealtimeResource>>[];
        hub.presence.listen(presence.add);
        hub.updates.listen(batches.add);
        client.eventController.add(_update(['chat']));
        async.elapse(const Duration(milliseconds: 300));
        expect(presence, isEmpty);
        expect(batches, [
          {RealtimeResource.chat},
        ]);
        hub.dispose();
        async.flushMicrotasks();
      });
    });

    test('presence without resources still flushes', () {
      fakeAsync((async) {
        final client = FakeReverbClient();
        final hub = RealtimeHub(client: client, sessionSignals: signals.stream);
        final presence = <Map<int, bool>>[];
        final batches = <Set<RealtimeResource>>[];
        hub.presence.listen(presence.add);
        hub.updates.listen(batches.add);
        client.eventController.add(
          withMembers([
            {'id': 3, 'online': true},
          ]),
        );
        async.elapse(const Duration(milliseconds: 300));
        expect(presence, [
          {3: true},
        ]);
        expect(batches, isEmpty);
        hub.dispose();
        async.flushMicrotasks();
      });
    });

    test('the last value per member wins within a batch', () {
      fakeAsync((async) {
        final client = FakeReverbClient();
        final hub = RealtimeHub(client: client, sessionSignals: signals.stream);
        final presence = <Map<int, bool>>[];
        hub.presence.listen(presence.add);
        client.eventController
          ..add(
            withMembers([
              {'id': 5, 'online': true},
              {'id': 6, 'online': true},
              {'id': 5, 'online': false},
            ]),
          )
          ..add(
            withMembers([
              {'id': 6, 'online': false},
              {'id': 5, 'online': true},
            ]),
          );
        async.elapse(const Duration(milliseconds: 300));
        expect(presence, [
          {5: true, 6: false},
        ]);
        hub.dispose();
        async.flushMicrotasks();
      });
    });

    test('members on another event are ignored', () {
      fakeAsync((async) {
        final client = FakeReverbClient();
        final hub = RealtimeHub(client: client, sessionSignals: signals.stream);
        final presence = <Map<int, bool>>[];
        hub.presence.listen(presence.add);
        client.eventController.add(
          withMembers([
            {'id': 5, 'online': true},
          ], event: 'something.else'),
        );
        async.elapse(const Duration(seconds: 1));
        expect(presence, isEmpty);
        hub.dispose();
        async.flushMicrotasks();
      });
    });

    test('dispose closes the presence stream', () async {
      var done = false;
      hub.presence.listen((_) {}, onDone: () => done = true);
      await hub.dispose();
      await Future<void>.delayed(Duration.zero);
      expect(done, isTrue);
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
