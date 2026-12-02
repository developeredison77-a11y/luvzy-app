import 'package:flutter/foundation.dart';

import '../../../core/utils/json_read.dart';

@immutable
class ChatParticipant {
  const ChatParticipant({
    required this.id,
    required this.name,
    this.role,
    this.age,
    this.photo,
    this.audioEnabled = false,
    this.videoEnabled = false,
    this.audioRate = 0,
    this.videoRate = 0,
  });
  factory ChatParticipant.fromJson(
    Object? json, {
    String Function(String)? resolveUrl,
  }) {
    final map = asMap(json);
    final photo = asStringOrNull(map['photo']);
    return ChatParticipant(
      id: asInt(map['id']),
      name: asString(map['name'], 'LUVZY member'),
      role: asStringOrNull(map['role']),
      age: asIntOrNull(map['age']),
      photo: photo == null || resolveUrl == null ? photo : resolveUrl(photo),
      audioEnabled: asBool(map['audio_call_enabled']),
      videoEnabled: asBool(map['video_call_enabled']),
      audioRate: asInt(map['audio_coins_per_minute']),
      videoRate: asInt(map['video_coins_per_minute']),
    );
  }
  final int id;
  final String name;
  final String? role;
  final int? age;
  final String? photo;
  final bool audioEnabled;
  final bool videoEnabled;
  final int audioRate;
  final int videoRate;
}

/// A message package a boy can buy once the included messages are used up.
@immutable
class ChatExtensionOffer {
  const ChatExtensionOffer({
    required this.messages,
    required this.coins,
    required this.planName,
    required this.walletBalance,
  });
  factory ChatExtensionOffer.fromJson(Map<String, Object?> map) =>
      ChatExtensionOffer(
        messages: asInt(map['messages']),
        coins: asInt(map['coins']),
        planName: asString(map['plan_name']),
        walletBalance: asInt(map['wallet_balance']),
      );
  final int messages;
  final int coins;
  final String planName;
  final int walletBalance;
  bool get affordable => walletBalance >= coins;
}

@immutable
class ChatAllowance {
  const ChatAllowance({
    required this.unlimited,
    required this.limitReached,
    required this.warningThreshold,
    required this.walletBalance,
    this.remaining,
    this.extension,
    this.canSend = true,
    this.blocked,
    this.blockScope,
  });
  factory ChatAllowance.fromJson(Object? json) {
    final map = asMap(json);
    final extension = map['extension'];
    return ChatAllowance(
      unlimited: asBool(map['unlimited']),
      remaining: asIntOrNull(map['remaining']),
      limitReached: asBool(map['limit_reached']),
      warningThreshold: asInt(map['warning_threshold'], 3),
      walletBalance: asInt(map['wallet_balance']),
      extension: extension is Map
          ? ChatExtensionOffer.fromJson(Map<String, Object?>.from(extension))
          : null,
      // Absent on an older API, which has no messages blocks.
      canSend: map['can_send'] == null || asBool(map['can_send']),
      blocked: switch (map['blocked']) {
        'by_me' => ChatBlockedBy.me,
        'by_them' => ChatBlockedBy.them,
        _ => null,
      },
      blockScope: asStringOrNull(map['block_scope']),
    );
  }
  static const open = ChatAllowance(
    unlimited: true,
    limitReached: false,
    warningThreshold: 3,
    walletBalance: 0,
  );
  final bool unlimited;
  final int? remaining;
  final bool limitReached;
  final int warningThreshold;
  final int walletBalance;
  final ChatExtensionOffer? extension;

  /// False while a messages block exists in either direction.
  final bool canSend;

  /// Who stopped messages in this conversation, if anyone.
  final ChatBlockedBy? blocked;

  /// `chat` when the viewer blocked messages from this member.
  final String? blockScope;

  bool get lowOnMessages =>
      !unlimited &&
      !limitReached &&
      remaining != null &&
      remaining! <= warningThreshold;
}

/// Which side blocked messages in a conversation.
enum ChatBlockedBy { me, them }

/// The answer to blocking or unblocking from a conversation.
@immutable
class ChatBlockResult {
  const ChatBlockResult({this.conversation, this.blockedEverywhere = false});

  /// The updated conversation (a messages-only block or unblock).
  final ChatConversation? conversation;

  /// The members are blocked on LUVZY: the conversation is gone for both.
  final bool blockedEverywhere;
}

@immutable
class ChatMessageRecord {
  const ChatMessageRecord({
    required this.id,
    required this.senderId,
    required this.body,
    required this.mine,
    required this.createdAt,
    this.readAt,
  });
  factory ChatMessageRecord.fromJson(Object? json) {
    final map = asMap(json);
    return ChatMessageRecord(
      id: asInt(map['id']),
      senderId: asInt(map['sender_id']),
      body: asString(map['body']),
      mine: asBool(map['mine']),
      createdAt: asDate(map['created_at'])?.toLocal() ?? DateTime.now(),
      readAt: asDate(map['read_at']),
    );
  }
  final int id;
  final int senderId;
  final String body;
  final bool mine;
  final DateTime createdAt;
  final DateTime? readAt;
}

@immutable
class ChatConversation {
  const ChatConversation({
    required this.id,
    required this.participant,
    required this.messaging,
    this.latestMessage,
    this.unreadCount = 0,
    this.updatedAt,
    this.readThroughId,
  });
  factory ChatConversation.fromJson(
    Object? json, {
    String Function(String)? resolveUrl,
  }) {
    final map = asMap(json);
    final latest = map['latest_message'];
    return ChatConversation(
      id: asInt(map['id']),
      participant: ChatParticipant.fromJson(
        map['participant'],
        resolveUrl: resolveUrl,
      ),
      latestMessage: latest is Map ? ChatMessageRecord.fromJson(latest) : null,
      unreadCount: asInt(map['unread_count']),
      updatedAt: asDate(map['updated_at']),
      readThroughId: asIntOrNull(map['read_through_id']),
      messaging: map['messaging'] is Map
          ? ChatAllowance.fromJson(map['messaging'])
          : ChatAllowance.open,
    );
  }
  final int id;
  final ChatParticipant participant;
  final ChatMessageRecord? latestMessage;
  final int unreadCount;
  final DateTime? updatedAt;

  /// Highest id of a message sent by the viewer that the other side has read.
  final int? readThroughId;
  final ChatAllowance messaging;
}

@immutable
class ConversationsPage {
  const ConversationsPage({
    required this.items,
    required this.currentPage,
    required this.lastPage,
    required this.total,
  });
  final List<ChatConversation> items;
  final int currentPage;
  final int lastPage;
  final int total;
  bool get hasMore => currentPage < lastPage;
}

@immutable
class MessagesPage {
  const MessagesPage({
    required this.items,
    required this.hasMore,
    this.nextBeforeId,
    this.nextAfterId,
  });
  final List<ChatMessageRecord> items;
  final bool hasMore;
  final int? nextBeforeId;
  final int? nextAfterId;
}
