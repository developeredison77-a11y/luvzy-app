import '../../../domain/entities/chat_allowance.dart';
import '../../../domain/entities/chat_conversation.dart';
import '../../../domain/entities/chat_message.dart';
import '../../../domain/entities/chat_participant.dart';

/// Layout-only content for the conversations loading skeleton: the page draws
/// its real rows with these conversations and a `PageSkeleton` paints them as
/// bones. Nothing here is shown as content; it only gives the text the length
/// real text has. The photo URL is null, so no request is made.
abstract final class ChatsPlaceholders {
  static const _names = ['Ananya Sharma', 'Meera', 'Kavya Iyer', 'Diya'];
  static const _messages = [
    'Hey, how was your day?',
    'Let us talk in the evening',
    'Sent you a photo',
    'Good morning!',
  ];

  /// The conversation at [index]: every other one is the viewer's own last
  /// message (ticks), every third has unread messages (the badge).
  static ChatConversation conversation(int index) => ChatConversation(
    id: -(index + 1),
    participant: ChatParticipant(
      id: -(index + 1),
      name: _names[index % _names.length],
    ),
    messaging: ChatAllowance.open,
    latestMessage: ChatMessage(
      id: -(index + 1),
      senderId: -(index + 1),
      body: _messages[index % _messages.length],
      mine: index.isOdd,
      createdAt: DateTime(2026, 12, 1, 9 + index),
    ),
    unreadCount: index % 3 == 0 ? 2 + index : 0,
  );
}
