import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/realtime/reverb_client.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/profile/profile_kit.dart';
import '../../fakes/support/module_test_kit.dart';

Future<void> _pump() => Future<void>.delayed(const Duration(milliseconds: 20));

void main() {
  late ModuleTestKit kit;
  late ProfileKit profile;

  setUp(() {
    kit = ModuleTestKit();
    profile = ProfileKit(kit);
  });

  tearDown(() async {
    await profile.dispose();
    await kit.dispose();
  });

  test('details shares one request, then fetches again', () async {
    kit.adapter.reply('GET', '/auth/me', 200, accountJson());
    final gate = Completer<void>();
    kit.adapter.on('GET', '/home', (_) async {
      await gate.future;
      return FakeResponse.json(200, homeJson());
    });
    final first = profile.repository.details();
    final second = profile.repository.details();
    await _pump();
    gate.complete();
    await Future.wait([first, second]);
    expect(kit.adapter.sent('GET', '/home'), hasLength(1));
    await profile.repository.details();
    expect(kit.adapter.sent('GET', '/home'), hasLength(2));
  });

  test('details clears the shared request after an error', () async {
    kit.adapter.reply('GET', '/home', 500, {'message': 'boom'});
    await expectLater(profile.repository.details(), throwsA(anything));
    kit.adapter.reply('GET', '/home', 200, homeJson());
    await profile.repository.details();
    expect(kit.adapter.sent('GET', '/home'), hasLength(2));
  });

  test('watchChanges ignores shared-channel hints, not own ones', () async {
    await kit.hub.start(userId: 1, role: 'boy', membersChannel: true);
    var changes = 0;
    final subscription = profile.repository.watchChanges().listen(
      (_) => changes++,
    );
    addTearDown(subscription.cancel);
    kit.socket.eventController.add(
      const ReverbEvent(
        channel: 'private-App.Members.boy',
        event: 'member.page.updated',
        data: {
          'resources': ['presence', 'profile'],
        },
      ),
    );
    await _pump();
    expect(changes, 0);
    kit.pushUpdate(['presence']);
    await _pump();
    expect(changes, 1);
  });

  /// Replies to `GET /home`: the first request waits on [gate] and says
  /// online; later ones answer offline at once.
  void stubHome(Completer<void> gate) {
    var calls = 0;
    kit.adapter.on('GET', '/home', (_) async {
      if (++calls == 1) {
        await gate.future;
        return FakeResponse.json(200, homeJson(online: true));
      }
      return FakeResponse.json(200, homeJson(online: false));
    });
  }

  test('a write while a request runs: the next call fetches anew', () async {
    kit.adapter.reply('PATCH', '/home/presence', 200, {'online': false});
    final gate = Completer<void>();
    stubHome(gate);
    final stale = profile.repository.details();
    await _pump();
    await profile.repository.setPresence(false);
    final fresh = await profile.repository.details();
    expect(kit.adapter.sent('GET', '/home'), hasLength(2));
    expect(fresh.online, isFalse);
    gate.complete();
    expect((await stale).online, isTrue);
  });

  test(
    'an own hint while a request runs: the next call fetches anew',
    () async {
      final gate = Completer<void>();
      stubHome(gate);
      final stale = profile.repository.details();
      final done = Completer<bool>();
      final subscription = profile.repository.watchChanges().listen(
        // The listener refetches, like the shell does.
        (_) async => done.complete((await profile.repository.details()).online),
      );
      addTearDown(subscription.cancel);
      await _pump();
      kit.pushUpdate(['presence']);
      expect(await done.future.timeout(const Duration(seconds: 2)), isFalse);
      expect(kit.adapter.sent('GET', '/home'), hasLength(2));
      gate.complete();
      await stale;
    },
  );

  test(
    'session end while a request runs: the next call fetches anew',
    () async {
      final gate = Completer<void>();
      stubHome(gate);
      final stale = profile.repository.details();
      await _pump();
      profile.repository.sessionEnded();
      final fresh = await profile.repository.details();
      expect(kit.adapter.sent('GET', '/home'), hasLength(2));
      expect(fresh.online, isFalse);
      gate.complete();
      await stale;
    },
  );

  test('an older completion keeps the newer shared request', () async {
    final gate = Completer<void>();
    final newer = Completer<void>();
    var calls = 0;
    kit.adapter.on('GET', '/home', (_) async {
      final mine = ++calls;
      if (mine == 1) await gate.future;
      if (mine == 2) await newer.future;
      return FakeResponse.json(200, homeJson());
    });
    final stale = profile.repository.details();
    await _pump();
    profile.repository.sessionEnded();
    final second = profile.repository.details();
    await _pump();
    gate.complete();
    await stale;
    final third = profile.repository.details();
    newer.complete();
    await Future.wait([second, third]);
    expect(kit.adapter.sent('GET', '/home'), hasLength(2));
  });
}
