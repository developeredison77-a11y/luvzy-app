import 'package:equatable/equatable.dart';

/// The public documents shown as legal pages.
enum LegalDocumentKind { terms, privacy, guidelines, childSafety }

/// A table inside a section.
class LegalTable extends Equatable {
  const LegalTable({required this.headers, required this.rows});

  final List<String> headers;
  final List<List<String>> rows;

  @override
  List<Object?> get props => [headers, rows];
}

/// One section of a document. Every part is optional; the documents use
/// different subsets. Texts are the server's, as received.
class LegalSection extends Equatable {
  const LegalSection({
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

  final String id;
  final String title;
  final String? tag;
  final String? intro;
  final List<String> paragraphs;
  final List<String> bullets;
  final LegalTable? table;
  final String? note;
  final String? callout;
  final List<LegalSection> subsections;

  @override
  List<Object?> get props => [
    id,
    title,
    tag,
    intro,
    paragraphs,
    bullets,
    table,
    note,
    callout,
    subsections,
  ];
}

/// A legal document (`GET /documents/{slug}`).
class LegalDocument extends Equatable {
  const LegalDocument({
    required this.sections,
    this.title,
    this.lastUpdated,
    this.hostTermsVersion,
  });

  /// The id of the Terms of Service section that holds the Host Terms.
  static const hostTermsSectionId = 'host-terms';

  final List<LegalSection> sections;
  final String? title;

  /// As the server writes it (for example "24 November 2026").
  final String? lastUpdated;

  /// Terms of Service only: the current Host Terms version.
  final String? hostTermsVersion;

  /// The Host Terms sections, or every section when there is none.
  List<LegalSection> get hostTermsSections {
    final host = [
      for (final section in sections)
        if (section.id == hostTermsSectionId) section,
    ];
    return host.isEmpty ? sections : host;
  }

  @override
  List<Object?> get props => [sections, title, lastUpdated, hostTermsVersion];
}
