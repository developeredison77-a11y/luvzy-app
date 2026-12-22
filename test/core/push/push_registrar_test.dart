import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/composition/session_hooks.dart';
import 'package:luvzy_app/core/push/push_device_remote_data_source.dart';
import 'package:luvzy_app/core/push/push_messaging.dart';
import 'package:luvzy_app/core/push/push_registrar.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/core/fake_push_messaging.dart';

final order = <String>[];

class _SlowUnregister extends FakePushMessaging {
  _SlowUnregister(this.gate);

  final Completer<void> gate;
  final log = <String>[];

  @override
  Future<PushRegistration?> register() {
    log.add('register');
    return super.register();
  }

  @override
  Future<void> unregister() async {
    log.add('unregister');
    await gate.future;
    await super.unregister();
  }
}

class _HangingMessaging extends FakePushMessaging {
  _HangingMessaging(this.gate);

  final Completer<PushRegistration?> gate;

  @override
  Future<PushRegistration?> register() => gate.future;
}

const _girl = SessionContext(userId: 1, role: 'girl', isActive: true);
const _boy = SessionContext(userId: 2, role: 'boy', isActive: true);

/// A registrar whose notification permission is read from [permission].
PushRegistrar _withPermission(
  FakeHttpAdapter api,
  FakePushMessaging messaging,
  String? Function() permission,
) => PushRegistrar(
  messaging: messaging,
  devices: PushDeviceRemoteDataSource(testClient(api)),
  notificationsPermission: () async => permission(),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeHttpAdapter api;
  late FakePushMessaging messaging;
  late PushRegistrar registrar;

  setUp(() {
    order.clear();
    api = FakeHttpAdapter()..reply('POST', '/devices', 204);
    messaging = FakePushMessaging();
    registrar = PushRegistrar(
      messaging: messaging,
      devices: PushDeviceRemoteDataSource(testClient(api)),
    );
  });

  tearDown(() => registrar.stop());

  test('an active girl registers and posts the id', () async {
    await registrar.start(_girl);

    final sent = api.sent('POST', '/devices').toList();
    expect(sent, hasLength(1));
    expect(sent.single.json, {
      'fid': 'fid-1',
      'platform': 'android',
      'app_version': '1.2.3',
    });
    expect(sent.single.headers['authorization'], 'Bearer test-token');
  });

  test(
    'a hanging native register does not hold back the other hooks',
    () async {
      final gate = Completer<PushRegistration?>();
      final slow = _HangingMessaging(gate);
      final hooks = SessionHooks(
        onStarted: [
          PushRegistrar(
            messaging: slow,
            devices: PushDeviceRemoteDataSource(testClient(api)),
          ).startInBackground,
          (session) async => order.add('module'),
        ],
      );

      await hooks.started(_girl).timeout(const Duration(seconds: 2));

      expect(order, ['module']);
      expect(api.requests, isEmpty);
      gate.complete(null);
    },
  );

  test('a start right after a stop waits for the native unregister', () async {
    final gate = Completer<void>();
    final slow = _SlowUnregister(gate);
    final late = PushRegistrar(
      messaging: slow,
      devices: PushDeviceRemoteDataSource(testClient(api)),
    );
    await late.start(_girl);
    final stopping = late.stop();
    final starting = late.start(_girl);
    await pumpEventQueue();

    expect(slow.log, ['register', 'unregister'], reason: 'register waits');

    gate.complete();
    await stopping;
    await starting;

    expect(slow.log, ['register', 'unregister', 'register']);
    await late.stop();
  });

  test('a boy registers too, an account behind a gate does not', () async {
    await registrar.start(
      const SessionContext(userId: 1, role: 'girl', isActive: false),
    );
    expect(messaging.registers, 0);
    expect(api.requests, isEmpty);

    await registrar.start(_boy);

    expect(messaging.registers, 1);
    final sent = api.sent('POST', '/devices').toList();
    expect(sent, hasLength(1));
    expect(sent.single.json['fid'], 'fid-1');
  });

  test(
    'a new id from the native side is posted again, a repeat is not',
    () async {
      await registrar.start(_girl);
      messaging.emitRegistration('fid-2');
      messaging.emitRegistration('fid-2');
      await pumpEventQueue();

      final sent = api.sent('POST', '/devices').map((r) => r.json).toList();
      expect(sent.map((body) => body['fid']), ['fid-1', 'fid-2']);
      expect(sent.last['app_version'], '1.2.3');
    },
  );

  test('a failed post is retried on the next registration event', () async {
    api.reply('POST', '/devices', 500, {'message': 'boom'});
    await registrar.start(_girl);
    api.reply('POST', '/devices', 204);
    messaging.emitRegistration('fid-1');
    await pumpEventQueue();

    expect(api.sent('POST', '/devices'), hasLength(2));
  });

  test('stop unregisters natively and stops listening', () async {
    await registrar.start(_girl);
    await registrar.stop();

    expect(messaging.unregisters, 1);
    expect(messaging.listening, isFalse);
    messaging.emitRegistration('fid-9');
    await pumpEventQueue();
    expect(api.sent('POST', '/devices'), hasLength(1));
  });

  test('stop without a registration does not call the native side', () async {
    await registrar.start(
      const SessionContext(userId: 2, role: 'boy', isActive: false),
    );
    await registrar.stop();

    expect(messaging.unregisters, 0);
  });

  test('without a push side nothing is posted or listened to', () async {
    messaging.current = null;
    await registrar.start(_girl);
    await registrar.stop();

    expect(api.requests, isEmpty);
    expect(messaging.listening, isFalse);
    expect(messaging.unregisters, 0);
  });

  _callAlertTests();

  group('notification permission', () {
    test('is sent with the registration', () async {
      final withPermission = _withPermission(api, messaging, () => 'granted');
      addTearDown(withPermission.stop);

      await withPermission.start(_boy);

      expect(api.sent('POST', '/devices').single.json, {
        'fid': 'fid-1',
        'platform': 'android',
        'app_version': '1.2.3',
        'notifications_permission': 'granted',
      });
    });

    test('a changed permission posts the device again on resume', () async {
      var permission = 'unknown';
      final withPermission = _withPermission(api, messaging, () => permission);
      addTearDown(withPermission.stop);
      await withPermission.start(_boy);

      permission = 'granted';
      TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      );
      await pumpEventQueue();
      // An unchanged permission does not post again.
      await withPermission.refreshPermission();

      final sent = api.sent('POST', '/devices').map((r) => r.json).toList();
      expect(sent.map((body) => body['notifications_permission']), [
        'unknown',
        'granted',
      ]);
    });

    test('a failing permission read still registers, without it', () async {
      final broken = PushRegistrar(
        messaging: messaging,
        devices: PushDeviceRemoteDataSource(testClient(api)),
        notificationsPermission: () async => throw StateError('plugin'),
      );
      addTearDown(broken.stop);

      await broken.start(_girl);

      expect(
        api
            .sent('POST', '/devices')
            .single
            .json
            .containsKey('notifications_permission'),
        isFalse,
      );
    });

    test('after stop nothing is posted on resume', () async {
      var permission = 'unknown';
      final withPermission = _withPermission(api, messaging, () => permission);
      await withPermission.start(_boy);
      await withPermission.stop();

      permission = 'granted';
      TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      );
      await pumpEventQueue();

      expect(api.sent('POST', '/devices'), hasLength(1));
    });
  });

  group('MethodChannelPushMessaging', () {
    test('a missing channel is a safe no-op', () async {
      final push = MethodChannelPushMessaging(android: true);

      expect(await push.register(), isNull);
      await push.unregister();
    });

    test('other platforms do nothing', () async {
      final push = MethodChannelPushMessaging(android: false);

      expect(await push.register(), isNull);
      await push.unregister();
      expect(await push.registrations.isEmpty, isTrue);
    });

    test('register reads the native id and version', () async {
      const channel = MethodChannel('luvzy/push');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      Object? arguments;
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'register');
        arguments = call.arguments;
        return {'id': 'abc', 'appVersion': '2.0.1'};
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      final result = await MethodChannelPushMessaging(
        android: true,
        apiBaseUrl: () => 'http://127.0.0.1:8030',
      ).register();

      expect(arguments, {'apiHost': '127.0.0.1'});
      expect(result, const PushRegistration(id: 'abc', appVersion: '2.0.1'));
    });
  });
}

class _Clock {
  DateTime now = DateTime(2026, 12, 20, 8);
}

void _callAlertTests() {
  group('call alert state', () {
    late FakeHttpAdapter api;
    late FakePushMessaging messaging;
    late _Clock clock;
    late String channel;
    late String fullScreen;
    late PushRegistrar registrar;

    setUp(() {
      api = FakeHttpAdapter()..reply('POST', '/devices', 204);
      messaging = FakePushMessaging();
      clock = _Clock();
      channel = 'enabled';
      fullScreen = 'granted';
      registrar = PushRegistrar(
        messaging: messaging,
        devices: PushDeviceRemoteDataSource(testClient(api)),
        notificationsPermission: () async => 'granted',
        callAlertsState: () async => (channel: channel, fullScreen: fullScreen),
        now: () => clock.now,
      );
    });

    tearDown(() => registrar.stop());

    List<Map<String, Object?>> posts() =>
        api.sent('POST', '/devices').map((r) => r.json).toList();

    test('is sent with the registration', () async {
      await registrar.start(_girl);

      expect(posts().single, {
        'fid': 'fid-1',
        'platform': 'android',
        'app_version': '1.2.3',
        'notifications_permission': 'granted',
        'incoming_call_channel': 'enabled',
        'full_screen_intent': 'granted',
      });
    });

    test(
      'a changed value posts again on resume, an unchanged one not',
      () async {
        await registrar.start(_girl);
        await registrar.refreshPermission();
        expect(posts(), hasLength(1));

        channel = 'blocked';
        await registrar.refreshPermission();
        fullScreen = 'denied';
        await registrar.refreshPermission();
        await registrar.refreshPermission();

        expect(posts().map((b) => b['incoming_call_channel']), [
          'enabled',
          'blocked',
          'blocked',
        ]);
        expect(posts().last['full_screen_intent'], 'denied');
      },
    );

    test('an unchanged state is posted again after 12 hours', () async {
      await registrar.start(_girl);

      clock.now = clock.now.add(const Duration(hours: 11, minutes: 59));
      await registrar.refreshPermission();
      expect(posts(), hasLength(1));

      clock.now = clock.now.add(const Duration(minutes: 2));
      await registrar.refreshPermission();
      expect(posts(), hasLength(2));

      await registrar.refreshPermission();
      expect(posts(), hasLength(2));
    });

    test('forcePost posts even when nothing changed and reports it', () async {
      await registrar.start(_girl);

      expect(await registrar.forcePost(), isTrue);
      expect(posts(), hasLength(2));
    });

    test('forcePost reports a failed post', () async {
      await registrar.start(_girl);
      api.reply('POST', '/devices', 500, {'message': 'boom'});

      expect(await registrar.forcePost(), isFalse);
    });

    test('forcePost without a registration does nothing', () async {
      expect(await registrar.forcePost(), isFalse);
      expect(api.requests, isEmpty);
    });

    test('a failing probe still registers, without the fields', () async {
      final broken = PushRegistrar(
        messaging: messaging,
        devices: PushDeviceRemoteDataSource(testClient(api)),
        callAlertsState: () async => throw StateError('channel'),
      );
      addTearDown(broken.stop);

      await broken.start(_girl);

      final body = posts().single;
      expect(body.containsKey('incoming_call_channel'), isFalse);
      expect(body.containsKey('full_screen_intent'), isFalse);
    });
  });
}
