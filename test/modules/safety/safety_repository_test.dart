import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/api/session_signal.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/core/text/failure_messages.dart';
import 'package:luvzy_app/modules/safety/blocked/presentation/bloc/blocked_event.dart';
import 'package:luvzy_app/modules/safety/blocked/presentation/bloc/blocked_state.dart';
import 'package:luvzy_app/modules/safety/domain/entities/blocked_member.dart';
import 'package:luvzy_app/modules/safety/domain/entities/member_report.dart';
import 'package:luvzy_app/modules/safety/report/presentation/widgets/report_member_sheet.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/safety/safety_kit.dart';
import '../../fakes/support/module_test_kit.dart';

void main() {
  late ModuleTestKit kit;
  late SafetyKit safety;

  setUp(() {
    kit = ModuleTestKit();
    safety = SafetyKit(kit);
  });

  tearDown(() => kit.dispose());

  group('SafetyRepository', () {
    test('blocked sends paging and reads members and meta', () async {
      kit.adapter.reply(
        'GET',
        '/safety/blocked',
        200,
        blockedPageJson(
          [
            {
              ...blockedJson(42, 'Asha'),
              'photo': 'http://localhost/api/v1/home/profiles/42/photo',
            },
            blockedJson(43, 'Ravi', age: null),
          ],
          total: 45,
          last: 3,
        ),
      );
      final page = await safety.repository.blockedMembers(page: 2, perPage: 20);
      final request = kit.adapter.requests.single;
      expect(request.uri.queryParameters, {
        'include': 'chat',
        'page': '2',
        'per_page': '20',
      });
      expect(request.headers['authorization'], 'Bearer test-token');
      expect(page.items.map((m) => (m.name, m.age)), [
        ('Asha', 27),
        ('Ravi', null),
      ]);
      expect(
        page.items.first.photoUrl,
        'https://api.test/api/v1/home/profiles/42/photo',
      );
      expect(page.items.first.blockedAt, isNotNull);
      expect(page.items.first.scope, BlockScope.all);
      expect(page.currentPage, 1);
      expect(page.lastPage, 3);
      expect(page.total, 45);
    });

    test('unblock uses DELETE /safety/blocked/{id}', () async {
      kit.adapter.reply('DELETE', '/safety/blocked/42', 200, {'active': false});
      await safety.repository.unblock(42, BlockScope.all);
      final request = kit.adapter.sent('DELETE', '/safety/blocked/42').single;
      expect(request.uri.queryParameters, isEmpty);
    });

    test('a new report (201) sends category, details and block', () async {
      kit.adapter.reply('POST', '/safety/reports', 201, {
        'data': {'id': 17, 'status': 'open'},
        'duplicate': false,
        'blocked': true,
      });
      final result = await safety.repository.report(
        const MemberReport(
          userId: 42,
          category: ReportCategory.harassment,
          details: '  Rude messages  ',
          block: true,
        ),
      );
      expect(kit.adapter.requests.single.json, {
        'user_id': 42,
        'category': 'harassment',
        'details': 'Rude messages',
        'block': true,
      });
      expect(result.id, 17);
      expect(result.duplicate, isFalse);
      expect(result.blocked, isTrue);
    });

    test('empty details and no block are left out of the body', () async {
      kit.adapter.reply('POST', '/safety/reports', 201, {
        'data': {'id': 1},
        'duplicate': false,
        'blocked': false,
      });
      await safety.repository.report(
        const MemberReport(
          userId: 5,
          category: ReportCategory.spam,
          details: '   ',
        ),
      );
      expect(kit.adapter.requests.single.json, {
        'user_id': 5,
        'category': 'spam',
      });
    });

    test('a repeated report (200) is flagged as a duplicate', () async {
      kit.adapter.reply('POST', '/safety/reports', 200, {
        'data': {'id': 17, 'status': 'open'},
        'duplicate': true,
        'blocked': false,
      });
      final result = await safety.repository.report(
        const MemberReport(userId: 42, category: ReportCategory.harassment),
      );
      expect(result.duplicate, isTrue);
      expect(result.id, 17);
    });

    test('a refused report (422) carries the field message', () async {
      kit.adapter.reply('POST', '/safety/reports', 422, {
        'message': 'The given data was invalid.',
        'errors': {
          'user_id': ['You cannot report yourself.'],
        },
      });
      await expectLater(
        safety.repository.report(
          const MemberReport(userId: 1, category: ReportCategory.spam),
        ),
        throwsA(
          isA<Failure>()
              .having((f) => f.statusCode, 'status', 422)
              .having(
                (f) => safetyFailureText(english, f),
                'message',
                'You cannot report yourself.',
              ),
        ),
      );
    });

    test('closing the account sends DELETE and drops the token', () async {
      kit.adapter.reply('POST', '/account/deletion', 200, {
        'message': 'Your account has been closed.',
        'data': {'closed_at': '2026-11-19T06:30:00.000000Z'},
      });
      final message = await safety.repository.closeAccount(
        reason: ' Moving on ',
      );
      expect(kit.adapter.requests.single.json, {
        'confirmation': 'DELETE',
        'reason': 'Moving on',
      });
      expect(message, 'Your account has been closed.');
      expect(kit.tokens.token, isNull);
    });

    test('closing without a reason omits it', () async {
      kit.adapter.reply('POST', '/account/deletion', 200, {
        'message': 'Closed.',
      });
      await safety.repository.closeAccount();
      expect(kit.adapter.requests.single.json, {'confirmation': 'DELETE'});
    });

    test('a refusal (422 errors.account) keeps the session', () async {
      kit.adapter.reply('POST', '/account/deletion', 422, {
        'message': 'The given data was invalid.',
        'errors': {
          'account': ['Finish your call before closing your account.'],
        },
      });
      await expectLater(
        safety.repository.closeAccount(),
        throwsA(
          isA<Failure>().having(
            (f) => safetyFailureText(english, f),
            'message',
            'Finish your call before closing your account.',
          ),
        ),
      );
      expect(kit.tokens.token, 'test-token');
    });

    test('block sends POST /safety/blocked with the scope', () async {
      kit.adapter.reply('POST', '/safety/blocked', 200, {
        'blocked': 'chat',
        'user_id': 9,
      });
      await safety.repository.block(9, BlockScope.chat);
      expect(kit.adapter.requests.single.json, {'user_id': 9, 'scope': 'chat'});
    });

    test('a chat report sends the conversation, messages and scope', () async {
      kit.adapter.reply('POST', '/safety/reports', 201, {
        'data': {'id': 3},
        'duplicate': false,
        'blocked': true,
        'block_scope': 'chat',
      });
      await safety.repository.report(
        const MemberReport(
          userId: 9,
          category: ReportCategory.inappropriateContent,
          block: true,
          blockScope: BlockScope.chat,
          conversationId: 55,
          messageIds: [101, 102],
        ),
      );
      expect(kit.adapter.requests.single.json, {
        'user_id': 9,
        'category': 'inappropriate_content',
        'block': true,
        'block_scope': 'chat',
        'conversation_id': 55,
        'message_ids': [101, 102],
      });
    });

    test(
      'messages-only blocks are listed and unblocked with scope=chat',
      () async {
        kit.adapter
          ..reply(
            'GET',
            '/safety/blocked',
            200,
            blockedPageJson([blockedJson(8, 'Kiran', scope: 'chat')]),
          )
          ..reply('DELETE', '/safety/blocked/8', 200, {'active': false});
        final page = await safety.repository.blockedMembers(
          page: 1,
          perPage: 20,
        );
        final member = page.items.single;
        expect(member.scope, BlockScope.chat);
        expect(member.isChatOnly, isTrue);
        expect(member.key, '8:chat');
        await safety.repository.unblock(member.id, member.scope);
        expect(
          kit.adapter.sent('DELETE', '/safety/blocked/8').single.uri.query,
          'scope=chat',
        );
      },
    );
  });

  group('CloseAccount', () {
    test(
      'closing the account tells the session owner with the confirmation',
      () async {
        final handler = RecordingAccountClosedHandler();
        final closing = SafetyKit(kit, onClosed: handler);
        kit.adapter.reply('POST', '/account/deletion', 200, {
          'message': 'Your account has been closed.',
        });
        final message = await closing.closeAccount();
        expect(message, 'Your account has been closed.');
        expect(handler.notices, ['Your account has been closed.']);
        expect(kit.tokens.token, isNull);
      },
    );

    test('a session end pushed during the closure is not reported', () async {
      final signals = <SessionSignal>[];
      final subscription = kit.api.sessionSignals.listen(signals.add);
      addTearDown(subscription.cancel);
      kit.adapter.on('POST', '/account/deletion', (_) {
        unawaited(kit.api.expireSession(code: 'account_inactive'));
        return FakeResponse.json(200, {'message': 'Closed.'});
      });
      expect(await safety.repository.closeAccount(), 'Closed.');
      await Future<void>.delayed(Duration.zero);
      expect(signals, isEmpty);
      expect(kit.tokens.token, isNull);
    });

    test('a 401 on the closure is reported once the call ends', () async {
      final signals = <SessionSignal>[];
      final subscription = kit.api.sessionSignals.listen(signals.add);
      addTearDown(subscription.cancel);
      kit.adapter.reply('POST', '/account/deletion', 401, {
        'message': 'Unauthenticated.',
      });
      await expectLater(
        safety.repository.closeAccount(),
        throwsA(isA<Failure>()),
      );
      await Future<void>.delayed(Duration.zero);
      // The held session end is handed back exactly once.
      expect(signals, [
        const SessionExpired(serverMessage: 'Unauthenticated.'),
      ]);
    });

    test('a push during a refused closure is reported afterwards', () async {
      final signals = <SessionSignal>[];
      final subscription = kit.api.sessionSignals.listen(signals.add);
      addTearDown(subscription.cancel);
      kit.adapter.on('POST', '/account/deletion', (_) {
        unawaited(kit.api.expireSession(code: 'account_inactive'));
        return FakeResponse.json(422, {
          'message': 'The given data was invalid.',
          'errors': {
            'account': ['Finish your call before closing your account.'],
          },
        });
      });
      await expectLater(
        safety.repository.closeAccount(),
        throwsA(isA<Failure>()),
      );
      await Future<void>.delayed(Duration.zero);
      expect(signals, [const SessionExpired(code: 'account_inactive')]);
    });

    test('a session end after the closure call still reports', () async {
      final signals = <SessionSignal>[];
      final subscription = kit.api.sessionSignals.listen(signals.add);
      addTearDown(subscription.cancel);
      kit.adapter.reply('POST', '/account/deletion', 422, {
        'errors': {
          'account': ['No.'],
        },
      });
      await expectLater(
        safety.repository.closeAccount(),
        throwsA(isA<Failure>()),
      );
      await kit.api.expireSession(code: 'account_inactive');
      await Future<void>.delayed(Duration.zero);
      expect(signals, [const SessionExpired(code: 'account_inactive')]);
    });

    test('a failing session owner does not undo the closure', () async {
      final handler = RecordingAccountClosedHandler()..fail = true;
      final closing = SafetyKit(kit, onClosed: handler);
      kit.adapter.reply('POST', '/account/deletion', 200, {'message': 'Done.'});
      expect(await closing.closeAccount(), 'Done.');
      expect(kit.tokens.token, isNull);
    });

    test('a refusal never tells the session owner', () async {
      final handler = RecordingAccountClosedHandler();
      final closing = SafetyKit(kit, onClosed: handler);
      kit.adapter.reply('POST', '/account/deletion', 403, {});
      await expectLater(closing.closeAccount(), throwsA(isA<Failure>()));
      expect(handler.notices, isEmpty);
    });
  });

  group('inactive account', () {
    test(
      'a 401 "not active" drops the token and reports the message',
      () async {
        final signals = <SessionSignal>[];
        final subscription = kit.api.sessionSignals.listen(signals.add);
        addTearDown(subscription.cancel);
        kit.adapter.reply('GET', '/safety/blocked', 401, {
          'message': 'Your account is not active.',
        });
        final bloc = safety.blockedBloc();
        addTearDown(bloc.close);
        bloc.add(const BlockedStarted());
        final failure = await bloc.stream
            .firstWhere((state) => state is BlockedFailure)
            .then((state) => (state as BlockedFailure).failure);
        expect(failure.kind, FailureKind.unauthenticated);
        expect(kit.tokens.token, isNull);
        await Future<void>.delayed(Duration.zero);
        expect(signals, [
          const SessionExpired(serverMessage: 'Your account is not active.'),
        ]);
      },
    );
  });

  group('BlockedBloc', () {
    Future<BlockedLoaded> loaded(Stream<BlockedState> stream) async =>
        await stream.firstWhere((state) => state is BlockedLoaded)
            as BlockedLoaded;

    test('loads the first page, then continues from the right page', () async {
      kit.adapter.on('GET', '/safety/blocked', (request) {
        final page = request.uri.queryParameters['page'];
        return page == '1'
            ? FakeResponse.json(
                200,
                blockedPageJson(blockedRange(1, 20), last: 2, total: 25),
              )
            : FakeResponse.json(
                200,
                blockedPageJson(
                  blockedRange(21, 25),
                  page: 2,
                  last: 2,
                  total: 25,
                ),
              );
      });
      final bloc = safety.blockedBloc();
      addTearDown(bloc.close);
      bloc.add(const BlockedStarted());
      var state = await loaded(bloc.stream);
      expect(state.items, hasLength(20));
      expect(state.hasMore, isTrue);
      bloc.add(const BlockedLoadMoreRequested());
      state =
          await bloc.stream.firstWhere(
                (s) => s is BlockedLoaded && !s.loadingMore,
              )
              as BlockedLoaded;
      expect(state.items, hasLength(25));
      expect(state.hasMore, isFalse);
      expect(
        kit.adapter
            .sent('GET', '/safety/blocked')
            .map((r) => r.uri.queryParameters['page']),
        ['1', '2'],
      );
    });

    test('unblocking before loading more does not skip a member', () async {
      // 25 blocked members. Once the first 20 are loaded and #1 is unblocked,
      // the server's list is #2..#25 and its page 2 starts at #22, so asking
      // for "page 2" would skip #21. The bloc asks for page 1 instead and
      // keeps only the members it does not hold yet.
      var unblocked = false;
      kit.adapter
        ..on('DELETE', '/safety/blocked/1', (_) {
          unblocked = true;
          return FakeResponse.json(200, {'active': false});
        })
        ..on('GET', '/safety/blocked', (request) {
          final page = int.parse(request.uri.queryParameters['page'] ?? '1');
          final ids = [for (var id = unblocked ? 2 : 1; id <= 25; id++) id];
          final slice = ids.skip((page - 1) * 20).take(20);
          return FakeResponse.json(
            200,
            blockedPageJson(
              [for (final id in slice) blockedJson(id, 'Member $id')],
              page: page,
              last: 2,
              total: ids.length,
            ),
          );
        });
      final bloc = safety.blockedBloc();
      addTearDown(bloc.close);
      bloc.add(const BlockedStarted());
      final first = (await loaded(bloc.stream)).items.first;
      bloc.add(BlockedUnblockRequested(first));
      var state =
          await bloc.stream.firstWhere((s) => s is BlockedMemberUnblocked)
              as BlockedLoaded;
      expect(state.items, hasLength(19));
      bloc.add(const BlockedLoadMoreRequested());
      state =
          await bloc.stream.firstWhere(
                (s) => s is BlockedLoaded && !s.loadingMore,
              )
              as BlockedLoaded;
      expect(state.items.map((m) => m.id), [
        for (var id = 2; id <= 21; id++) id,
      ]);
      bloc.add(const BlockedLoadMoreRequested());
      state =
          await bloc.stream.firstWhere(
                (s) => s is BlockedLoaded && !s.loadingMore,
              )
              as BlockedLoaded;
      expect(state.items, hasLength(24));
      expect(state.hasMore, isFalse);
    });

    test('unblocking removes the member and reports it once', () async {
      // Lists in other modules (discovery) refresh from the server's realtime
      // update; the bloc only touches its own list.
      kit.adapter
        ..reply(
          'GET',
          '/safety/blocked',
          200,
          blockedPageJson([blockedJson(7, 'Mira')]),
        )
        ..reply('DELETE', '/safety/blocked/7', 200, {'active': false});
      final bloc = safety.blockedBloc();
      addTearDown(bloc.close);
      bloc.add(const BlockedStarted());
      final member = (await loaded(bloc.stream)).items.single;
      bloc.add(BlockedUnblockRequested(member));
      final state =
          await bloc.stream.firstWhere((s) => s is BlockedMemberUnblocked)
              as BlockedMemberUnblocked;
      expect(state.member, member);
      expect(state.items, isEmpty);
      expect(state.total, 0);
      expect(kit.adapter.requests.map((r) => '${r.method} ${r.path}'), [
        'GET /safety/blocked',
        'DELETE /safety/blocked/7',
      ]);
    });

    test('a failed unblock keeps the member and reports the failure', () async {
      kit.adapter
        ..reply(
          'GET',
          '/safety/blocked',
          200,
          blockedPageJson([blockedJson(7, 'Mira')]),
        )
        ..reply('DELETE', '/safety/blocked/7', 503, {});
      final bloc = safety.blockedBloc();
      addTearDown(bloc.close);
      bloc.add(const BlockedStarted());
      final member = (await loaded(bloc.stream)).items.single;
      bloc.add(BlockedUnblockRequested(member));
      final state =
          await bloc.stream.firstWhere((s) => s is BlockedUnblockFailed)
              as BlockedUnblockFailed;
      expect(
        english.failureMessage(state.failure),
        'This feature is temporarily unavailable.',
      );
      expect(state.items, hasLength(1));
      expect(state.unblocking, isEmpty);
    });

    test('a realtime safety update reloads the list', () async {
      var calls = 0;
      kit.adapter.on('GET', '/safety/blocked', (_) {
        calls++;
        return FakeResponse.json(
          200,
          blockedPageJson([
            if (calls == 1) blockedJson(7, 'Mira'),
            blockedJson(8, 'Kiran', scope: 'chat'),
          ]),
        );
      });
      final bloc = safety.blockedBloc();
      addTearDown(bloc.close);
      bloc.add(const BlockedStarted());
      expect((await loaded(bloc.stream)).items, hasLength(2));
      kit.pushUpdate(['wallet']);
      kit.pushUpdate(['safety']);
      final state =
          await bloc.stream.firstWhere(
                (s) => s is BlockedLoaded && s.items.length == 1,
              )
              as BlockedLoaded;
      expect(state.items.single.isChatOnly, isTrue);
      expect(calls, 2);
    });

    test('a failed background refresh keeps the list', () async {
      var calls = 0;
      kit.adapter.on('GET', '/safety/blocked', (_) {
        calls++;
        return calls == 1
            ? FakeResponse.json(200, blockedPageJson([blockedJson(7, 'Mira')]))
            : FakeResponse.json(500, {});
      });
      final bloc = safety.blockedBloc();
      addTearDown(bloc.close);
      bloc.add(const BlockedStarted());
      await loaded(bloc.stream);
      final done = Completer<void>();
      bloc.add(BlockedRefreshRequested(done: done));
      await done.future;
      expect(bloc.state, isA<BlockedLoaded>());
      expect((bloc.state as BlockedLoaded).items, hasLength(1));
    });
  });
}
