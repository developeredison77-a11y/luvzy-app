import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../../../shared/widgets/empty_state.dart';
import '../../../../../shared/widgets/error_note.dart';
import '../../../../../shared/widgets/page_failure.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/luvzy_tabs.dart';
import '../../../../../shared/widgets/luvzy_tabs_skeleton.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../../../shared/widgets/page_skeleton.dart';
import '../bloc/help_bloc.dart';
import '../bloc/help_event.dart';
import '../bloc/help_state.dart';
import '../widgets/faq_tile.dart';
import '../widgets/help_placeholders.dart';

/// Help & FAQ from the server (`GET /documents/faq`), with topic chips,
/// search, and the way to contact the LUVZY team. Website:
/// `HelpFAQPage.tsx`. Public: works before sign-in and for members waiting
/// for verification.
class HelpPage extends StatelessWidget {
  const HelpPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: l10n.commonActionBack,
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.home),
        ),
        title: Text(l10n.commonNavHelpFaq),
      ),
      body: SafeArea(
        top: false,
        child: BlocBuilder<HelpBloc, HelpState>(
          builder: (context, state) => PageScroll(
            children: [
              PageHeading(
                eyebrow: l10n.helpScreenEyebrow,
                title: l10n.commonNavHelpFaq,
                subtitle: l10n.helpScreenSubtitle,
              ),
              ..._faq(context, state),
              const SizedBox(height: 18),
              const _ContactCard(),
              const SizedBox(height: 12),
              StateNote(
                icon: Icons.shield_outlined,
                title: l10n.helpScreenSafetyTitle,
                message: l10n.helpScreenSafetyMessage,
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _faq(BuildContext context, HelpState state) {
    final l10n = appText;
    final bloc = context.read<HelpBloc>();
    switch (state) {
      case HelpInitial() || HelpLoading():
        return [
          PageSkeleton(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _loaded(
                context,
                HelpPlaceholders.loaded,
                skeleton: true,
              ),
            ),
          ),
        ];
      case HelpFailure(:final failure):
        return [
          PageFailure(
            title: l10n.helpFaqUnavailable,
            failure: failure,
            onRetry: () => bloc.add(const HelpRetried()),
          ),
        ];
      case HelpLoaded():
        return _loaded(context, state);
    }
  }

  /// The loaded FAQ; [skeleton] draws it for a [PageSkeleton] (no live Bloc).
  List<Widget> _loaded(
    BuildContext context,
    HelpLoaded state, {
    bool skeleton = false,
  }) {
    final l10n = appText;
    final bloc = context.read<HelpBloc>();
    final items = state.visibleItems;
    return [
      TextField(
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          labelText: l10n.helpSearchLabel,
          prefixIcon: const Icon(Icons.search_rounded),
        ),
        onChanged: (query) => bloc.add(HelpQueryChanged(query)),
      ),
      const SizedBox(height: 12),
      if (skeleton)
        LuvzyTabsSkeleton(
          labels: [
            l10n.helpTopicAll,
            for (final category in state.document.categories) category.label,
          ],
        )
      else
        LuvzyTabs<String?>(
          expand: false,
          items: [
            LuvzyTab(value: null, label: l10n.helpTopicAll),
            for (final category in state.document.categories)
              LuvzyTab(value: category.id, label: category.label),
          ],
          selected: state.categoryId,
          onSelected: (id) => bloc.add(HelpCategorySelected(id)),
        ),
      const SizedBox(height: 2),
      if (items.isEmpty)
        EmptyState(
          icon: Icons.search_off_rounded,
          title: l10n.helpNoResultsTitle,
          message: l10n.helpNoResultsMessage,
        ),
      for (final category in state.visibleCategories) ...[
        Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 8),
          child: Semantics(
            header: true,
            child: Text(category.label, style: Styles.quicksand16Bold),
          ),
        ),
        for (final item in items)
          if (item.categoryId == category.id) FaqTile(item: item),
      ],
    ];
  }
}

class _ContactCard extends StatelessWidget {
  const _ContactCard();

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.helpContactTitle, style: Styles.quicksand16Bold),
          const SizedBox(height: 4),
          Text(
            l10n.helpContactMessage,
            style: Styles.quicksand13.copyWith(
              color: AppColors.of(context).textMuted,
            ),
          ),
          const SizedBox(height: 12),
          GradientButton(
            label: l10n.supportContactUsTitle,
            icon: Icons.support_agent_rounded,
            onPressed: () => context.push(AppRoutes.supportRequests),
          ),
        ],
      ),
    );
  }
}
