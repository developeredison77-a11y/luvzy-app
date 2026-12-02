import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/constants/app_tokens.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../data/legal_models.dart';
import '../state/legal_providers.dart';

/// The route of a legal document page (the same paths as the website).
String legalRoute(LegalDocument document) => switch (document) {
  LegalDocument.terms => AppRoutes.terms,
  LegalDocument.privacy => AppRoutes.privacy,
  LegalDocument.guidelines => AppRoutes.guidelines,
  LegalDocument.faq => AppRoutes.help,
};

/// Opens a legal page on top of the current one, so the member comes back to
/// where they were (for example a half-filled registration form).
void openLegalDocument(BuildContext context, LegalDocument document) =>
    context.push(legalRoute(document));

/// Terms of Service, Privacy Policy or Community Guidelines, loaded from
/// `GET /documents/{document}`. A standalone page (outside the signed-in
/// shell), so it can be read before signing in.
class LegalDocumentScreen extends ConsumerWidget {
  const LegalDocumentScreen({required this.document, super.key})
    : assert(document != LegalDocument.faq);
  final LegalDocument document;

  static const _subtitles = {
    LegalDocument.terms: 'The agreement for using LUVZY.',
    LegalDocument.privacy: 'How LUVZY handles personal information.',
    LegalDocument.guidelines: 'How we keep LUVZY respectful.',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final doc = ref.watch(legalDocumentProvider(document));
    final content = doc.valueOrNull;
    Future<void> refresh() async {
      // Keeps the copy on screen when the refresh fails.
      ref.invalidate(legalDocumentProvider(document));
      try {
        await ref.read(legalDocumentProvider(document).future);
      } catch (_) {}
    }

    return Scaffold(
      backgroundColor: AppTokens.background,
      appBar: AppBar(
        backgroundColor: AppTokens.background,
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.home),
        ),
        title: Text(document.title),
      ),
      body: SafeArea(
        top: false,
        child: PageScroll(
          onRefresh: refresh,
          children: [
            PageHeading(
              eyebrow: 'LUVZY',
              title: content?.title ?? document.title,
              subtitle: _subtitles[document],
            ),
            if (content?.lastUpdated case final updated?)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Text(
                  'Updated $updated',
                  style: const TextStyle(color: AppTokens.muted, fontSize: 12),
                ),
              ),
            if (content == null && doc.hasError)
              DocumentErrorNote(
                message: legalErrorMessage(doc.error),
                onRetry: () => ref.invalidate(legalDocumentProvider(document)),
              )
            else if (content == null)
              const DocumentSkeleton()
            else ...[
              if (doc.hasError && !doc.isLoading) ...[
                DocumentErrorNote(
                  message:
                      "We couldn't check for the latest version, so this is the copy last loaded.",
                  onRetry: refresh,
                ),
                const SizedBox(height: 12),
              ],
              for (final (index, section) in content.sections.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _SectionCard(number: index + 1, section: section),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A failed load with a Retry button.
class DocumentErrorNote extends StatelessWidget {
  const DocumentErrorNote({
    required this.message,
    required this.onRetry,
    super.key,
  });
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Semantics(
        liveRegion: true,
        child: StateNote(
          icon: Icons.wifi_off_rounded,
          title: 'Page unavailable',
          message: message,
          color: AppTokens.gold,
        ),
      ),
      const SizedBox(height: 8),
      OutlineButton(label: 'Retry', icon: Icons.refresh, onPressed: onRetry),
    ],
  );
}

/// Placeholder cards while a document loads.
class DocumentSkeleton extends StatelessWidget {
  const DocumentSkeleton({super.key});
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Loading…',
    child: const Column(
      children: [
        LoadingSkeleton(height: 150, radius: 22),
        SizedBox(height: 12),
        LoadingSkeleton(height: 150, radius: 22),
        SizedBox(height: 12),
        LoadingSkeleton(height: 150, radius: 22),
      ],
    ),
  );
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.number, required this.section});
  final int number;
  final DocumentSection section;
  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Eyebrow(section.tag ?? 'Section ${number.toString().padLeft(2, '0')}'),
        const SizedBox(height: 6),
        Semantics(
          header: true,
          child: Text(
            section.title,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
        ),
        _SectionBody(section: section),
        for (final sub in section.subsections) ...[
          const SizedBox(height: 12),
          Semantics(
            header: true,
            child: Text(
              sub.title,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
          _SectionBody(section: sub),
        ],
      ],
    ),
  );
}

class _SectionBody extends StatelessWidget {
  const _SectionBody({required this.section});
  final DocumentSection section;
  static const _body = TextStyle(color: AppTokens.muted, height: 1.45);
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (section.intro case final intro?) _Gap(Text(intro, style: _body)),
      for (final paragraph in section.paragraphs)
        _Gap(Text(paragraph, style: _body)),
      for (final bullet in section.bullets)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 7, right: 8),
                child: Icon(Icons.circle, size: 6, color: AppTokens.violet),
              ),
              Expanded(child: Text(bullet, style: _body)),
            ],
          ),
        ),
      if (section.table case final table?) _Gap(_DocumentTableView(table)),
      for (final note in [section.note, section.callout].whereType<String>())
        _Gap(
          DecoratedBox(
            decoration: BoxDecoration(
              color: AppTokens.surface2,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTokens.line),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(note, style: const TextStyle(fontSize: 13)),
            ),
          ),
        ),
    ],
  );
}

class _Gap extends StatelessWidget {
  const _Gap(this.child);
  final Widget child;
  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.only(top: 8), child: child);
}

/// A table laid out as one card per row ("Header: cell" lines), which reads
/// well on a phone and with a screen reader.
class _DocumentTableView extends StatelessWidget {
  const _DocumentTableView(this.table);
  final DocumentTable table;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final row in table.rows)
        Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppTokens.surface2,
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
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        TextSpan(
                          text: cell,
                          style: const TextStyle(color: AppTokens.muted),
                        ),
                      ],
                    ),
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
            ],
          ),
        ),
    ],
  );
}
