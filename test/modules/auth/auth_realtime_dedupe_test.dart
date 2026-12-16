import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/realtime/reverb_client.dart';

import '../../fakes/auth/auth_test_kit.dart';
import '../../fakes/auth/fake_auth_repository.dart';
import '../../fakes/core/fake_http_adapter.dart';

Future<void> _pump() => Future<void>.delayed(const Duration(milliseconds: 400));

void main() {
  late AuthStack stack;

  setUp(() => stack = AuthStack(token: 'good'));
  tearDown(() => stack.dispose());

  test('a forced refresh always asks the server, even while another one '
      'runs (it may predate a change the caller saw)', () async {
    final gate = Completer<void>();
    stack.adapter.on('GET', '/auth/me', (_) async {
      await gate.future;
      return FakeResponse.json(200, {'user': userJson(id: 4)});
    });
    final first = stack.repository.currentAccount(refresh: true);
    final second = stack.repository.currentAccount(refresh: true);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    gate.complete();
    await Future.wait([first, second]);
    expect(stack.adapter.sent('GET', '/auth/me'), hasLength(2));
  });

  test('a failed forced refresh is retried by the next call', () async {
    stack.adapter.reply('GET', '/auth/me', 500, {'message': 'x'});
    await expectLater(
      stack.repository.currentAccount(refresh: true),
      throwsA(anything),
    );
    stack.adapter.reply('GET', '/auth/me', 200, {'user': userJson(id: 4)});
    await stack.repository.currentAccount(refresh: true);
    expect(stack.adapter.sent('GET', '/auth/me'), hasLength(2));
  });

  test('watchAccountChanges only follows the own channel', () async {
    await stack.hub.start(userId: 4, role: 'girl', membersChannel: true);
    var changes = 0;
    final subscription = stack.repository.watchAccountChanges().listen(
      (_) => changes++,
    );
    addTearDown(subscription.cancel);
    ReverbEvent on(String channel) => ReverbEvent(
      channel: channel,
      event: 'member.page.updated',
      data: const {
        'resources': ['account'],
      },
    );
    stack.reverb.eventController.add(on('private-App.Members.girl'));
    await _pump();
    expect(changes, 0);
    stack.reverb.eventController.add(on('private-App.Models.User.4'));
    await _pump();
    expect(changes, 1);
  });

  /// `GET /auth/me`: the first request waits on [gate] and says user 4; later
  /// ones answer user 5 at once.
  void stubMe(Completer<void> gate) {
    var calls = 0;
    stack.adapter.on('GET', '/auth/me', (_) async {
      if (++calls == 1) {
        await gate.future;
        return FakeResponse.json(200, {'user': userJson(id: 4)});
      }
      return FakeResponse.json(200, {'user': userJson(id: 5)});
    });
  }

  Future<void> wait20() =>
      Future<void>.delayed(const Duration(milliseconds: 20));

  test('uncached currentAccount shares one request', () async {
    final gate = Completer<void>();
    stack.adapter.on('GET', '/auth/me', (_) async {
      await gate.future;
      return FakeResponse.json(200, {'user': userJson(id: 4)});
    });
    final first = stack.repository.currentAccount();
    final second = stack.repository.currentAccount();
    await wait20();
    gate.complete();
    await Future.wait([first, second]);
    expect(stack.adapter.sent('GET', '/auth/me'), hasLength(1));
  });

  test('refreshSession while a request runs: next call fetches anew', () async {
    final gate = Completer<void>();
    stubMe(gate);
    final stale = stack.repository.currentAccount(refresh: true);
    await wait20();
    expect((await stack.repository.refreshSession()).id, 5);
    expect((await stack.repository.currentAccount(refresh: true)).id, 5);
    expect(stack.adapter.sent('GET', '/auth/me'), hasLength(3));
    gate.complete();
    expect((await stale).id, 4);
  });

  test(
    'an account hint while a request runs: next call fetches anew',
    () async {
      await stack.hub.start(userId: 4, role: 'girl', membersChannel: false);
      final gate = Completer<void>();
      stubMe(gate);
      final stale = stack.repository.currentAccount(refresh: true);
      final done = Completer<int>();
      final subscription = stack.repository.watchAccountChanges().listen(
        (_) async => done.complete(
          (await stack.repository.currentAccount(refresh: true)).id,
        ),
      );
      addTearDown(subscription.cancel);
      await wait20();
      stack.reverb.eventController.add(
        const ReverbEvent(
          channel: 'private-App.Models.User.4',
          event: 'member.page.updated',
          data: {
            'resources': ['account'],
          },
        ),
      );
      expect(await done.future.timeout(const Duration(seconds: 3)), 5);
      expect(stack.adapter.sent('GET', '/auth/me'), hasLength(2));
      gate.complete();
      await stale;
    },
  );

  test('session end while a request runs: next call fetches anew', () async {
    final gate = Completer<void>();
    stubMe(gate);
    final stale = stack.repository.currentAccount(refresh: true);
    await wait20();
    await stack.repository.endSession();
    stack.tokens.token = 'next'; // the next member signs in
    expect((await stack.repository.currentAccount(refresh: true)).id, 5);
    expect(stack.adapter.sent('GET', '/auth/me'), hasLength(2));
    gate.complete();
    await stale;
  });
}
