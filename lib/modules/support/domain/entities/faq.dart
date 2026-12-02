import 'package:equatable/equatable.dart';

/// Pages a FAQ answer may point to (the backend sends these values).
enum FaqLink {
  termsOfService('terms-of-service'),
  privacyPolicy('privacy-policy');

  const FaqLink(this.wireName);

  final String wireName;

  static FaqLink? fromWire(Object? value) {
    for (final link in values) {
      if (link.wireName == value) return link;
    }
    return null;
  }
}

/// A FAQ topic. [label] and [description] are server text, shown as
/// received.
class FaqCategory extends Equatable {
  const FaqCategory({
    required this.id,
    required this.label,
    this.description = '',
  });

  final String id;
  final String label;
  final String description;

  @override
  List<Object?> get props => [id, label, description];
}

class FaqItem extends Equatable {
  const FaqItem({
    required this.id,
    required this.categoryId,
    required this.question,
    required this.answer,
    this.links = const [],
  });

  final String id;
  final String categoryId;
  final String question;
  final String answer;
  final List<FaqLink> links;

  /// Whether [query] (already trimmed and lower-cased) appears in the
  /// question or the answer.
  bool matches(String query) =>
      query.isEmpty ||
      question.toLowerCase().contains(query) ||
      answer.toLowerCase().contains(query);

  @override
  List<Object?> get props => [id, categoryId, question, answer, links];
}

/// `GET /documents/faq` (backend `resources/documents/faq.json`).
class FaqDocument extends Equatable {
  const FaqDocument({required this.categories, required this.items});

  final List<FaqCategory> categories;
  final List<FaqItem> items;

  @override
  List<Object?> get props => [categories, items];
}
