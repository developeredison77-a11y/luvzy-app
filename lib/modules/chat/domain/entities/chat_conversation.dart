import 'package:equatable/equatable.dart';

import 'chat_allowance.dart';
import 'chat_message.dart';
import 'chat_participant.dart';

/// A one-to-one conversation as the signed-in member sees it.
class ChatConversation extends Equatable {
  const ChatConversation({
    required this.id,
    required this.participant,
    required this.messaging,
    this.latestMessage,
    this.unreadCount = 0,
    this.updatedAt,
    this.readThroughId,
    this.deliveredThroughId,
  });

  final int id;
  final ChatParticipant participant;
  final ChatAllowance messaging;
  final ChatMessage? latestMessage;
  final int unreadCount;
  final DateTime? updatedAt;

  /// Highest id of a message sent by the viewer that the other side has
  /// read.
  final int? readThroughId;

  /// Highest id of a message sent by the viewer that reached the other
  /// side's device.
  final int? deliveredThroughId;

  /// Whether the viewer is a paying member who may call a host from here.
  bool get canCallHost => messaging.isMetered && participant.isHost;

  @override
  List<Object?> get props => [
    id,
    participant,
    messaging,
    latestMessage,
    unreadCount,
    updatedAt,
    readThroughId,
    deliveredThroughId,
  ];
}
