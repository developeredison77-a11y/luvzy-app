import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/chat/data/datasources/chat_remote_data_source.dart';
import 'package:luvzy_app/modules/chat/data/repositories/chat_repository_impl.dart';
import 'package:luvzy_app/modules/chat/domain/usecases/block_chat.dart';
import 'package:luvzy_app/modules/chat/domain/usecases/get_conversation.dart';
import 'package:luvzy_app/modules/chat/domain/usecases/get_messages.dart';
import 'package:luvzy_app/modules/chat/domain/usecases/mark_conversation_read.dart';
import 'package:luvzy_app/modules/chat/domain/usecases/open_conversation.dart';
import 'package:luvzy_app/modules/chat/domain/usecases/purchase_chat_extension.dart';
import 'package:luvzy_app/modules/chat/domain/usecases/report_chat_activity.dart';
import 'package:luvzy_app/modules/chat/domain/usecases/send_message.dart';
import 'package:luvzy_app/modules/chat/domain/usecases/unblock_chat.dart';
import 'package:luvzy_app/modules/chat/domain/usecases/watch_chat_changes.dart';
import 'package:luvzy_app/modules/chat/thread/presentation/bloc/thread_bloc.dart';
import 'package:luvzy_app/modules/chat/thread/presentation/bloc/thread_event.dart';
import 'package:luvzy_app/modules/chat/thread/presentation/bloc/thread_state.dart';

import '../../fakes/chat/chat_kit.dart' show chatConversationJson;
import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/support/module_test_kit.dart';
import 'chat_repository_test.dart' as fixtures;

void main() {
  late ModuleTestKit kit;
  late ChatRepositoryImpl repository;
  late ThreadBloc bloc;
  var keys = 0;
  setUp(() {
    keys = 0;
    kit = ModuleTestKit();
    repository = ChatRepositoryImpl(
      remote: ChatRemoteDataSource(kit.api),
      realtime: kit.hub,
    );
    bloc = ThreadBloc(
      getConversation: GetConversation(repository),
      openConversation: OpenConversation(repository),
      getMessages: GetMessages(repository),
      sendMessage: SendMessage(repository),
      markRead: MarkConversationRead(repository),
      purchaseExtension: PurchaseChatExtension(repository),
      blockChat: BlockChat(repository),
      unblockChat: UnblockChat(repository),
      watchChanges: WatchChatChanges(repository),
      reportActivity: ReportChatActivity(repository),
      newKey: () => 'key-${++keys}',
    );
    kit.adapter
      ..reply('GET', '/chat/conversations/5', 200, {
        'data': fixtures.conversation(),
      })
      ..reply('GET', '/chat/conversations/5/messages', 200, {
        'data': [],
        'has_more': false,
      });
  });
  tearDown(() async {
    if (!bloc.isClosed) await bloc.close();
    await repository.dispose();
    await kit.dispose();
  });

  Future<void> start() async {
    final ready = bloc.stream.firstWhere((s) => s is ThreadReady);
    bloc.add(const ThreadStarted(conversationId: 5));
    await ready;
  }

  test(
    'covered allowance permits sending with zero coins and suppresses duplicate submit',
    () async {
      final reached = Completer<void>();
      final response = Completer<FakeResponse>();
      kit.adapter.on('POST', '/chat/conversations/5/messages', (_) {
        if (!reached.isCompleted) reached.complete();
        return response.future;
      });
      await start();
      final sent = bloc.stream.firstWhere((s) => s is ThreadMessageSent);
      bloc.add(const ThreadSendRequested(' Hello '));
      await reached.future;
      bloc.add(const ThreadSendRequested(' Hello '));
      response.complete(FakeResponse.json(201, {'data': fixtures.message(11)}));
      await sent;
      expect(
        kit.adapter.sent('POST', '/chat/conversations/5/messages'),
        hasLength(1),
      );
      expect(
        kit.adapter.sent('POST', '/chat/conversations/5/messages').single.json,
        {
          'body': 'Hello',
          'idempotency_key': 'key-1',
          'expected_package_coins': 10,
        },
      );
    },
  );

  test(
    'server insufficient balance rejects without inserting a message',
    () async {
      kit.adapter.reply('POST', '/chat/conversations/5/messages', 409, {
        'message': 'Insufficient coins.',
        'code': 'insufficient_balance',
      });
      await start();
      final failed = bloc.stream.firstWhere(
        (s) => s is ThreadReady && s.failure != null,
      );
      bloc.add(const ThreadSendRequested('Hello'));
      final state = await failed as ThreadReady;
      expect(state.messages, isEmpty);
      expect(state.failure!.serverMessage, 'Insufficient coins.');
      expect(
        kit.adapter.sent('POST', '/chat/conversations/5/messages'),
        hasLength(1),
      );
    },
  );

  test(
    'a blocked completing message reloads the thread into the recharge state',
    () async {
      kit.adapter.reply('POST', '/chat/conversations/5/messages', 409, {
        'message': 'You need 150 coins to send more messages to this host.',
      });
      await start();
      kit.adapter.reply('GET', '/chat/conversations/5', 200, {
        'data': chatConversationJson(
          remaining: 0,
          limitReached: true,
          nextChargeCoins: 150,
          messagesUntilCharge: 0,
          canAffordNextCharge: false,
        ),
      });
      final reloaded = bloc.stream.firstWhere(
        (s) => s is ThreadReady && s.conversation.messaging.needsRecharge,
      );
      bloc.add(const ThreadSendRequested('Hello'));
      final messaging =
          ((await reloaded) as ThreadReady).conversation.messaging;
      expect(messaging.needsRecharge, isTrue);
      expect(messaging.locked, isTrue);
      expect(messaging.nextChargeCoins, 150);
    },
  );

  test(
    'exhausted server entitlement prevents another message request',
    () async {
      kit.adapter.reply('GET', '/chat/conversations/5', 200, {
        'data': fixtures.conversation(remaining: 0, limitReached: true),
      });
      await start();
      bloc.add(const ThreadSendRequested('Hello'));
      await bloc.close();
      expect(
        kit.adapter.sent('POST', '/chat/conversations/5/messages'),
        isEmpty,
      );
      expect((bloc.state as ThreadReady).conversation.messaging.locked, isTrue);
    },
  );

  test('uncertain send retry reuses idempotency key', () async {
    var attempts = 0;
    kit.adapter.on('POST', '/chat/conversations/5/messages', (_) {
      attempts++;
      return attempts == 1
          ? FakeResponse.json(500, {'message': 'Try again.'})
          : FakeResponse.json(201, {'data': fixtures.message(11)});
    });
    await start();
    final failed = bloc.stream.firstWhere(
      (s) => s is ThreadReady && s.failure != null,
    );
    bloc.add(const ThreadSendRequested('Hello'));
    await failed;
    final sent = bloc.stream.firstWhere((s) => s is ThreadMessageSent);
    bloc.add(const ThreadSendRequested('Hello'));
    await sent;
    final requests = kit.adapter
        .sent('POST', '/chat/conversations/5/messages')
        .toList();
    expect(requests, hasLength(2));
    expect(
      requests[0].json['idempotency_key'],
      requests[1].json['idempotency_key'],
    );
    expect(keys, 1);
  });
}
