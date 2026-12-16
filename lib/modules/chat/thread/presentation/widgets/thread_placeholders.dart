import '../../../domain/entities/chat_allowance.dart';
import '../../../domain/entities/chat_conversation.dart';
import '../../../domain/entities/chat_message.dart';
import '../../../domain/entities/chat_participant.dart';

/// Layout-only content for the conversation loading skeleton: the page draws
/// its real bubbles with these messages and a `PageSkeleton` paints them as
/// bones. Nothing here is shown as content; it only gives the text the length
/// real messages have.
abstract final class ThreadPlaceholders {
  // Short, one-line messages: the usual length of a chat line. Long ones
  // wrap to two lines and make every bubble taller than the loaded ones.
  static const _lines = [
    (false, 'Hi! How are you?'),
    (true, 'Doing great, you?'),
    (false, 'Nice profile'),
    (true, 'Thank you!'),
    (false, 'Free this evening?'),
    (true, 'Yes, after eight'),
    (false, 'Talk to you then'),
    (true, 'See you'),
    (false, 'Want to talk later today?'),
  ];

  /// The conversation, oldest first, ending with the newest message.
  static final messages = [
    for (var i = 0; i < _lines.length; i++)
      ChatMessage(
        id: -(i + 1),
        senderId: _lines[i].$1 ? 0 : -1,
        body: _lines[i].$2,
        mine: _lines[i].$1,
        createdAt: DateTime(2026, 12, 1, 18, i),
      ),
  ];

  /// The header's conversation: a host with video and audio calls on, and a
  /// metered viewer, so the header has both allowance lines, the call icons
  /// and the menu, as the usual conversation of a paying member does.
  /// [name] is the name the opening screen knew, if any.
  static ChatConversation conversation({String? name}) => ChatConversation(
    id: -1,
    participant: ChatParticipant(
      id: -1,
      name: name ?? 'Aadhya Nair',
      role: 'girl',
      audioEnabled: true,
      videoEnabled: true,
    ),
    messaging: const ChatAllowance(
      unlimited: false,
      limitReached: false,
      warningThreshold: 3,
      walletBalance: 100,
      remaining: 24,
      package: ChatMessagePackage(messages: 30, coins: 50),
    ),
  );
}
