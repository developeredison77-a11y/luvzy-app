import 'package:equatable/equatable.dart';

/// Topics of a contact request (backend `SupportConversation::TOPICS`).
enum SupportTopic {
  account('account'),
  coins('coins'),
  earnings('earnings'),
  hostPlan('host_plan'),
  safety('safety'),
  technical('technical');

  const SupportTopic(this.wireName);

  final String wireName;

  static SupportTopic? fromWire(Object? value) {
    for (final topic in values) {
      if (topic.wireName == value) return topic;
    }
    return null;
  }
}

enum SupportStatus {
  open,
  resolved;

  static SupportStatus fromWire(Object? value) =>
      value == 'resolved' ? resolved : open;
}

/// A contact request in the member's list.
class SupportRequestSummary extends Equatable {
  const SupportRequestSummary({
    required this.reference,
    required this.subject,
    required this.status,
    this.topic,
    this.unreadCount = 0,
    this.replied = false,
    this.lastMessage,
    this.lastMessageAt,
    this.createdAt,
  });

  /// `SR-XXXXXXXX`; addresses the request in routes and the API.
  final String reference;
  final String subject;
  final SupportTopic? topic;
  final SupportStatus status;

  /// Team replies the member has not read.
  final int unreadCount;

  /// The team wrote last.
  final bool replied;
  final String? lastMessage;
  final DateTime? lastMessageAt;
  final DateTime? createdAt;

  bool get isResolved => status == SupportStatus.resolved;

  @override
  List<Object?> get props => [
    reference,
    subject,
    topic,
    status,
    unreadCount,
    replied,
    lastMessage,
    lastMessageAt,
    createdAt,
  ];
}

/// One message in a contact request's chat.
class SupportMessage extends Equatable {
  const SupportMessage({
    required this.id,
    required this.mine,
    required this.sender,
    required this.body,
    this.createdAt,
    this.readAt,
  });

  final int id;

  /// Sent by the member (otherwise by the LUVZY team).
  final bool mine;

  /// The server's sender name for team messages.
  final String sender;
  final String body;
  final DateTime? createdAt;
  final DateTime? readAt;

  @override
  List<Object?> get props => [id, mine, sender, body, createdAt, readAt];
}

/// A contact request with its latest messages.
class SupportThread extends Equatable {
  const SupportThread({
    required this.reference,
    required this.subject,
    required this.status,
    required this.messages,
    this.topic,
    this.unreadCount = 0,
    this.createdAt,
  });

  final String reference;
  final String subject;
  final SupportTopic? topic;
  final SupportStatus status;
  final int unreadCount;
  final DateTime? createdAt;
  final List<SupportMessage> messages;

  bool get isResolved => status == SupportStatus.resolved;

  @override
  List<Object?> get props => [
    reference,
    subject,
    topic,
    status,
    unreadCount,
    createdAt,
    messages,
  ];
}
