import 'package:flutter/foundation.dart';

import '../../../core/utils/json_read.dart';

/// The public documents served by `GET /documents/{document}`
/// (`LegalDocumentService::DOCUMENTS` on the backend).
enum LegalDocument {
  terms('terms-of-service', 'Terms of service'),
  privacy('privacy-policy', 'Privacy policy'),
  guidelines('community-guidelines', 'Community guidelines'),
  faq('faq', 'Help & FAQ');

  const LegalDocument(this.slug, this.title);

  /// The `{document}` path segment.
  final String slug;
  final String title;

  static LegalDocument? fromSlug(String slug) {
    for (final document in values) {
      if (document.slug == slug) return document;
    }
    return null;
  }
}

List<String> _strings(Object? value) =>
    asList(value).map((e) => '$e').where((e) => e.isNotEmpty).toList();

@immutable
class DocumentTable {
  const DocumentTable({required this.headers, required this.rows});

  static DocumentTable? fromJson(Object? json) {
    final map = asMap(json);
    final headers = _strings(map['headers']);
    final rows = asList(
      map['rows'],
    ).map((row) => asList(row).map((cell) => '$cell').toList()).toList();
    if (headers.isEmpty && rows.isEmpty) return null;
    return DocumentTable(headers: headers, rows: rows);
  }

  final List<String> headers;
  final List<List<String>> rows;
}

/// One section of the Terms, Privacy Policy or Community Guidelines. Every
/// part is optional: the three documents use different subsets.
@immutable
class DocumentSection {
  const DocumentSection({
    required this.id,
    required this.title,
    this.tag,
    this.intro,
    this.paragraphs = const [],
    this.bullets = const [],
    this.table,
    this.note,
    this.callout,
    this.subsections = const [],
  });

  factory DocumentSection.fromJson(Object? json) {
    final map = asMap(json);
    return DocumentSection(
      id: asString(map['id']),
      title: asString(map['title']),
      tag: asStringOrNull(map['tag']),
      intro: asStringOrNull(map['intro']),
      paragraphs: _strings(map['paragraphs']),
      bullets: _strings(map['bullets']),
      table: DocumentTable.fromJson(map['table']),
      note: asStringOrNull(map['note']),
      callout: asStringOrNull(map['callout']),
      subsections: asList(
        map['subsections'],
      ).map(DocumentSection.fromJson).toList(growable: false),
    );
  }

  final String id;
  final String title;

  /// Community Guidelines: a short category label and an introduction.
  final String? tag;
  final String? intro;
  final List<String> paragraphs;
  final List<String> bullets;
  final DocumentTable? table;
  final String? note;
  final String? callout;
  final List<DocumentSection> subsections;
}

/// The Terms of Service, Privacy Policy or Community Guidelines.
@immutable
class LegalDocumentContent {
  const LegalDocumentContent({
    required this.sections,
    this.lastUpdated,
    this.title,
  });

  factory LegalDocumentContent.fromJson(Map<String, Object?> data) {
    final meta = asMap(data['meta']);
    return LegalDocumentContent(
      // The Privacy Policy keeps its date under `meta`.
      lastUpdated:
          asStringOrNull(data['lastUpdated']) ??
          asStringOrNull(meta['lastUpdated']),
      title: asStringOrNull(data['title']),
      sections: asList(data['sections'])
          .map(DocumentSection.fromJson)
          .where((section) => section.title.isNotEmpty)
          .toList(growable: false),
    );
  }

  final String? lastUpdated;
  final String? title;
  final List<DocumentSection> sections;
}

@immutable
class FaqCategory {
  const FaqCategory({
    required this.id,
    required this.label,
    this.description = '',
  });
  factory FaqCategory.fromJson(Object? json) {
    final map = asMap(json);
    return FaqCategory(
      id: asString(map['id']),
      label: asString(map['label']),
      description: asString(map['description']),
    );
  }
  final String id;
  final String label;
  final String description;
}

@immutable
class FaqItem {
  const FaqItem({
    required this.id,
    required this.category,
    required this.question,
    required this.answer,
    this.links = const [],
  });
  factory FaqItem.fromJson(Object? json) {
    final map = asMap(json);
    return FaqItem(
      id: asString(map['id']),
      category: asString(map['category']),
      question: asString(map['question']),
      answer: asString(map['answer']),
      // Only the Terms and the Privacy Policy are linked from answers.
      links: asList(map['links'])
          .map((slug) => LegalDocument.fromSlug('$slug'))
          .whereType<LegalDocument>()
          .where((doc) => doc != LegalDocument.faq)
          .toList(growable: false),
    );
  }
  final String id;
  final String category;
  final String question;
  final String answer;
  final List<LegalDocument> links;

  bool matches(String query) {
    final term = query.trim().toLowerCase();
    if (term.isEmpty) return true;
    return '$question $answer'.toLowerCase().contains(term);
  }
}

@immutable
class FaqContent {
  const FaqContent({required this.categories, required this.faqs});
  factory FaqContent.fromJson(Map<String, Object?> data) => FaqContent(
    categories: asList(data['categories'])
        .map(FaqCategory.fromJson)
        .where((category) => category.id.isNotEmpty)
        .toList(growable: false),
    faqs: asList(data['faqs'])
        .map(FaqItem.fromJson)
        .where((item) => item.question.isNotEmpty)
        .toList(growable: false),
  );
  final List<FaqCategory> categories;
  final List<FaqItem> faqs;
}
