import 'package:equatable/equatable.dart';

import 'chat_conversation.dart';

/// How far a block from a conversation goes.
enum ChatBlockScope {
  /// Messages only; the members still see each other on LUVZY.
  messages('chat'),

  /// The member is blocked on LUVZY and the conversation is gone for both.
  everywhere('all');

  const ChatBlockScope(this.wireName);

  final String wireName;
}

/// The answer to blocking or unblocking from a conversation.
class ChatBlockResult extends Equatable {
  const ChatBlockResult({this.conversation, this.blockedEverywhere = false});

  /// The updated conversation (a messages-only block or unblock).
  final ChatConversation? conversation;

  /// The members are blocked on LUVZY: the conversation is gone for both.
  final bool blockedEverywhere;

  @override
  List<Object?> get props => [conversation, blockedEverywhere];
}
