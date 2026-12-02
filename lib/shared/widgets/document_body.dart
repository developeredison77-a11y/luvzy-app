import 'package:flutter/material.dart';

import '../../core/text/text.dart';
import '../style/app_colors.dart';
import '../style/palette.dart';
import '../style/text_styles.dart';
import 'app_card.dart';
import 'page_scroll.dart';

/// A table in a document: header names and rows of cells.
class DocumentTableData {
  const DocumentTableData({required this.headers, required this.rows});

  final List<String> headers;
  final List<List<String>> rows;
}

/// One section of a server document (legal pages, FAQ), as the page shows
/// it. Texts are shown exactly as the server sent them.
class DocumentSectionData {
  const DocumentSectionData({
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

  final String title;
  final String? tag;
  final String? intro;
  final List<String> paragraphs;
  final List<String> bullets;
  final DocumentTableData? table;
  final String? note;
  final String? callout;
  final List<DocumentSectionData> subsections;
}

/// A server document as numbered section cards.
class DocumentBody extends StatelessWidget {
  const DocumentBody({required this.sections, super.key});

  final List<DocumentSectionData> sections;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (index, section) in sections.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _SectionCard(number: index + 1, section: section),
        ),
    ],
  );
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.number, required this.section});

  final int number;
  final DocumentSectionData section;

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Eyebrow(
          section.tag ??
              appText.commonDocumentSection(number.toString().padLeft(2, '0')),
        ),
        const SizedBox(height: 6),
        Semantics(
          header: true,
          child: Text(section.title, style: Styles.quicksand17Bold),
        ),
        _SectionBody(section: section),
        for (final sub in section.subsections) ...[
          const SizedBox(height: 12),
          Semantics(
            header: true,
            child: Text(sub.title, style: Styles.quicksand15Bold),
          ),
          _SectionBody(section: sub),
        ],
      ],
    ),
  );
}

class _SectionBody extends StatelessWidget {
  const _SectionBody({required this.section});

  final DocumentSectionData section;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final body = TextStyle(color: colors.textMuted, height: 1.45);
    final intro = section.intro;
    final table = section.table;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (intro != null) _Gap(Text(intro, style: body)),
        for (final paragraph in section.paragraphs)
          _Gap(Text(paragraph, style: body)),
        for (final bullet in section.bullets)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsetsDirectional.only(top: 7, end: 8),
                  child: Icon(Icons.circle, size: 6, color: Palette.violet),
                ),
                Expanded(child: Text(bullet, style: body)),
              ],
            ),
          ),
        if (table != null) _Gap(_TableView(table)),
        for (final note in [section.note, section.callout].whereType<String>())
          _Gap(
            DecoratedBox(
              decoration: BoxDecoration(
                color: colors.surfaceRaised,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: colors.divider),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(note, style: Styles.quicksand13),
              ),
            ),
          ),
      ],
    );
  }
}

class _Gap extends StatelessWidget {
  const _Gap(this.child);

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.only(top: 8), child: child);
}

/// One card per row ("Header: cell" lines), readable on a phone and with a
/// screen reader.
class _TableView extends StatelessWidget {
  const _TableView(this.table);

  final DocumentTableData table;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final row in table.rows)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colors.surfaceRaised,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (index, cell) in row.indexed)
                  Padding(
                    padding: EdgeInsets.only(top: index == 0 ? 0 : 4),
                    child: Text.rich(
                      TextSpan(
                        children: [
                          if (index < table.headers.length)
                            TextSpan(
                              text: '${table.headers[index]}: ',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          TextSpan(
                            text: cell,
                            style: TextStyle(color: colors.textMuted),
                          ),
                        ],
                      ),
                      style: Styles.quicksand13,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
