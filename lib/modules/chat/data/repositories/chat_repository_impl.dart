import 'dart:async';

import '../../../../core/api/api_exception.dart';
import '../../../../core/realtime/realtime_hub.dart';
import '../../../../core/realtime/realtime_resource.dart';
import '../../../../core/utils/json_read.dart';
import '../../domain/entities/chat_activity.dart';
import '../../domain/entities/chat_block.dart';
import '../../domain/entities/chat_conversation.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/entities/chat_pages.dart';
import '../../domain/repositories/chat_repository.dart';
import '../datasources/chat_remote_data_source.dart';
import '../models/chat_models.dart';

class ChatRepositoryImpl implements ChatRepository {
  ChatRepositoryImpl({
    required ChatRemoteDataSource remote,
    required RealtimeHub realtime,
  }) : _remote = remote,
       _realtime = realtime;

  final ChatRemoteDataSource _remote;
  final RealtimeHub _realtime;
  final _activity = StreamController<ChatActivity>.broadcast();

  @override
  Future<ConversationsPage> conversations({
    String search = '',
    int page = 1,
    int perPage = 20,
  }) => guardApi(
    () async => ChatModels.conversationsPage(
      await _remote.conversations(
        search: search.trim(),
        page: page,
        perPage: perPage,
      ),
    ),
  );

  @override
  Future<ChatConversation> open(int participantId) => guardApi(
    () async =>
        ChatModels.conversation((await _remote.open(participantId))['data']),
  );

  @override
  Future<ChatConversation> conversation(int id) => guardApi(
    () async =>
        ChatModels.conversation((await _remote.conversation(id))['data']),
  );

  @override
  Future<MessagesPage> messages(
    int conversationId, {
    int? afterId,
    int? beforeId,
    int limit = 50,
  }) => guardApi(
    () async => ChatModels.messagesPage(
      await _remote.messages(
        conversationId,
        afterId: afterId,
        beforeId: beforeId,
        limit: limit,
      ),
    ),
  );

  @override
  Future<ChatMessage> send(
    int conversationId, {
    required String body,
    required String idempotencyKey,
    int? expectedPackageCoins,
  }) => guardApi(
    () async => ChatModels.message(
      (await _remote.send(conversationId, {
        'body': body,
        'idempotency_key': idempotencyKey,
        if (expectedPackageCoins != null)
          'expected_package_coins': expectedPackageCoins,
      }))['data'],
    ),
  );

  @override
  Future<int> markRead(int conversationId, {int? throughId}) => guardApi(
    () async => asInt(
      (await _remote.markRead(
        conversationId,
        throughId: throughId,
      ))['read_count'],
    ),
  );

  @override
  Future<ChatConversation> purchaseExtension(
    int conversationId, {
    required String idempotencyKey,
    int? expectedCoins,
  }) => guardApi(
    () async => ChatModels.conversation(
      (await _remote.purchaseExtension(conversationId, {
        'idempotency_key': idempotencyKey,
        if (expectedCoins != null) 'expected_coins': expectedCoins,
      }))['data'],
    ),
  );

  @override
  Future<ChatBlockResult> block(int conversationId, ChatBlockScope scope) =>
      guardApi(
        () async => ChatModels.blockResult(
          await _remote.block(conversationId, scope.wireName),
        ),
      );

  @override
  Future<ChatBlockResult> unblock(int conversationId) => guardApi(
    () async => ChatModels.blockResult(await _remote.unblock(conversationId)),
  );

  @override
  Future<int> unreadCount() => guardApi(
    () async => asInt((await _remote.unreadCount())['unread_count']),
  );

  @override
  Stream<void> watchChanges({bool withWallet = false}) => _realtime.changesOf({
    RealtimeResource.chat,
    if (withWallet) RealtimeResource.wallet,
  });

  @override
  Stream<ChatActivity> watchActivity() => _activity.stream;

  @override
  void reportActivity(ChatActivity activity) {
    if (!_activity.isClosed) _activity.add(activity);
  }

  Future<void> dispose() => _activity.close();
}
