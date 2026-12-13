import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/modules/chat/data/datasources/chat_remote_data_source.dart';
import 'package:luvzy_app/modules/chat/data/repositories/chat_repository_impl.dart';
import 'package:luvzy_app/modules/chat/domain/entities/chat_allowance.dart';
import 'package:luvzy_app/modules/chat/domain/entities/chat_block.dart';

import '../../fakes/support/module_test_kit.dart';

Map<String, Object?> conversation({
  int remaining = 5,
  bool limitReached = false,
}) => {
  'id': 5,
  'participant': {
    'id': 9,
    'name': 'Ananya',
    'video_call_enabled': true,
    'video_coins_per_minute': 40,
  },
  'messaging': {
    'unlimited': false,
    'remaining': remaining,
    'limit_reached': limitReached,
    'can_send': true,
    'wallet_balance': 0,
    'package': {'messages': 20, 'coins': 10},
  },
};
Map<String, Object?> message(int id) => {
  'id': id,
  'sender_id': 1,
  'body': 'Hello',
  'mine': true,
  'created_at': '2026-11-19T10:00:00Z',
};

void main() {
  late ModuleTestKit kit;
  late ChatRepositoryImpl repository;
  setUp(() {
    kit = ModuleTestKit();
    repository = ChatRepositoryImpl(
      remote: ChatRemoteDataSource(kit.api),
      realtime: kit.hub,
    );
  });
  tearDown(() async {
    await repository.dispose();
    await kit.dispose();
  });

  test('chat_off parses by_me, by_them, null and absent', () async {
    Map<String, Object?> withOff(Object? off, {bool absent = false}) {
      final base = conversation();
      final messaging = Map<String, Object?>.from(
        base['messaging']! as Map<String, Object?>,
      );
      if (!absent) messaging['chat_off'] = off;
      return {...base, 'messaging': messaging};
    }

    kit.adapter.reply('GET', '/chat/conversations/5', 200, {
      'data': withOff('by_me'),
    });
    var allowance = (await repository.conversation(5)).messaging;
    expect(allowance.chatOff, ChatBlockedBy.me);
    expect(allowance.chatOffByMe, isTrue);
    kit.adapter.reply('GET', '/chat/conversations/5', 200, {
      'data': withOff('by_them'),
    });
    allowance = (await repository.conversation(5)).messaging;
    expect(allowance.chatOff, ChatBlockedBy.them);
    expect(allowance.chatOffByMe, isFalse);
    kit.adapter.reply('GET', '/chat/conversations/5', 200, {
      'data': withOff(null),
    });
    expect((await repository.conversation(5)).messaging.chatOff, isNull);
    kit.adapter.reply('GET', '/chat/conversations/5', 200, {
      'data': withOff(null, absent: true),
    });
    expect((await repository.conversation(5)).messaging.chatOff, isNull);
  });

  test('pay-on-completion fields parse and drive needsRecharge', () async {
    final base = conversation(remaining: 9);
    final messaging = Map<String, Object?>.from(
      base['messaging']! as Map<String, Object?>,
    );
    messaging
      ..['next_charge_coins'] = 150
      ..['messages_until_charge'] = 9
      ..['can_afford_next_charge'] = false;
    kit.adapter.reply('GET', '/chat/conversations/5', 200, {
      'data': {...base, 'messaging': messaging},
    });
    var allowance = (await repository.conversation(5)).messaging;
    expect(allowance.nextChargeCoins, 150);
    expect(allowance.messagesUntilCharge, 9);
    expect(allowance.canAffordNextCharge, isFalse);
    expect(allowance.needsRecharge, isTrue);
    expect(allowance.locked, isFalse);

    messaging['can_afford_next_charge'] = true;
    kit.adapter.reply('GET', '/chat/conversations/5', 200, {
      'data': {...base, 'messaging': messaging},
    });
    allowance = (await repository.conversation(5)).messaging;
    expect(allowance.needsRecharge, isFalse);

    messaging
      ..['spending_paused'] = true
      ..['can_afford_next_charge'] = false;
    kit.adapter.reply('GET', '/chat/conversations/5', 200, {
      'data': {...base, 'messaging': messaging},
    });
    allowance = (await repository.conversation(5)).messaging;
    expect(allowance.spendingPaused, isTrue);
    expect(allowance.needsRecharge, isFalse);
    expect(allowance.chargePaused, isTrue);

    messaging['pack_start_blocked'] = true;
    kit.adapter.reply('GET', '/chat/conversations/5', 200, {
      'data': {...base, 'messaging': messaging},
    });
    allowance = (await repository.conversation(5)).messaging;
    expect(allowance.packStartBlocked, isTrue);

    // An older API without the fields never asks for a recharge.
    kit.adapter.reply('GET', '/chat/conversations/5', 200, {
      'data': conversation(),
    });
    allowance = (await repository.conversation(5)).messaging;
    expect(allowance.nextChargeCoins, isNull);
    expect(allowance.needsRecharge, isFalse);
  });

  test('conversation search and open preserve server allowance', () async {
    kit.adapter
      ..reply('GET', '/chat/conversations', 200, {
        'data': [conversation()],
        'current_page': 2,
        'last_page': 3,
        'total': 21,
      })
      ..reply('POST', '/chat/conversations', 200, {'data': conversation()});
    final page = await repository.conversations(search: ' ana ', page: 2);
    expect(page.hasMore, isTrue);
    expect(page.items.single.messaging.remaining, 5);
    expect(page.items.single.messaging.locked, isFalse);
    expect(page.items.single.messaging.walletBalance, 0);
    expect(
      kit.adapter
          .sent('GET', '/chat/conversations')
          .single
          .uri
          .queryParameters['search'],
      'ana',
    );
    expect((await repository.open(9)).participant.videoRate, 40);
    expect(kit.adapter.sent('POST', '/chat/conversations').single.json, {
      'participant_id': 9,
    });
  });

  test(
    'history, send, read and extension preserve idempotency and server prices',
    () async {
      kit.adapter
        ..reply('GET', '/chat/conversations/5/messages', 200, {
          'data': [message(10)],
          'has_more': true,
          'next_before_id': 10,
        })
        ..reply('POST', '/chat/conversations/5/messages', 201, {
          'data': message(11),
        })
        ..reply('PATCH', '/chat/conversations/5/read', 200, {'read_count': 1})
        ..reply('POST', '/chat/conversations/5/extensions', 200, {
          'data': conversation(),
        });
      final page = await repository.messages(5, beforeId: 20, limit: 30);
      expect(page.nextBeforeId, 10);
      expect(
        kit.adapter
            .sent('GET', '/chat/conversations/5/messages')
            .single
            .uri
            .queryParameters,
        {'before_id': '20', 'limit': '30'},
      );
      expect(
        (await repository.send(
          5,
          body: 'Hello',
          idempotencyKey: 'send-key',
          expectedPackageCoins: 10,
        )).id,
        11,
      );
      expect(
        kit.adapter.sent('POST', '/chat/conversations/5/messages').single.json,
        {
          'body': 'Hello',
          'idempotency_key': 'send-key',
          'expected_package_coins': 10,
        },
      );
      expect(await repository.markRead(5, throughId: 11), 1);
      expect(
        kit.adapter.sent('PATCH', '/chat/conversations/5/read').single.json,
        {'through_id': 11},
      );
      await repository.purchaseExtension(
        5,
        idempotencyKey: 'extension-key',
        expectedCoins: 10,
      );
      expect(
        kit.adapter
            .sent('POST', '/chat/conversations/5/extensions')
            .single
            .json,
        {'idempotency_key': 'extension-key', 'expected_coins': 10},
      );
    },
  );

  test(
    'blocked state and insufficient-funds rejection are preserved',
    () async {
      kit.adapter
        ..reply('POST', '/chat/conversations/5/block', 200, {
          'data': conversation(),
        })
        ..reply('DELETE', '/chat/conversations/5/block', 200, {
          'blocked': 'all',
        })
        ..reply('POST', '/chat/conversations/5/messages', 409, {
          'message': 'Insufficient coins.',
          'code': 'insufficient_balance',
        });
      expect(
        (await repository.block(5, ChatBlockScope.messages)).conversation,
        isNotNull,
      );
      expect(
        kit.adapter.sent('POST', '/chat/conversations/5/block').single.json,
        {'scope': 'chat'},
      );
      expect((await repository.unblock(5)).blockedEverywhere, isTrue);
      await expectLater(
        repository.send(5, body: 'Hello', idempotencyKey: 'send-key'),
        throwsA(
          isA<Failure>().having(
            (f) => f.serverMessage,
            'message',
            'Insufficient coins.',
          ),
        ),
      );
    },
  );
}
