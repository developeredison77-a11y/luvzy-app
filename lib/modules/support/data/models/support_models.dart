import '../../../../core/utils/json_read.dart';
import '../../domain/entities/faq.dart';
import '../../domain/entities/support_request.dart';

/// The FAQ document's `data` (`categories` + `faqs`).
class FaqDocumentModel extends FaqDocument {
  const FaqDocumentModel({required super.categories, required super.items});

  factory FaqDocumentModel.fromJson(Map<String, Object?> json) {
    final data = asMap(json['data']);
    return FaqDocumentModel(
      categories: [
        for (final raw in asList(data['categories']))
          if (asStringOrNull(asMap(raw)['id']) case final id?)
            FaqCategory(
              id: id,
              label: asString(asMap(raw)['label'], id),
              description: asString(asMap(raw)['description']),
            ),
      ],
      items: [
        for (final raw in asList(data['faqs']))
          if (_item(asMap(raw)) case final item?) item,
      ],
    );
  }

  static FaqItem? _item(Map<String, Object?> map) {
    final id = asStringOrNull(map['id']);
    final question = asStringOrNull(map['question']);
    if (id == null || question == null) return null;
    return FaqItem(
      id: id,
      categoryId: asString(map['category']),
      question: question,
      answer: asString(map['answer']),
      links: [
        for (final link in asList(map['links']))
          if (FaqLink.fromWire(link) case final known?) known,
      ],
    );
  }
}

class SupportRequestSummaryModel extends SupportRequestSummary {
  const SupportRequestSummaryModel({
    required super.reference,
    required super.subject,
    required super.status,
    super.topic,
    super.unreadCount,
    super.replied,
    super.lastMessage,
    super.lastMessageAt,
    super.createdAt,
  });

  factory SupportRequestSummaryModel.fromJson(Object? json) {
    final map = asMap(json);
    return SupportRequestSummaryModel(
      reference: asString(map['reference']),
      subject: asString(map['subject']),
      topic: SupportTopic.fromWire(map['topic']),
      status: SupportStatus.fromWire(map['status']),
      unreadCount: asInt(map['unread_count']),
      replied: asBool(map['replied']),
      lastMessage: asStringOrNull(map['last_message']),
      lastMessageAt: asDate(map['last_message_at']),
      createdAt: asDate(map['created_at']),
    );
  }
}

class SupportMessageModel extends SupportMessage {
  const SupportMessageModel({
    required super.id,
    required super.mine,
    required super.sender,
    required super.body,
    super.createdAt,
    super.readAt,
  });

  factory SupportMessageModel.fromJson(Object? json) {
    final map = asMap(json);
    return SupportMessageModel(
      id: asInt(map['id']),
      mine: asBool(map['mine']),
      sender: asString(map['sender']),
      body: asString(map['body']),
      createdAt: asDate(map['created_at']),
      readAt: asDate(map['read_at']),
    );
  }
}

class SupportThreadModel extends SupportThread {
  const SupportThreadModel({
    required super.reference,
    required super.subject,
    required super.status,
    required super.messages,
    super.topic,
    super.unreadCount,
    super.createdAt,
  });

  factory SupportThreadModel.fromJson(Object? json) {
    final map = asMap(json);
    return SupportThreadModel(
      reference: asString(map['reference']),
      subject: asString(map['subject']),
      topic: SupportTopic.fromWire(map['topic']),
      status: SupportStatus.fromWire(map['status']),
      unreadCount: asInt(map['unread_count']),
      createdAt: asDate(map['created_at']),
      messages: asList(
        map['messages'],
      ).map(SupportMessageModel.fromJson).toList(growable: false),
    );
  }
}
