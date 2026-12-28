import '../../../../core/api/api_support.dart';
import '../../../../core/utils/json_read.dart';
import '../../domain/entities/legal_document.dart';

/// Reads `{data: {...}, meta: {...}}` from `GET /documents/{slug}`
/// (backend `resources/documents/*.json` via LegalDocumentService).
abstract final class LegalDocumentModel {
  static String slugOf(LegalDocumentKind kind) => switch (kind) {
    LegalDocumentKind.terms => ApiSupport.documentTerms,
    LegalDocumentKind.privacy => ApiSupport.documentPrivacy,
    LegalDocumentKind.guidelines => ApiSupport.documentGuidelines,
    LegalDocumentKind.childSafety => ApiSupport.documentChildSafety,
  };

  /// The document, or null when the answer has no readable sections.
  static LegalDocument? fromResponse(Map<String, Object?> response) {
    final data = response['data'];
    if (data is! Map) return null;
    final json = asMap(data);
    final meta = asMap(json['meta']);
    final hostTerms = asMap(asMap(response['meta'])['host_terms']);
    final sections = [
      for (final raw in asList(json['sections']))
        if (_section(raw) case final section? when section.title.isNotEmpty)
          section,
    ];
    if (sections.isEmpty) return null;
    return LegalDocument(
      sections: sections,
      title: asStringOrNull(json['title']),
      // The Privacy Policy keeps its date under `meta`.
      lastUpdated:
          asStringOrNull(json['lastUpdated']) ??
          asStringOrNull(meta['lastUpdated']),
      hostTermsVersion:
          asStringOrNull(hostTerms['version']) ??
          asStringOrNull(json['hostTermsVersion']),
    );
  }

  static LegalSection? _section(Object? raw) {
    if (raw is! Map) return null;
    final json = asMap(raw);
    return LegalSection(
      id: asString(json['id']),
      title: asString(json['title']),
      tag: asStringOrNull(json['tag']),
      intro: asStringOrNull(json['intro']),
      paragraphs: _strings(json['paragraphs']),
      bullets: _strings(json['bullets']),
      table: _table(json['table']),
      note: asStringOrNull(json['note']),
      callout: asStringOrNull(json['callout']),
      subsections: [
        for (final sub in asList(json['subsections']))
          if (_section(sub) case final section? when section.title.isNotEmpty)
            section,
      ],
    );
  }

  static LegalTable? _table(Object? raw) {
    final json = asMap(raw);
    final headers = _strings(json['headers']);
    final rows = [
      for (final row in asList(json['rows']))
        [for (final cell in asList(row)) '$cell'],
    ];
    if (headers.isEmpty && rows.isEmpty) return null;
    return LegalTable(headers: headers, rows: rows);
  }

  static List<String> _strings(Object? raw) => [
    for (final item in asList(raw))
      if (item is String && item.trim().isNotEmpty) item,
  ];
}
