import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/network/customer_api.dart';
import 'package:luvzy_app/features/auth/presentation/screens/auth_screens.dart';
import 'package:luvzy_app/features/discovery/data/discovery_models.dart';
import 'package:luvzy_app/features/discovery/presentation/screens/discovery_screens.dart';
import 'package:luvzy_app/features/discovery/presentation/state/discovery_providers.dart';
import 'package:luvzy_app/features/profile/presentation/screens/profile_screens.dart';
import 'package:luvzy_app/features/profile/presentation/state/demo_controller.dart';
import 'package:luvzy_app/features/safety/data/safety_repository.dart';
import 'package:luvzy_app/features/safety/presentation/state/safety_providers.dart';
import 'package:luvzy_app/features/session/session_controller.dart';
import 'package:luvzy_app/features/settings/presentation/screens/settings_screens.dart';

import 'support/fakes.dart';
import 'support/harness.dart';

Map<String, Object?> _blocked(int id, String name, {int? age = 27}) => {
  'id': id,
  'name': name,
  'age': age,
  'photo': null,
  'blocked_at': '2026-11-19T06:30:00.000000Z',
};

Map<String, Object?> _blockedPage(
  List<Map<String, Object?>> items, {
  int page = 1,
  int last = 1,
  int? total,
}) => {
  'data': items,
  'meta': {
    'current_page': page,
    'last_page': last,
    'per_page': 20,
    'total': total ?? items.length,
  },
};

List<Map<String, Object?>> _blockedRange(int from, int to) => [
  for (var id = from; id <= to; id++) _blocked(id, 'Member $id'),
];

class _NoticeSession extends SessionController {
  @override
  SessionState build() => const SessionState(
    SessionStatus.unauthenticated,
    null,
    'Your account is not active.',
  );
}

void main() {
  group('SafetyRepository', () {
    test('blocked sends paging and reads members and meta', () async {
      final transport = FakeTransport()
        ..reply(
          'GET',
          '/safety/blocked',
          200,
          _blockedPage(
            [
              {
                ..._blocked(42, 'Asha'),
                'photo': 'http://localhost/api/v1/home/profiles/42/photo',
              },
              _blocked(43, 'Ravi', age: null),
            ],
            total: 45,
            last: 3,
          ),
        );
      final page = await SafetyRepository(
        testApi(transport),
      ).blocked(page: 2, perPage: 20);
      final uri = transport.requests.single.uri;
      expect(uri.queryParameters, {'page': '2', 'per_page': '20'});
      expect(
        transport.requests.single.headers['authorization'],
        'Bearer test-token',
      );
      expect(page.items.map((m) => m.title), ['Asha, 27', 'Ravi']);
      expect(
        page.items.first.photo,
        'https://api.test/api/v1/home/profiles/42/photo',
      );
      expect(page.items.first.blockedAt, isNotNull);
      expect(page.currentPage, 1);
      expect(page.lastPage, 3);
      expect(page.total, 45);
    });

    test('unblock uses DELETE /safety/blocked/{id}', () async {
      final transport = FakeTransport()
        ..reply('DELETE', '/safety/blocked/42', 200, {'active': false});
      await SafetyRepository(testApi(transport)).unblock(42);
      expect(transport.sent('DELETE', '/safety/blocked/42'), hasLength(1));
    });

    test('a new report (201) sends category, details and block', () async {
      final transport = FakeTransport()
        ..reply('POST', '/safety/reports', 201, {
          'data': {'id': 17, 'status': 'open'},
          'duplicate': false,
          'blocked': true,
        });
      final result = await SafetyRepository(testApi(transport)).report(
        userId: 42,
        category: 'harassment',
        details: '  Rude messages  ',
        block: true,
      );
      expect(transport.bodyOf(transport.requests.single), {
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
      final transport = FakeTransport()
        ..reply('POST', '/safety/reports', 201, {
          'data': {'id': 1},
          'duplicate': false,
          'blocked': false,
        });
      await SafetyRepository(
        testApi(transport),
      ).report(userId: 5, category: 'spam', details: '   ');
      expect(transport.bodyOf(transport.requests.single), {
        'user_id': 5,
        'category': 'spam',
      });
    });

    test('a repeated report (200) is flagged as a duplicate', () async {
      final transport = FakeTransport()
        ..reply('POST', '/safety/reports', 200, {
          'data': {'id': 17, 'status': 'open'},
          'duplicate': true,
          'blocked': false,
        });
      final result = await SafetyRepository(
        testApi(transport),
      ).report(userId: 42, category: 'harassment');
      expect(result.duplicate, isTrue);
      expect(result.id, 17);
    });

    test('a refused report (422) carries the field message', () async {
      final transport = FakeTransport()
        ..reply('POST', '/safety/reports', 422, {
          'message': 'The given data was invalid.',
          'errors': {
            'user_id': ['You cannot report yourself.'],
          },
        });
      await expectLater(
        SafetyRepository(
          testApi(transport),
        ).report(userId: 1, category: 'spam'),
        throwsA(
          isA<CustomerApiException>()
              .having((e) => e.statusCode, 'status', 422)
              .having(
                (e) => safetyErrorMessage(e),
                'message',
                'You cannot report yourself.',
              ),
        ),
      );
    });

    test('closing the account sends DELETE and drops the token', () async {
      final tokens = MemoryTokenStore('abc');
      final transport = FakeTransport()
        ..reply('POST', '/account/deletion', 200, {
          'message': 'Your account has been closed.',
          'data': {'closed_at': '2026-11-19T06:30:00.000000Z'},
        });
      final message = await SafetyRepository(
        testApi(transport, tokens: tokens),
      ).closeAccount(reason: ' Moving on ');
      expect(transport.bodyOf(transport.requests.single), {
        'confirmation': 'DELETE',
        'reason': 'Moving on',
      });
      expect(message, 'Your account has been closed.');
      expect(tokens.token, isNull);
    });

    test('closing without a reason omits it', () async {
      final transport = FakeTransport()
        ..reply('POST', '/account/deletion', 200, {'message': 'Closed.'});
      await SafetyRepository(testApi(transport)).closeAccount();
      expect(transport.bodyOf(transport.requests.single), {
        'confirmation': 'DELETE',
      });
    });

    test('a refusal (422 errors.account) keeps the session', () async {
      final tokens = MemoryTokenStore('abc');
      final transport = FakeTransport()
        ..reply('POST', '/account/deletion', 422, {
          'message': 'The given data was invalid.',
          'errors': {
            'account': ['Finish your call before closing your account.'],
          },
        });
      await expectLater(
        SafetyRepository(testApi(transport, tokens: tokens)).closeAccount(),
        throwsA(
          isA<CustomerApiException>().having(
            safetyErrorMessage,
            'message',
            'Finish your call before closing your account.',
          ),
        ),
      );
      expect(tokens.token, 'abc');
    });
  });

  group('BlockedMembersController', () {
    test('loads the first page, then continues from the right page', () async {
      final transport = FakeTransport()
        ..on('GET', '/safety/blocked', (request) {
          final page = request.uri.queryParameters['page'];
          return page == '1'
              ? jsonResponse(
                  200,
                  _blockedPage(_blockedRange(1, 20), last: 2, total: 25),
                )
              : jsonResponse(
                  200,
                  _blockedPage(
                    _blockedRange(21, 25),
                    page: 2,
                    last: 2,
                    total: 25,
                  ),
                );
        });
      final container = testContainer(transport);
      addTearDown(container.dispose);
      container.listen(blockedMembersProvider, (_, __) {});
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      var state = container.read(blockedMembersProvider);
      expect(state.items, hasLength(20));
      expect(state.hasMore, isTrue);
      await container.read(blockedMembersProvider.notifier).loadMore();
      state = container.read(blockedMembersProvider);
      expect(state.items, hasLength(25));
      expect(state.hasMore, isFalse);
      expect(
        transport
            .sent('GET', '/safety/blocked')
            .map((r) => r.uri.queryParameters['page']),
        ['1', '2'],
      );
    });

    test('unblocking before loading more does not skip a member', () async {
      // 25 blocked members. Once the first 20 are loaded and #1 is unblocked,
      // the server's list is #2..#25 and its page 2 starts at #22, so asking
      // for "page 2" would skip #21. The controller asks for page 1 instead
      // and keeps only the members it does not hold yet.
      var unblocked = false;
      final transport = FakeTransport()
        ..reply('DELETE', '/safety/blocked/1', 200, {'active': false})
        ..on('GET', '/safety/blocked', (request) {
          final page = int.parse(request.uri.queryParameters['page'] ?? '1');
          final ids = [for (var id = unblocked ? 2 : 1; id <= 25; id++) id];
          final slice = ids.skip((page - 1) * 20).take(20);
          return jsonResponse(
            200,
            _blockedPage(
              [for (final id in slice) _blocked(id, 'Member $id')],
              page: page,
              last: 2,
              total: ids.length,
            ),
          );
        });
      final container = testContainer(transport);
      addTearDown(container.dispose);
      container.listen(blockedMembersProvider, (_, __) {});
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      final controller = container.read(blockedMembersProvider.notifier);
      final first = container.read(blockedMembersProvider).items.first;
      unblocked = true;
      expect(await controller.unblock(first), isNull);
      expect(container.read(blockedMembersProvider).items, hasLength(19));
      await controller.loadMore();
      final ids = container
          .read(blockedMembersProvider)
          .items
          .map((m) => m.id)
          .toList();
      expect(ids, [for (var id = 2; id <= 21; id++) id]);
      await controller.loadMore();
      expect(container.read(blockedMembersProvider).items, hasLength(24));
      expect(container.read(blockedMembersProvider).hasMore, isFalse);
    });

    test('unblocking reloads a discovery list that is on screen', () async {
      final transport = FakeTransport()
        ..reply(
          'GET',
          '/safety/blocked',
          200,
          _blockedPage([_blocked(7, 'Mira')]),
        )
        ..reply('DELETE', '/safety/blocked/7', 200, {'active': false})
        ..reply('GET', '/home/explore', 200, {'data': []});
      final container = testContainer(transport);
      addTearDown(container.dispose);
      container.listen(blockedMembersProvider, (_, __) {});
      container.listen(
        exploreControllerProvider(ExploreScope.explore),
        (_, __) {},
      );
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(transport.sent('GET', '/home/explore'), hasLength(1));
      final member = container.read(blockedMembersProvider).items.single;
      await container.read(blockedMembersProvider.notifier).unblock(member);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(transport.sent('GET', '/home/explore'), hasLength(2));
      // Lists nobody is showing are not fetched.
      expect(transport.sent('GET', '/home/active-profiles'), isEmpty);
    });

    test('a failed unblock keeps the member and reports the message', () async {
      final transport = FakeTransport()
        ..reply(
          'GET',
          '/safety/blocked',
          200,
          _blockedPage([_blocked(7, 'Mira')]),
        )
        ..reply('DELETE', '/safety/blocked/7', 503, {});
      final container = testContainer(transport);
      addTearDown(container.dispose);
      container.listen(blockedMembersProvider, (_, __) {});
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      final member = container.read(blockedMembersProvider).items.single;
      final error = await container
          .read(blockedMembersProvider.notifier)
          .unblock(member);
      expect(error, 'This feature is temporarily unavailable.');
      final state = container.read(blockedMembersProvider);
      expect(state.items, hasLength(1));
      expect(state.unblocking, isEmpty);
    });
  });

  group('inactive account', () {
    late FakeTransport transport;
    late MemoryTokenStore tokens;
    late ProviderContainer container;

    setUp(() {
      transport = FakeTransport();
      tokens = MemoryTokenStore('good');
      container = ProviderContainer(
        overrides: [
          customerApiProvider.overrideWithValue(
            testApi(transport, tokens: tokens),
          ),
          demoRepositoryProvider.overrideWithValue(MemoryDemoRepository()),
        ],
      );
      addTearDown(container.dispose);
    });

    SessionState state() => container.read(sessionControllerProvider);

    test(
      'a 401 "not active" signs out locally and keeps the message',
      () async {
        transport
          ..reply('GET', '/app/auth/me', 200, {
            'user': {'id': 1, 'name': 'Ravi', 'profile_type': 'boy'},
          })
          ..reply('GET', '/wallet', 401, {
            'message': 'Your account is not active.',
          });
        await container.read(sessionControllerProvider.notifier).bootstrap();
        expect(state().isAuthenticated, isTrue);
        await expectLater(
          container.read(customerApiProvider).get('/wallet'),
          throwsA(isA<CustomerApiException>()),
        );
        await Future<void>.delayed(Duration.zero);
        expect(state().status, SessionStatus.unauthenticated);
        expect(state().notice, 'Your account is not active.');
        expect(tokens.token, isNull);
      },
    );

    test('startup with a closed account shows the same message', () async {
      transport.reply('GET', '/app/auth/me', 401, {
        'message': 'Your account is not active.',
      });
      await container.read(sessionControllerProvider.notifier).bootstrap();
      await Future<void>.delayed(Duration.zero);
      expect(state().status, SessionStatus.unauthenticated);
      expect(state().notice, 'Your account is not active.');
    });

    test('a plain expired token signs out without a notice', () async {
      transport.reply('GET', '/app/auth/me', 401, {
        'message': 'Unauthenticated.',
      });
      await container.read(sessionControllerProvider.notifier).bootstrap();
      await Future<void>.delayed(Duration.zero);
      expect(state().status, SessionStatus.unauthenticated);
      expect(state().notice, isNull);
    });

    test('the notice is cleared once shown and by the next sign-in', () async {
      transport.reply('GET', '/app/auth/me', 401, {
        'message': 'Your account is not active.',
      });
      final session = container.read(sessionControllerProvider.notifier);
      await session.bootstrap();
      session.clearNotice();
      expect(state().notice, isNull);
      expect(state().status, SessionStatus.unauthenticated);
      session.markAuthenticated({'id': 2, 'name': 'Meera'});
      expect(state().isAuthenticated, isTrue);
      expect(state().notice, isNull);
    });

    test('closing the account signs out with the confirmation', () async {
      await container
          .read(sessionControllerProvider.notifier)
          .markAccountClosed('Your account has been closed.');
      expect(state().status, SessionStatus.unauthenticated);
      expect(state().notice, 'Your account has been closed.');
    });
  });

  group('screens', () {
    testWidgets('safety center lists blocked members and unblocks one', (
      tester,
    ) async {
      ignoreTestFontOverflow();
      final transport = FakeTransport()
        ..reply(
          'GET',
          '/safety/blocked',
          200,
          _blockedPage([_blocked(42, 'Asha'), _blocked(43, 'Ravi', age: null)]),
        )
        ..reply('DELETE', '/safety/blocked/42', 200, {'active': false})
        ..reply('GET', '/home/explore', 200, {'data': []})
        ..reply('GET', '/home/active-profiles', 200, {'data': []});
      await pumpScreen(tester, const SafetyScreen(), transport);
      expect(find.text('Asha, 27 · blocked'), findsOneWidget);
      expect(find.text('Ravi · blocked'), findsOneWidget);
      expect(find.text('No blocked profiles'), findsNothing);
      expect(find.textContaining('Fictional'), findsNothing);
      expect(find.textContaining('simulated'), findsNothing);
      expect(find.textContaining('locally'), findsNothing);

      await tester.ensureVisible(find.text('Unblock').first);
      await tester.tap(find.text('Unblock').first);
      await tester.pumpAndSettle();
      expect(transport.sent('DELETE', '/safety/blocked/42'), hasLength(1));
      expect(find.text('Asha, 27 · blocked'), findsNothing);
      expect(find.text('Ravi · blocked'), findsOneWidget);
      expect(find.text('Asha unblocked.'), findsOneWidget);
    });

    testWidgets('safety center shows the empty state', (tester) async {
      final transport = FakeTransport()
        ..reply('GET', '/safety/blocked', 200, _blockedPage([]));
      await pumpScreen(tester, const SafetyScreen(), transport);
      await tester.ensureVisible(find.text('No blocked profiles'));
      expect(find.text('No blocked profiles'), findsOneWidget);
      expect(
        find.text('Profiles you block are hidden from your discovery.'),
        findsOneWidget,
      );
    });

    testWidgets('safety center shows the error state and retries', (
      tester,
    ) async {
      ignoreTestFontOverflow();
      var attempts = 0;
      final transport = FakeTransport()
        ..on('GET', '/safety/blocked', (_) {
          attempts++;
          return attempts == 1
              ? jsonResponse(500, {'message': 'Boom.'})
              : jsonResponse(200, _blockedPage([_blocked(42, 'Asha')]));
        });
      await pumpScreen(tester, const SafetyScreen(), transport);
      await tester.ensureVisible(find.text('Retry'));
      expect(find.text('Blocked profiles unavailable'), findsOneWidget);
      expect(find.text('Boom.'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Asha, 27 · blocked'), findsOneWidget);
      expect(find.text('Blocked profiles unavailable'), findsNothing);
    });

    testWidgets('safety center pages with Load more', (tester) async {
      ignoreTestFontOverflow();
      final transport = FakeTransport()
        ..on('GET', '/safety/blocked', (request) {
          return request.uri.queryParameters['page'] == '2'
              ? jsonResponse(
                  200,
                  _blockedPage(
                    [_blocked(99, 'Last one')],
                    page: 2,
                    last: 2,
                    total: 21,
                  ),
                )
              : jsonResponse(
                  200,
                  _blockedPage(_blockedRange(1, 20), last: 2, total: 21),
                );
        });
      await pumpScreen(tester, const SafetyScreen(), transport);
      await tester.ensureVisible(find.text('Load more'));
      await tester.tap(find.text('Load more'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Last one, 27 · blocked'));
      expect(find.text('Last one, 27 · blocked'), findsOneWidget);
      expect(find.text('Load more'), findsNothing);
    });

    testWidgets('profile detail reports a member with category and block', (
      tester,
    ) async {
      ignoreTestFontOverflow();
      final transport = FakeTransport()
        ..reply('GET', '/home/profiles/7', 200, {
          'data': member(7, 'Mira'),
          'liked': false,
          'interest_sent': false,
        })
        ..reply('POST', '/safety/reports', 201, {
          'data': {'id': 17, 'status': 'open'},
          'duplicate': false,
          'blocked': true,
        })
        ..reply('GET', '/home/explore', 200, {'data': []})
        ..reply('GET', '/home/active-profiles', 200, {'data': []});
      await pumpScreen(
        tester,
        ProfileDetailScreen(
          personId: 7,
          seed: MemberProfile.fromJson(member(7, 'Mira')),
        ),
        transport,
        otherRoutes: {'/explore': const Text('explore page')},
      );
      await tester.ensureVisible(find.text('Report or block this profile'));
      await tester.tap(find.text('Report or block this profile'));
      await tester.pumpAndSettle();
      expect(find.text('Tell the LUVZY team about a problem'), findsOneWidget);
      expect(find.textContaining('demo'), findsNothing);
      await tester.tap(find.text('Report this profile'));
      await tester.pumpAndSettle();
      expect(find.text('Send report'), findsOneWidget);
      // Nothing can be sent before a category is chosen.
      await tester.tap(find.text('Send report'));
      await tester.pumpAndSettle();
      expect(transport.sent('POST', '/safety/reports'), isEmpty);

      await tester.tap(find.text('Harassment'));
      await tester.pump();
      await tester.enterText(
        find.widgetWithText(TextField, 'Details (optional)'),
        'Rude messages',
      );
      await tester.tap(find.text('Also block Mira'));
      await tester.pump();
      await tester.tap(find.text('Send report'));
      await tester.pumpAndSettle();

      expect(
        transport.bodyOf(transport.sent('POST', '/safety/reports').single),
        {
          'user_id': 7,
          'category': 'harassment',
          'details': 'Rude messages',
          'block': true,
        },
      );
      expect(
        find.text(
          'Report sent. Thank you for helping keep LUVZY safe. Mira was blocked.',
        ),
        findsOneWidget,
      );
      // A blocked member's page is left.
      expect(find.text('explore page'), findsOneWidget);
    });

    testWidgets('a repeated report says it was already reported', (
      tester,
    ) async {
      ignoreTestFontOverflow();
      final transport = FakeTransport()
        ..reply('GET', '/home/profiles/7', 200, {
          'data': member(7, 'Mira'),
          'liked': false,
          'interest_sent': false,
        })
        ..reply('POST', '/safety/reports', 200, {
          'data': {'id': 17, 'status': 'open'},
          'duplicate': true,
          'blocked': false,
        });
      await pumpScreen(
        tester,
        ProfileDetailScreen(
          personId: 7,
          seed: MemberProfile.fromJson(member(7, 'Mira')),
        ),
        transport,
      );
      await tester.ensureVisible(find.text('Report or block this profile'));
      await tester.tap(find.text('Report or block this profile'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Report this profile'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Spam'));
      await tester.pump();
      await tester.tap(find.text('Send report'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'You already reported this profile. Our team is reviewing it.',
        ),
        findsOneWidget,
      );
      // Not blocked, so the member stays on the profile.
      expect(find.text('Mira, 26'), findsOneWidget);
    });

    testWidgets('a refused report shows the server message', (tester) async {
      ignoreTestFontOverflow();
      final transport = FakeTransport()
        ..reply('GET', '/home/profiles/7', 200, {
          'data': member(7, 'Mira'),
          'liked': false,
          'interest_sent': false,
        })
        ..reply('POST', '/safety/reports', 429, {
          'message': 'Too many attempts. Please wait a moment and try again.',
        });
      await pumpScreen(
        tester,
        ProfileDetailScreen(
          personId: 7,
          seed: MemberProfile.fromJson(member(7, 'Mira')),
        ),
        transport,
      );
      await tester.ensureVisible(find.text('Report or block this profile'));
      await tester.tap(find.text('Report or block this profile'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Report this profile'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Something else'));
      await tester.pump();
      await tester.tap(find.text('Send report'));
      await tester.pumpAndSettle();
      expect(
        find.text('Too many attempts. Please wait a moment and try again.'),
        findsOneWidget,
      );
    });

    group('delete account', () {
      FakeTransport profileTransport() => FakeTransport()
        ..reply('GET', '/app/auth/me', 200, {
          'user': {
            'id': 1,
            'name': 'Asha Rao',
            'profile_type': 'girl',
            'date_of_birth': '1998-04-02',
            'city': 'Mumbai',
          },
        })
        ..reply('GET', '/home', 200, {
          'profile': {'id': 1, 'name': 'Asha Rao'},
        })
        ..reply('GET', '/home/profile/photo/status', 200, {'status': 'none'});

      Future<void> openDialog(WidgetTester tester) async {
        await tester.ensureVisible(find.text('Delete account'));
        await tester.tap(find.text('Delete account'));
        await tester.pumpAndSettle();
      }

      Finder confirm() => find.widgetWithText(FilledButton, 'Delete account');

      testWidgets('needs DELETE typed, then closes the account', (
        tester,
      ) async {
        ignoreTestFontOverflow();
        final transport = profileTransport()
          ..reply('POST', '/account/deletion', 200, {
            'message': 'Your account has been closed.',
            'data': {'closed_at': '2026-11-19T06:30:00.000000Z'},
          });
        final container = await pumpScreen(
          tester,
          const MyProfileScreen(),
          transport,
          otherRoutes: {'/welcome': const Text('welcome page')},
        );
        await openDialog(tester);
        expect(find.text('Delete your account?'), findsOneWidget);
        expect(tester.widget<FilledButton>(confirm()).onPressed, isNull);

        await tester.enterText(
          find.widgetWithText(TextField, 'Type DELETE to confirm'),
          'delete',
        );
        await tester.pump();
        expect(tester.widget<FilledButton>(confirm()).onPressed, isNull);

        await tester.enterText(
          find.widgetWithText(TextField, 'Type DELETE to confirm'),
          'DELETE',
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Reason (optional)'),
          'Moving on',
        );
        await tester.pump();
        await tester.tap(confirm());
        await tester.pumpAndSettle();

        expect(
          transport.bodyOf(transport.sent('POST', '/account/deletion').single),
          {'confirmation': 'DELETE', 'reason': 'Moving on'},
        );
        final session = container.read(sessionControllerProvider);
        expect(session.status, SessionStatus.unauthenticated);
        expect(session.notice, 'Your account has been closed.');
        expect(find.text('welcome page'), findsOneWidget);
      });

      testWidgets('shows the 422 message and stays signed in', (tester) async {
        ignoreTestFontOverflow();
        final transport = profileTransport()
          ..reply('POST', '/account/deletion', 422, {
            'message': 'The given data was invalid.',
            'errors': {
              'account': ['Finish your call before closing your account.'],
            },
          });
        final container = await pumpScreen(
          tester,
          const MyProfileScreen(),
          transport,
        );
        await openDialog(tester);
        await tester.enterText(
          find.widgetWithText(TextField, 'Type DELETE to confirm'),
          'DELETE',
        );
        await tester.pump();
        await tester.tap(confirm());
        await tester.pumpAndSettle();
        expect(
          find.text('Finish your call before closing your account.'),
          findsOneWidget,
        );
        expect(find.text('Delete your account?'), findsOneWidget);
        expect(tester.widget<FilledButton>(confirm()).onPressed, isNotNull);
        expect(
          container.read(sessionControllerProvider).isAuthenticated,
          isTrue,
        );
      });

      testWidgets('cancel leaves the account alone', (tester) async {
        ignoreTestFontOverflow();
        final transport = profileTransport();
        await pumpScreen(tester, const MyProfileScreen(), transport);
        await openDialog(tester);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(find.text('Delete your account?'), findsNothing);
        expect(transport.sent('POST', '/account/deletion'), isEmpty);
      });

      testWidgets('delete local data is device-only and keeps the account', (
        tester,
      ) async {
        ignoreTestFontOverflow();
        final transport = profileTransport();
        final container = await pumpScreen(
          tester,
          const MyProfileScreen(),
          transport,
          profileType: 'girl',
        );
        await tester.ensureVisible(find.text('Delete local data'));
        await tester.tap(find.text('Delete local data'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('LUVZY account is not changed'),
          findsOneWidget,
        );
        await tester.tap(find.text('Delete data'));
        await tester.pumpAndSettle();
        expect(find.text('Local data was deleted.'), findsOneWidget);
        expect(transport.sent('POST', '/account/deletion'), isEmpty);
        expect(
          container.read(sessionControllerProvider).isAuthenticated,
          isTrue,
        );
      });
    });

    testWidgets('the sign-in screen shows the notice once', (tester) async {
      ignoreTestFontOverflow();
      final transport = FakeTransport();
      final container = await pumpScreen(
        tester,
        const LoginScreen(),
        transport,
        overrides: [sessionControllerProvider.overrideWith(_NoticeSession.new)],
      );
      expect(find.text('Your account is not active.'), findsOneWidget);
      expect(container.read(sessionControllerProvider).notice, isNull);
    });

    testWidgets('help points to the real safety actions', (tester) async {
      await pumpScreen(tester, const HelpScreen(), FakeTransport());
      await tester.ensureVisible(find.text('Safety and your account'));
      expect(find.text('Safety and your account'), findsOneWidget);
      expect(find.textContaining('not connected yet'), findsNothing);
    });
  });
}
