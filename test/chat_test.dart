import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/features/chat/data/chat_repository.dart';
import 'package:luvzy_app/features/chat/presentation/screens/chat_screens.dart';
import 'package:luvzy_app/features/chat/presentation/state/chat_providers.dart';

import 'support/fakes.dart';
import 'support/harness.dart';

const _contactRule =
    'For your safety, sharing phone numbers, email addresses, links, or social media handles in chat is not allowed. Keep your conversation here.';

Map<String, Object?> _message(int id, String body, {bool mine = false}) => {
  'id': id,
  'sender_id': mine ? 1 : 9,
  'body': body,
  'mine': mine,
  'read_at': null,
  'created_at': '2026-11-19T10:0${id % 10}:00+00:00',
};

Map<String, Object?> _conversation({
  int id = 5,
  Object? remaining = 12,
  bool limitReached = false,
  bool unlimited = false,
  Map<String, Object?>? extension,
  int? readThrough,
  int unread = 0,
  Map<String, Object?>? latest,
}) => {
  'id': id,
  'participant': {
    'id': 9,
    'name': 'Ananya',
    'role': 'girl',
    'age': 24,
    'photo': null,
    'audio_call_enabled': true,
    'video_call_enabled': true,
    'audio_coins_per_minute': 20,
    'video_coins_per_minute': 40,
  },
  'latest_message': latest,
  'unread_count': unread,
  'updated_at': '2026-11-19T10:05:00+00:00',
  'read_through_id': readThrough,
  'read_through_at': null,
  'messaging': {
    'unlimited': unlimited,
    'remaining': remaining,
    'limit_reached': limitReached,
    'warning_threshold': 3,
    'extension': extension,
    'wallet_balance': 100,
  },
};

Map<String, Object?> _messages(
  List<Map<String, Object?>> items, {
  bool hasMore = false,
  int? before,
  int? after,
}) => {
  'data': items,
  'has_more': hasMore,
  'next_before_id': before,
  'next_after_id': after,
};

void main() {
  group('ChatRepository', () {
    test(
      'lists conversations with search and page, opens by participant',
      () async {
        final transport = FakeTransport()
          ..reply('GET', '/chat/conversations', 200, {
            'data': [_conversation(latest: _message(3, 'Hello'))],
            'current_page': 2,
            'last_page': 3,
            'total': 41,
          })
          ..reply('POST', '/chat/conversations', 200, {
            'data': _conversation(id: 8),
          });
        final repository = ChatRepository(testApi(transport));
        final page = await repository.conversations(search: ' ana ', page: 2);
        final query = transport.requests.first.uri.queryParameters;
        expect(query['search'], 'ana');
        expect(query['page'], '2');
        expect(page.hasMore, isTrue);
        expect(page.items.single.latestMessage?.body, 'Hello');
        expect(page.items.single.participant.videoRate, 40);

        final opened = await repository.open(9);
        expect(opened.id, 8);
        expect(
          transport.bodyOf(
            transport.sent('POST', '/chat/conversations').single,
          ),
          {'participant_id': 9},
        );
      },
    );

    test(
      'messages use before_id / after_id and send carries the key',
      () async {
        final transport = FakeTransport()
          ..reply('GET', '/chat/conversations/5/messages', 200, _messages([]))
          ..reply('POST', '/chat/conversations/5/messages', 201, {
            'data': _message(10, 'Hi', mine: true),
          })
          ..reply('PATCH', '/chat/conversations/5/read', 200, {
            'read_count': 2,
          });
        final repository = ChatRepository(testApi(transport));
        await repository.messages(5, beforeId: 40, limit: 30);
        await repository.messages(5, afterId: 44);
        final gets = transport
            .sent('GET', '/chat/conversations/5/messages')
            .toList();
        expect(gets[0].uri.queryParameters, {'before_id': '40', 'limit': '30'});
        expect(gets[1].uri.queryParameters['after_id'], '44');
        expect(gets[1].uri.queryParameters.containsKey('before_id'), isFalse);

        await repository.send(
          5,
          body: 'Hi',
          idempotencyKey: 'key-key-key-key-key',
        );
        expect(
          transport.bodyOf(
            transport.sent('POST', '/chat/conversations/5/messages').single,
          ),
          {'body': 'Hi', 'idempotency_key': 'key-key-key-key-key'},
        );
        expect(await repository.markRead(5, throughId: 10), 2);
      },
    );
  });

  group('ChatThreadController', () {
    late FakeTransport transport;
    var polls = 0;

    setUp(() {
      polls = 0;
      transport = FakeTransport()
        ..reply('GET', '/chat/conversations/5', 200, {
          'data': _conversation(readThrough: 2),
        })
        ..on('GET', '/chat/conversations/5/messages', (request) {
          if (request.uri.queryParameters.containsKey('after_id')) {
            polls++;
            return polls == 1
                ? jsonResponse(
                    200,
                    _messages([_message(4, 'New one')], after: 4),
                  )
                : jsonResponse(200, _messages([], after: 4));
          }
          if (request.uri.queryParameters.containsKey('before_id')) {
            return jsonResponse(200, _messages([_message(1, 'Oldest')]));
          }
          return jsonResponse(
            200,
            _messages(
              [_message(2, 'Mine', mine: true), _message(3, 'Theirs')],
              hasMore: true,
              before: 2,
            ),
          );
        })
        ..reply('PATCH', '/chat/conversations/5/read', 200, {'read_count': 1})
        ..reply('GET', '/wallet', 200, {
          'data': {
            'balance': 100,
            'payments': {'enabled': true},
          },
        });
    });

    Future<ChatThreadController> open(dynamic container) async {
      final sub = container.listen(chatThreadProvider(5), (_, __) {});
      addTearDown(sub.close);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      return container.read(chatThreadProvider(5).notifier);
    }

    test(
      'loads history, marks incoming read and pages older messages',
      () async {
        final container = testContainer(transport);
        addTearDown(container.dispose);
        final controller = await open(container);
        var state = container.read(chatThreadProvider(5));
        expect(state.messages.map((m) => m.id), [2, 3]);
        expect(state.hasOlder, isTrue);
        expect(state.conversation?.readThroughId, 2);
        expect(
          transport.bodyOf(
            transport.sent('PATCH', '/chat/conversations/5/read').single,
          ),
          {'through_id': 3},
        );
        await controller.loadOlder();
        state = container.read(chatThreadProvider(5));
        expect(state.messages.map((m) => m.id), [1, 2, 3]);
        expect(state.hasOlder, isFalse);
      },
    );

    test(
      'polls every 4 seconds only while active and appends new messages',
      () async {
        final container = testContainer(transport);
        addTearDown(container.dispose);
        final controller = await open(container);
        expect(
          container.read(chatPollIntervalProvider),
          const Duration(seconds: 4),
        );
        controller.setActive(true);
        await Future<void>.delayed(const Duration(milliseconds: 50));
        // Resuming catches up immediately.
        expect(polls, 1);
        expect(
          container.read(chatThreadProvider(5)).messages.map((m) => m.id),
          [2, 3, 4],
        );
        expect(
          transport
              .sent('GET', '/chat/conversations/5/messages')
              .last
              .uri
              .queryParameters['after_id'],
          '3',
        );
        controller.setActive(false);
        final before = transport.requests.length;
        await Future<void>.delayed(const Duration(milliseconds: 100));
        expect(transport.requests.length, before);
      },
    );

    test('keeps polling on the interval until paused', () async {
      final container = testContainer(
        transport,
        overrides: [
          chatPollIntervalProvider.overrideWithValue(
            const Duration(milliseconds: 30),
          ),
        ],
      );
      addTearDown(container.dispose);
      final controller = await open(container);
      controller.setActive(true);
      await Future<void>.delayed(const Duration(milliseconds: 220));
      expect(polls, greaterThanOrEqualTo(3));
      controller.setActive(false);
      final seen = polls;
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(polls, seen);
    });

    test(
      'a failed send keeps its key for the retry; a new draft gets a new one',
      () async {
        final container = testContainer(transport);
        addTearDown(container.dispose);
        final controller = await open(container);
        var attempts = 0;
        transport.on('POST', '/chat/conversations/5/messages', (request) {
          attempts++;
          if (attempts == 1) throw const SocketException('offline');
          return jsonResponse(201, {
            'data': _message(10, 'Hello there', mine: true),
          });
        });
        expect(await controller.send('Hello there'), SendOutcome.failed);
        expect(
          container.read(chatThreadProvider(5)).sendError,
          contains('Could not reach'),
        );
        expect(await controller.send('Hello there'), SendOutcome.sent);
        final keys = transport
            .sent('POST', '/chat/conversations/5/messages')
            .map((r) => transport.bodyOf(r)['idempotency_key'])
            .toList();
        expect(keys[0], keys[1]);
        expect(keys[0].toString().length, greaterThanOrEqualTo(16));
        expect(container.read(chatThreadProvider(5)).messages.last.id, 10);

        transport.reply('POST', '/chat/conversations/5/messages', 201, {
          'data': _message(11, 'Another', mine: true),
        });
        await controller.send('Another');
        final last = transport
            .sent('POST', '/chat/conversations/5/messages')
            .map((r) => transport.bodyOf(r)['idempotency_key'])
            .last;
        expect(last, isNot(keys[0]));
      },
    );

    test(
      'surfaces the contact-details rejection and keeps the draft',
      () async {
        final container = testContainer(transport);
        addTearDown(container.dispose);
        final controller = await open(container);
        transport.reply('POST', '/chat/conversations/5/messages', 422, {
          'message': _contactRule,
          'errors': {
            'body': [_contactRule],
          },
        });
        expect(await controller.send('call 9876543210'), SendOutcome.rejected);
        expect(container.read(chatThreadProvider(5)).sendError, _contactRule);
        expect(container.read(chatThreadProvider(5)).messages.length, 2);
        controller.clearSendError();
        expect(container.read(chatThreadProvider(5)).sendError, isNull);
      },
    );

    test('a sent message reloads the wallet for a limited sender', () async {
      transport.reply('GET', '/wallet', 200, {
        'data': {
          'balance': 90,
          'payments': {'enabled': true},
        },
      });
      final container = testContainer(transport);
      addTearDown(container.dispose);
      final controller = await open(container);
      transport.reply('POST', '/chat/conversations/5/messages', 201, {
        'data': _message(10, 'Hello there', mine: true),
      });
      final walletBefore = transport.sent('GET', '/wallet').length;
      expect(await controller.send('Hello there'), SendOutcome.sent);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(
        transport.sent('GET', '/wallet').length,
        greaterThan(walletBefore),
      );
    });

    test(
      'buying an extension updates the allowance and refreshes the wallet',
      () async {
        transport
          ..reply('GET', '/chat/conversations/5', 200, {
            'data': _conversation(
              remaining: 0,
              limitReached: true,
              extension: {
                'messages': 20,
                'coins': 60,
                'plan_name': 'Gold',
                'wallet_balance': 100,
              },
            ),
          })
          ..reply('GET', '/wallet', 200, {
            'data': {
              'balance': 40,
              'payments': {'enabled': true},
            },
          })
          ..reply('POST', '/chat/conversations/5/extensions', 200, {
            'message': 'Your message package is ready.',
            'data': _conversation(remaining: 20),
          });
        final container = testContainer(transport);
        addTearDown(container.dispose);
        final controller = await open(container);
        expect(
          container
              .read(chatThreadProvider(5))
              .conversation
              ?.messaging
              .limitReached,
          isTrue,
        );
        expect(await controller.buyExtension(), isTrue);
        expect(
          container
              .read(chatThreadProvider(5))
              .conversation
              ?.messaging
              .remaining,
          20,
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(transport.sent('GET', '/wallet'), isNotEmpty);
        expect(
          transport
              .bodyOf(
                transport
                    .sent('POST', '/chat/conversations/5/extensions')
                    .single,
              )['idempotency_key']
              .toString()
              .length,
          greaterThanOrEqualTo(16),
        );
      },
    );

    test(
      'an insufficient-coins answer is flagged for the top-up prompt',
      () async {
        transport.reply('POST', '/chat/conversations/5/extensions', 422, {
          'message': 'Not enough coins. You need 60 coins and have 10.',
          'errors': {
            'coins': ['Not enough coins. You need 60 coins and have 10.'],
          },
        });
        final container = testContainer(transport);
        addTearDown(container.dispose);
        final controller = await open(container);
        expect(await controller.buyExtension(), isFalse);
        final state = container.read(chatThreadProvider(5));
        expect(state.walletShortfall, isTrue);
        expect(state.sendError, contains('Not enough coins'));
      },
    );
  });

  group('screens', () {
    testWidgets('conversation list renders server data, search and unread', (
      tester,
    ) async {
      final transport = FakeTransport()
        ..reply('GET', '/chat/conversations', 200, {
          'data': [
            _conversation(unread: 2, latest: _message(3, 'See you soon')),
          ],
          'current_page': 1,
          'last_page': 2,
          'total': 21,
        });
      await pumpScreen(tester, const ChatsScreen(), transport);
      expect(find.text('Ananya'), findsOneWidget);
      expect(find.text('See you soon'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('Load more'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'ana');
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pumpAndSettle();
      expect(
        transport
            .sent('GET', '/chat/conversations')
            .any((r) => r.uri.queryParameters['search'] == 'ana'),
        isTrue,
      );
    });

    testWidgets('conversation list shows the empty state', (tester) async {
      final transport = FakeTransport()
        ..reply('GET', '/chat/conversations', 200, {
          'data': [],
          'current_page': 1,
          'last_page': 1,
          'total': 0,
        });
      await pumpScreen(tester, const ChatsScreen(), transport);
      expect(find.text('No conversations yet'), findsOneWidget);
    });

    testWidgets('conversation list shows the error state', (tester) async {
      final failing = FakeTransport()
        ..reply('GET', '/chat/conversations', 503, {'message': 'Down.'});
      await pumpScreen(tester, const ChatsScreen(), failing);
      expect(find.text('Messages unavailable'), findsOneWidget);
      expect(find.text('Down.'), findsOneWidget);
    });

    testWidgets(
      'thread shows messages, read receipts and the low-message warning',
      (tester) async {
        final transport = FakeTransport()
          ..reply('GET', '/chat/conversations/5', 200, {
            'data': _conversation(remaining: 2, readThrough: 2),
          })
          ..reply(
            'GET',
            '/chat/conversations/5/messages',
            200,
            _messages([_message(2, 'Mine', mine: true), _message(3, 'Theirs')]),
          )
          ..reply('PATCH', '/chat/conversations/5/read', 200, {
            'read_count': 1,
          });
        await pumpScreen(
          tester,
          const ChatThreadScreen(conversationId: 5),
          transport,
          settle: false,
        );
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('Theirs'), findsOneWidget);
        expect(find.textContaining('· Read'), findsOneWidget);
        expect(find.text('Running low on messages'), findsOneWidget);
        expect(find.text('Only 2 messages left with Ananya.'), findsOneWidget);
        expect(find.text('2 messages left'), findsOneWidget);
        expect(find.textContaining('demo'), findsNothing);
        // Leave the screen so the poll timer is cancelled.
        await tester.pumpWidget(const SizedBox());
      },
    );

    testWidgets(
      'thread shows the purchase prompt, top-up CTA and send errors',
      (tester) async {
        final transport = FakeTransport()
          ..reply('GET', '/chat/conversations/5', 200, {
            'data': _conversation(
              remaining: 0,
              limitReached: true,
              extension: {
                'messages': 20,
                'coins': 500,
                'plan_name': 'Gold',
                'wallet_balance': 100,
              },
            ),
          })
          ..reply('GET', '/wallet', 200, {
            'data': {
              'balance': 100,
              'payments': {'enabled': true},
            },
          })
          ..reply('GET', '/chat/conversations/5/messages', 200, _messages([]));
        await pumpScreen(
          tester,
          const ChatThreadScreen(conversationId: 5),
          transport,
          otherRoutes: {'/wallet': const Text('wallet screen')},
          settle: false,
        );
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('Not enough coins'), findsWidgets);
        expect(find.text('Add coins'), findsOneWidget);
        expect(find.text('Say hello'), findsOneWidget);
        await tester.tap(find.text('Add coins'));
        await tester.pumpAndSettle();
        expect(find.text('wallet screen'), findsOneWidget);
      },
    );

    testWidgets('thread shows an error state with retry', (tester) async {
      final transport = FakeTransport()
        ..reply('GET', '/chat/conversations/5', 403, {
          'message': 'You cannot access this conversation.',
        })
        ..reply('GET', '/chat/conversations/5/messages', 403, {
          'message': 'You cannot access this conversation.',
        });
      await pumpScreen(
        tester,
        const ChatThreadScreen(conversationId: 5),
        transport,
        settle: false,
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Conversation unavailable'), findsOneWidget);
      expect(find.text('You cannot access this conversation.'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('polling pauses while the app is in the background', (
      tester,
    ) async {
      final transport = FakeTransport()
        ..reply('GET', '/chat/conversations/5', 200, {'data': _conversation()})
        ..reply('GET', '/chat/conversations/5/messages', 200, _messages([]));
      int polls() => transport
          .sent('GET', '/chat/conversations/5/messages')
          .where((r) => r.uri.queryParameters.containsKey('after_id'))
          .length;
      await pumpScreen(
        tester,
        const ChatThreadScreen(conversationId: 5),
        transport,
        overrides: [
          chatPollIntervalProvider.overrideWithValue(
            const Duration(seconds: 1),
          ),
        ],
        settle: false,
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(polls(), 0);
      await tester.pump(const Duration(seconds: 1));
      expect(polls(), 1);
      for (final next in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(next);
      }
      await tester.pump(const Duration(seconds: 5));
      expect(polls(), 1);
      for (final next in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(next);
      }
      await tester.pump(const Duration(milliseconds: 50));
      expect(polls(), 2);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('sending shows the server rejection under the field', (
      tester,
    ) async {
      final transport = FakeTransport()
        ..reply('GET', '/chat/conversations/5', 200, {
          'data': _conversation(unlimited: true, remaining: null),
        })
        ..reply('GET', '/chat/conversations/5/messages', 200, _messages([]))
        ..reply('POST', '/chat/conversations/5/messages', 422, {
          'message': _contactRule,
          'errors': {
            'body': [_contactRule],
          },
        });
      await pumpScreen(
        tester,
        const ChatThreadScreen(conversationId: 5),
        transport,
        settle: false,
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.enterText(find.byType(TextField), 'whatsapp me');
      await tester.tap(find.byTooltip('Send message'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text(_contactRule), findsOneWidget);
      // The draft is kept so it can be edited.
      expect(find.text('whatsapp me'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
