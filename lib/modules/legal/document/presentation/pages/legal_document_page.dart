import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/error_note.dart';
import '../../../../../shared/widgets/page_failure.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../../../shared/widgets/page_skeleton.dart';
import '../../../domain/entities/legal_document.dart';
import '../bloc/legal_document_bloc.dart';
import '../bloc/legal_document_event.dart';
import '../bloc/legal_document_state.dart';
import '../widgets/legal_sections_view.dart';
import '../widgets/legal_placeholders.dart';

/// Terms of Service, Privacy Policy or Community Guidelines from the server,
/// shown as received. Readable signed out (registration links them).
class LegalDocumentPage extends StatelessWidget {
  const LegalDocumentPage({required this.kind, super.key});

  final LegalDocumentKind kind;

  /// "Last updated" above the sections.
  static Widget _updatedLine(BuildContext context, String updated) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Text(
      appText.legalUpdated(updated),
      style: Styles.quicksand12.copyWith(
        color: AppColors.of(context).textMuted,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final (title, subtitle) = switch (kind) {
      LegalDocumentKind.terms => (
        l10n.legalTermsTitle,
        l10n.legalTermsSubtitle,
      ),
      LegalDocumentKind.privacy => (
        l10n.legalPrivacyTitle,
        l10n.legalPrivacySubtitle,
      ),
      LegalDocumentKind.guidelines => (
        l10n.legalGuidelinesTitle,
        l10n.legalGuidelinesSubtitle,
      ),
      LegalDocumentKind.childSafety => (
        l10n.legalChildSafetyTitle,
        l10n.legalChildSafetySubtitle,
      ),
    };
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.home),
        ),
        title: Text(title),
      ),
      body: SafeArea(
        top: false,
        child: BlocBuilder<LegalDocumentBloc, LegalDocumentState>(
          builder: (context, state) {
            final bloc = context.read<LegalDocumentBloc>();
            final document = switch (state) {
              LegalDocumentLoaded(:final document) => document,
              LegalDocumentStale(:final document) => document,
              _ => null,
            };
            final updated = document?.lastUpdated;
            return PageScroll(
              onRefresh: () async =>
                  bloc.add(const LegalDocumentRefreshRequested()),
              children: [
                PageHeading(
                  eyebrow: l10n.legalEyebrow,
                  title: title,
                  subtitle: subtitle,
                ),
                if (updated != null) _updatedLine(context, updated),
                ...switch (state) {
                  LegalDocumentLoading() => [
                    PageSkeleton(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _updatedLine(context, LegalPlaceholders.updated),
                          LegalSectionsView(
                            sections: LegalPlaceholders.sections(4),
                          ),
                        ],
                      ),
                    ),
                  ],
                  LegalDocumentLoadFailure(:final failure) => [
                    PageFailure(
                      title: l10n.legalLoadErrorTitle,
                      failure: failure,
                      onRetry: () => bloc.add(LegalDocumentStarted(kind)),
                    ),
                  ],
                  LegalDocumentStale(:final document) => [
                    ErrorNote(
                      title: l10n.legalStaleTitle,
                      message: l10n.legalStaleMessage,
                      onRetry: () =>
                          bloc.add(const LegalDocumentRefreshRequested()),
                    ),
                    const SizedBox(height: 12),
                    LegalSectionsView(sections: document.sections),
                  ],
                  LegalDocumentLoaded(:final document) => [
                    LegalSectionsView(sections: document.sections),
                  ],
                },
              ],
            );
          },
        ),
      ),
    );
  }
}
