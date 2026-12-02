import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../domain/entities/faq.dart';

/// One question that opens to its answer (server text, shown as received)
/// and the pages the answer points to.
class FaqTile extends StatelessWidget {
  const FaqTile({required this.item, super.key});

  final FaqItem item;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        padding: EdgeInsets.zero,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            key: PageStorageKey(item.id),
            minTileHeight: 52,
            tilePadding: const EdgeInsets.symmetric(horizontal: 16),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            iconColor: Palette.violet,
            title: Text(item.question, style: Styles.quicksand14Bold),
            children: [
              Text(
                item.answer,
                style: Styles.quicksand13.copyWith(color: colors.textMuted),
              ),
              for (final link in item.links)
                TextButton.icon(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    padding: EdgeInsets.zero,
                  ),
                  icon: const Icon(Icons.open_in_new_rounded, size: 16),
                  label: Text(switch (link) {
                    FaqLink.termsOfService => l10n.helpLinkTerms,
                    FaqLink.privacyPolicy => l10n.helpLinkPrivacy,
                  }),
                  onPressed: () => context.push(switch (link) {
                    FaqLink.termsOfService => AppRoutes.terms,
                    FaqLink.privacyPolicy => AppRoutes.privacy,
                  }),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
