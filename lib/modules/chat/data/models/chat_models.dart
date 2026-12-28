import '../../../../core/api/api_support.dart';
import '../../../../core/utils/json_read.dart';
import '../../domain/entities/chat_allowance.dart';
import '../../domain/entities/chat_block.dart';
import '../../domain/entities/chat_conversation.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/entities/chat_pages.dart';
import '../../domain/entities/chat_participant.dart';

/// Maps the chat API's JSON to domain entities. Media URLs are re-rooted on
/// the configured API origin; text is kept exactly as received.
abstract final class ChatModels {
  static ChatParticipant participant(Object? json) {
    final map = asMap(json);
    final photo = asStringOrNull(map['photo']);
    return ChatParticipant(
      id: asInt(map['id']),
      name: asString(map['name']),
      role: asStringOrNull(map['role']),
      age: asIntOrNull(map['age']),
      photoUrl: photo == null ? null : ApiSupport.resolveMediaUrl(photo),
      audioEnabled: asBool(map['audio_call_enabled']),
      videoEnabled: asBool(map['video_call_enabled']),
      audioRate: asInt(map['audio_coins_per_minute']),
      videoRate: asInt(map['video_coins_per_minute']),
      deleted: asBool(map['deleted']),
    );
  }

  static ChatExtensionOffer extensionOffer(Map<String, Object?> map) =>
      ChatExtensionOffer(
        messages: asInt(map['messages']),
        coins: asInt(map['coins']),
        planName: asString(map['plan_name']),
        walletBalance: asInt(map['wallet_balance']),
      );

  static ChatAllowance allowance(Object? json) {
    final map = asMap(json);
    final extension = map['extension'];
    final package = map['package'];
    return ChatAllowance(
      unlimited: asBool(map['unlimited']),
      remaining: asIntOrNull(map['remaining']),
      limitReached: asBool(map['limit_reached']),
      warningThreshold: asInt(map['warning_threshold'], 3),
      walletBalance: asInt(map['wallet_balance']),
      extension: extension is Map
          ? extensionOffer(Map<String, Object?>.from(extension))
          : null,
      package: package is Map
          ? ChatMessagePackage(
              messages: asInt(package['messages']),
              coins: asInt(package['coins']),
            )
          : null,
      nextChargeCoins: asIntOrNull(map['next_charge_coins']),
      messagesUntilCharge: asIntOrNull(map['messages_until_charge']),
      canAffordNextCharge: map['can_afford_next_charge'] is bool
          ? map['can_afford_next_charge'] as bool
          : null,
      spendingPaused: map['spending_paused'] == true,
      packStartBlocked: map['pack_start_blocked'] == true,
      // Absent on an older API, which has no messages blocks.
      canSend: map['can_send'] == null || asBool(map['can_send']),
      blocked: switch (map['blocked']) {
        'by_me' => ChatBlockedBy.me,
        'by_them' => ChatBlockedBy.them,
        _ => null,
      },
      chatOff: switch (map['chat_off']) {
        'by_me' => ChatBlockedBy.me,
        'by_them' => ChatBlockedBy.them,
        _ => null,
      },
    );
  }

  static ChatMessage message(Object? json) {
    final map = asMap(json);
    return ChatMessage(
      id: asInt(map['id']),
      senderId: asInt(map['sender_id']),
      body: asString(map['body']),
      mine: asBool(map['mine']),
      createdAt: asDate(map['created_at'])?.toLocal() ?? DateTime.now(),
      readAt: asDate(map['read_at'])?.toLocal(),
      deliveredAt: asDate(map['delivered_at'])?.toLocal(),
      removed: asBool(map['removed']),
    );
  }

  static ChatConversation conversation(Object? json) {
    final map = asMap(json);
    final latest = map['latest_message'];
    return ChatConversation(
      id: asInt(map['id']),
      participant: participant(map['participant']),
      latestMessage: latest is Map ? message(latest) : null,
      unreadCount: asInt(map['unread_count']),
      updatedAt: asDate(map['updated_at'])?.toLocal(),
      readThroughId: asIntOrNull(map['read_through_id']),
      deliveredThroughId: asIntOrNull(map['delivered_through_id']),
      messaging: map['messaging'] is Map
          ? allowance(map['messaging'])
          : ChatAllowance.open,
    );
  }

  static ConversationsPage conversationsPage(Map<String, Object?> json) =>
      ConversationsPage(
        items: asList(json['data']).map(conversation).toList(growable: false),
        currentPage: asInt(json['current_page'], 1),
        lastPage: asInt(json['last_page'], 1),
        total: asInt(json['total']),
      );

  static MessagesPage messagesPage(Map<String, Object?> json) => MessagesPage(
    items: asList(json['data']).map(message).toList(growable: false),
    hasMore: asBool(json['has_more']),
    nextBeforeId: asIntOrNull(json['next_before_id']),
    nextAfterId: asIntOrNull(json['next_after_id']),
  );

  /// `blocked: all` (a block on LUVZY exists) or `data` (the updated
  /// conversation).
  static ChatBlockResult blockResult(Map<String, Object?> json) {
    if (json['blocked'] == 'all') {
      return const ChatBlockResult(blockedEverywhere: true);
    }
    final data = json['data'];
    return ChatBlockResult(
      conversation: data is Map ? conversation(data) : null,
    );
  }
}
