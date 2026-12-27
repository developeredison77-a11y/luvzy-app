import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/modules/profile/domain/usecases/set_presence.dart';

import '../../fakes/profile/profile_kit.dart';
import '../../fakes/support/module_test_kit.dart';

void main() {
  late ModuleTestKit kit;
  late ProfileKit profile;
  late List<String> log;

  setUp(() {
    kit = ModuleTestKit();
    profile = ProfileKit(kit);
    log = [];
  });

  tearDown(() async {
    await profile.dispose();
    await kit.dispose();
  });

  SetPresence build({Future<void> Function()? refresh}) => SetPresence(
    profile.repository,
    beforeOnline: () async => log.add('before'),
    refreshDevice: refresh ?? () async => log.add('refresh'),
  );

  void refuse() => kit.adapter.reply('PATCH', '/home/presence', 409, {
    'message': 'No ring phone.',
    'code': 'ring_device_required',
    'reason': 'notifications_denied',
  });

  test('going online refreshes the device first', () async {
    kit.adapter.reply('PATCH', '/home/presence', 200, {'online': true});

    expect(await build()(true), isTrue);

    expect(log, ['before']);
    expect(kit.adapter.sent('PATCH', '/home/presence'), hasLength(1));
  });

  test('going offline does not touch the device', () async {
    kit.adapter.reply('PATCH', '/home/presence', 200, {'online': false});

    expect(await build()(false), isFalse);

    expect(log, isEmpty);
  });

  test('a ring_device_required refusal re-posts the device and retries '
      'once', () async {
    refuse();
    final presence = build(
      refresh: () async {
        log.add('refresh');
        kit.adapter.reply('PATCH', '/home/presence', 200, {'online': true});
      },
    );

    expect(await presence(true), isTrue);

    expect(log, ['before', 'refresh']);
    expect(kit.adapter.sent('PATCH', '/home/presence'), hasLength(2));
  });

  test(
    'a second refusal is thrown with its reason, no third request',
    () async {
      refuse();

      await expectLater(
        build()(true),
        throwsA(
          isA<Failure>()
              .having((f) => f.code, 'code', 'ring_device_required')
              .having((f) => f.reason, 'reason', 'notifications_denied')
              .having((f) => f.statusCode, 'status', 409),
        ),
      );

      expect(log, ['before', 'refresh']);
      expect(kit.adapter.sent('PATCH', '/home/presence'), hasLength(2));
    },
  );

  test('other errors are thrown as before, without a retry', () async {
    kit.adapter.reply('PATCH', '/home/presence', 403, {'message': 'No.'});

    await expectLater(
      build()(true),
      throwsA(isA<Failure>().having((f) => f.serverMessage, 'msg', 'No.')),
    );

    expect(log, ['before']);
    expect(kit.adapter.sent('PATCH', '/home/presence'), hasLength(1));
  });

  test('a throwing device post never blocks going online', () async {
    kit.adapter.reply('PATCH', '/home/presence', 200, {'online': true});
    final presence = SetPresence(
      profile.repository,
      beforeOnline: () async => throw StateError('plugin'),
    );

    expect(await presence(true), isTrue);
  });

  test(
    'a call in progress refuses both directions without any request',
    () async {
      var inCall = true;
      final presence = SetPresence(
        profile.repository,
        beforeOnline: () async => log.add('before'),
        callInProgress: () => inCall,
      );

      for (final online in [true, false]) {
        await expectLater(
          presence(online),
          throwsA(
            isA<Failure>()
                .having((f) => f.kind, 'kind', FailureKind.conflict)
                .having((f) => f.code, 'code', SetPresence.lockedInCall),
          ),
        );
      }
      expect(log, isEmpty);
      expect(kit.adapter.sent('PATCH', '/home/presence'), isEmpty);

      inCall = false;
      kit.adapter.reply('PATCH', '/home/presence', 200, {'online': false});
      expect(await presence(false), isFalse);
    },
  );
}
