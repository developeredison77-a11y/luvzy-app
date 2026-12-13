import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/api/media_auth.dart';
import 'package:luvzy_app/modules/chat/chats/presentation/bloc/chats_bloc.dart';
import 'package:luvzy_app/modules/chat/data/datasources/chat_remote_data_source.dart';
import 'package:luvzy_app/modules/chat/data/repositories/chat_repository_impl.dart';
import 'package:luvzy_app/modules/chat/domain/usecases/block_chat.dart';
import 'package:luvzy_app/modules/chat/domain/usecases/get_conversation.dart';
import 'package:luvzy_app/modules/chat/domain/usecases/get_conversations.dart';
import 'package:luvzy_app/modules/chat/domain/usecases/get_messages.dart';
import 'package:luvzy_app/modules/chat/domain/usecases/mark_conversation_read.dart';
import 'package:luvzy_app/modules/chat/domain/usecases/open_conversation.dart';
import 'package:luvzy_app/modules/chat/domain/usecases/purchase_chat_extension.dart';
import 'package:luvzy_app/modules/chat/domain/usecases/report_chat_activity.dart';
import 'package:luvzy_app/modules/chat/domain/usecases/send_message.dart';
import 'package:luvzy_app/modules/chat/domain/usecases/unblock_chat.dart';
import 'package:luvzy_app/modules/chat/domain/usecases/watch_chat_activity.dart';
import 'package:luvzy_app/modules/chat/domain/usecases/watch_chat_changes.dart';
import 'package:luvzy_app/modules/chat/thread/presentation/bloc/thread_bloc.dart';

import '../support/module_test_kit.dart';

/// The chat module wired over [kit]'s fake API and realtime hub.
class ChatKit {
  ChatKit(this.kit) {
    repository = ChatRepositoryImpl(
      remote: ChatRemoteDataSource(kit.api),
      realtime: kit.hub,
    );
  }

  final ModuleTestKit kit;
  late final ChatRepositoryImpl repository;

  MediaAuth get mediaAuth => MediaAuth(kit.api);

  ChatsBloc chatsBloc() => ChatsBloc(
    getConversations: GetConversations(repository),
    watchChanges: WatchChatChanges(repository),
    watchActivity: WatchChatActivity(repository),
  );

  /// A thread bloc; [pollInterval] defaults to the app's 4 seconds and
  /// [newKey] to a counter (`key-1`, `key-2`, ...).
  ThreadBloc threadBloc({Duration pollInterval = chatPollInterval}) {
    var keys = 0;
    return ThreadBloc(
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
      pollInterval: pollInterval,
      newKey: () => 'key-${++keys}',
    );
  }

  Future<void> dispose() => repository.dispose();
}

/// One message as the chat API sends it.
Map<String, Object?> chatMessageJson(
  int id,
  String body, {
  bool mine = false,
}) => {
  'id': id,
  'sender_id': mine ? 99 : 9,
  'body': body,
  'mine': mine,
  'read_at': null,
  'created_at': '2026-11-19T10:0${id % 10}:00+00:00',
};

/// A conversation with Ananya as the chat API sends it.
Map<String, Object?> chatConversationJson({
  int id = 5,
  Object? remaining = 12,
  bool limitReached = false,
  bool unlimited = false,
  Map<String, Object?>? extension,
  int? readThrough,
  int unread = 0,
  Map<String, Object?>? latest,
  String name = 'Ananya',
  String? chatOff,
  int? nextChargeCoins,
  int? messagesUntilCharge,
  bool? canAffordNextCharge,
  bool spendingPaused = false,
  bool packStartBlocked = false,
}) => {
  'id': id,
  'participant': {
    'id': 9,
    'name': name,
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
  'messaging': {
    'unlimited': unlimited,
    'remaining': remaining,
    'limit_reached': limitReached,
    'warning_threshold': 3,
    'can_send': chatOff == null,
    'chat_off': chatOff,
    'extension': chatOff == null ? extension : null,
    'wallet_balance': 100,
    'package': chatOff == null ? {'messages': 20, 'coins': 10} : null,
    'next_charge_coins': nextChargeCoins,
    'messages_until_charge': messagesUntilCharge,
    'can_afford_next_charge': canAffordNextCharge,
    'spending_paused': spendingPaused,
    'pack_start_blocked': packStartBlocked,
  },
};

/// A `GET /chat/conversations/{id}/messages` answer.
Map<String, Object?> chatMessagesJson(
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

/// A `GET /chat/conversations` answer.
Map<String, Object?> chatConversationsJson(
  List<Map<String, Object?>> items, {
  int page = 1,
  int last = 1,
  int? total,
}) => {
  'data': items,
  'current_page': page,
  'last_page': last,
  'total': total ?? items.length,
};

/// Pumps [tester] until [done] holds: every step runs the microtasks and
/// timers that came due, so it waits on what the test observes and never on
/// real time. Fails when [done] never holds.
Future<void> pumpUntil(
  WidgetTester tester,
  bool Function() done, {
  Duration step = Duration.zero,
  int limit = 200,
}) async {
  for (var i = 0; i < limit; i++) {
    if (done()) return;
    await tester.pump(step);
  }
  expect(done(), isTrue, reason: 'condition not reached after $limit pumps');
}
