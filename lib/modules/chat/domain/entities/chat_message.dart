import 'package:equatable/equatable.dart';

/// One message of a conversation.
class ChatMessage extends Equatable {
  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.body,
    required this.mine,
    required this.createdAt,
    this.readAt,
    this.deliveredAt,
    this.removed = false,
  });

  final int id;
  final int senderId;
  final String body;
  final bool mine;
  final DateTime createdAt;
  final DateTime? readAt;
  final DateTime? deliveredAt;

  /// The text was erased (its sender deleted their account).
  final bool removed;

  @override
  List<Object?> get props => [
    id,
    senderId,
    body,
    mine,
    createdAt,
    readAt,
    deliveredAt,
    removed,
  ];
}
