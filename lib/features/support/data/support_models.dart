import 'package:flutter/foundation.dart';

import '../../../core/utils/json_read.dart';

/// Topics a contact request can have (`SupportConversation::TOPICS`), with the
/// label the website shows.
const supportTopics = [
  ('account', 'Account'),
  ('coins', 'Coins'),
  ('earnings', 'Earnings'),
  ('host_plan', 'Host Plan'),
  ('safety', 'Safety'),
  ('technical', 'Technical Issue'),
];

const defaultSupportTopic = 'account';

/// Lengths the server enforces (`SupportChatService`).
const supportSubjectMin = 3;
const supportSubjectMax = 120;
const supportMessageMin = 10;
const supportMessageMax = 2000;

/// A request's public reference, such as `SR-7K3Q9M2A`
/// (`SupportConversation::REFERENCE_PATTERN`). Anything else is never sent to
/// the server.
final supportReferencePattern = RegExp(r'^SR-[2-9A-HJKMNP-Z]{8}$');

bool isSupportReference(String value) =>
    supportReferencePattern.hasMatch(value);

String? supportTopicLabel(String? topic) {
  for (final item in supportTopics) {
    if (item.$1 == topic) return item.$2;
  }
  return null;
}

/// Characters as the server counts them (code points, so an emoji is one).
int _length(String value) => value.runes.length;

/// The same rules as the server and the website: both fields are required;
/// the subject is one line with spaces collapsed; lengths count after
/// trimming.
({String? subject, String? message}) validateSupportRequest(
  String subject,
  String message,
) {
  final s = subject.replaceAll(RegExp(r'\s+'), ' ').trim();
  final m = message.trim();
  String? subjectError;
  String? messageError;
  if (s.isEmpty) {
    subjectError = 'Enter a subject.';
  } else if (_length(s) < supportSubjectMin) {
    subjectError =
        'The subject must be at least $supportSubjectMin characters.';
  } else if (_length(s) > supportSubjectMax) {
    subjectError = 'The subject can be up to $supportSubjectMax characters.';
  }
  if (m.isEmpty) {
    messageError = 'Enter your message.';
  } else if (_length(m) < supportMessageMin) {
    messageError =
        'Your message must be at least $supportMessageMin characters.';
  } else if (_length(m) > supportMessageMax) {
    messageError = 'Your message can be up to $supportMessageMax characters.';
  }
  return (subject: subjectError, message: messageError);
}

enum SupportStatusLabel {
  open('Open'),
  inProgress('In progress'),
  resolved('Resolved');

  const SupportStatusLabel(this.label);
  final String label;

  /// Open = waiting for the team; In progress = the team replied and it is
  /// still open; Resolved = closed by the team.
  static SupportStatusLabel of({
    required String status,
    required bool replied,
  }) => status == 'resolved'
      ? resolved
      : replied
      ? inProgress
      : open;
}

@immutable
class SupportMessage {
  const SupportMessage({
    required this.id,
    required this.mine,
    required this.sender,
    required this.body,
    this.createdAt,
    this.readAt,
  });
  factory SupportMessage.fromJson(Object? json) {
    final map = asMap(json);
    return SupportMessage(
      id: asInt(map['id']),
      mine: asBool(map['mine']),
      sender: asString(map['sender'], 'LUVZY Support'),
      body: asString(map['body']),
      createdAt: asDate(map['created_at'])?.toLocal(),
      readAt: asDate(map['read_at']),
    );
  }
  final int id;
  final bool mine;
  final String sender;
  final String body;
  final DateTime? createdAt;
  final DateTime? readAt;
}

/// A request in the member's list.
@immutable
class SupportRequestSummary {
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
  factory SupportRequestSummary.fromJson(Object? json) {
    final map = asMap(json);
    return SupportRequestSummary(
      reference: asString(map['reference']),
      subject: asString(map['subject']),
      topic: asStringOrNull(map['topic']),
      status: asString(map['status'], 'open'),
      unreadCount: asInt(map['unread_count']),
      replied: asBool(map['replied']),
      lastMessage: asStringOrNull(map['last_message']),
      lastMessageAt: asDate(map['last_message_at'])?.toLocal(),
      createdAt: asDate(map['created_at'])?.toLocal(),
    );
  }
  final String reference;
  final String subject;
  final String? topic;
  final String status;
  final int unreadCount;

  /// The team wrote last.
  final bool replied;
  final String? lastMessage;
  final DateTime? lastMessageAt;
  final DateTime? createdAt;

  bool get isResolved => status == 'resolved';
  SupportStatusLabel get statusLabel =>
      SupportStatusLabel.of(status: status, replied: replied);

  SupportRequestSummary copyWith({int? unreadCount}) => SupportRequestSummary(
    reference: reference,
    subject: subject,
    topic: topic,
    status: status,
    unreadCount: unreadCount ?? this.unreadCount,
    replied: replied,
    lastMessage: lastMessage,
    lastMessageAt: lastMessageAt,
    createdAt: createdAt,
  );
}

/// One request with its messages (oldest first).
@immutable
class SupportThread {
  const SupportThread({
    required this.reference,
    required this.subject,
    required this.status,
    required this.messages,
    this.topic,
    this.unreadCount = 0,
    this.createdAt,
  });
  factory SupportThread.fromJson(Object? json) {
    final map = asMap(json);
    return SupportThread(
      reference: asString(map['reference']),
      subject: asString(map['subject']),
      topic: asStringOrNull(map['topic']),
      status: asString(map['status'], 'open'),
      unreadCount: asInt(map['unread_count']),
      createdAt: asDate(map['created_at'])?.toLocal(),
      messages: asList(
        map['messages'],
      ).map(SupportMessage.fromJson).toList(growable: false),
    );
  }
  final String reference;
  final String subject;
  final String? topic;
  final String status;
  final int unreadCount;
  final DateTime? createdAt;
  final List<SupportMessage> messages;

  bool get isResolved => status == 'resolved';
  SupportStatusLabel get statusLabel => SupportStatusLabel.of(
    status: status,
    replied: messages.isNotEmpty && !messages.last.mine,
  );

  SupportThread copyWith({
    String? status,
    int? unreadCount,
    List<SupportMessage>? messages,
  }) => SupportThread(
    reference: reference,
    subject: subject,
    topic: topic,
    status: status ?? this.status,
    unreadCount: unreadCount ?? this.unreadCount,
    createdAt: createdAt,
    messages: messages ?? this.messages,
  );
}
