import '../../../domain/entities/legal_document.dart';

/// Layout-only content for the legal loading skeletons: the pages draw their
/// real section cards with these sections and a `PageSkeleton` paints them as
/// bones. Nothing here is ever shown as content; it gives text the length real
/// text has (section titles, paragraphs of a few lines, bullet lists).
abstract final class LegalPlaceholders {
  /// A date as the server writes it, for the "Last updated" line.
  static const updated = '24 November 2026';

  static const _paragraph =
      'These terms explain how the service works, what you can expect from '
      'us and what we expect from you when you use the app, so please read '
      'them with care before you continue.';

  /// [count] sections: a title, a paragraph, and bullets on every second one.
  static List<LegalSection> sections(int count) => [
    for (var i = 0; i < count; i++)
      LegalSection(
        id: 'placeholder-$i',
        title: 'Using your account safely',
        paragraphs: const [_paragraph],
        bullets: i.isOdd
            ? const [
                'Keep your login details private and never share a code.',
                'Tell us at once if you think someone else used your account.',
              ]
            : const [],
      ),
  ];

  /// The Host Terms version as the server writes it.
  static const hostTermsVersion = '2026-11-24';

  static const _subParagraph =
      'You must be at least 18 years old, legally able to enter into this '
      'agreement and allowed by the law that applies to you to provide paid '
      'conversations online.';

  /// The Host Terms as the real document has them: ONE section card (the
  /// Terms of Service's `host-terms` section) with two intro paragraphs and a
  /// run of numbered subsections of one or two paragraphs each.
  static List<LegalSection> hostTerms() => [
    LegalSection(
      id: 'host-terms',
      title: 'Host Terms & Conditions',
      paragraphs: const [_paragraph, _paragraph],
      subsections: [
        for (var i = 1; i <= 8; i++)
          LegalSection(
            id: 'placeholder-$i',
            title: '$i. Using your account safely',
            paragraphs: const [_subParagraph, _subParagraph],
          ),
      ],
    ),
  ];
}
