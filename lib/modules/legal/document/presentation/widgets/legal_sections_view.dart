import 'package:flutter/widgets.dart';

import '../../../../../shared/widgets/document_body.dart';
import '../../../domain/entities/legal_document.dart';

/// [sections] as the shared numbered section cards.
class LegalSectionsView extends StatelessWidget {
  const LegalSectionsView({required this.sections, super.key});

  final List<LegalSection> sections;

  @override
  Widget build(BuildContext context) =>
      DocumentBody(sections: [for (final section in sections) _data(section)]);

  static DocumentSectionData _data(LegalSection section) {
    final table = section.table;
    return DocumentSectionData(
      title: section.title,
      tag: section.tag,
      intro: section.intro,
      paragraphs: section.paragraphs,
      bullets: section.bullets,
      table: table == null
          ? null
          : DocumentTableData(headers: table.headers, rows: table.rows),
      note: section.note,
      callout: section.callout,
      subsections: [for (final sub in section.subsections) _data(sub)],
    );
  }
}
