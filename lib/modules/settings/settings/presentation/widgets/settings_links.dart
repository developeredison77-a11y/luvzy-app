import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/navigation/app_routes.dart';
import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';

/// Role links (the website's menu: girls get Earnings and Host plans, boys get
/// Buy coins and Featured Spotlight), then help, support and the documents
/// that apply to the member, in the order the app always showed them.
class SettingsLinks extends StatelessWidget {
  const SettingsLinks({required this.isGirl, super.key});

  final bool isGirl;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final links = [
      if (isGirl) ...[
        (
          Icons.account_balance_outlined,
          l10n.commonNavEarnings,
          l10n.settingsLinkEarningsSubtitle,
          AppRoutes.earnings,
        ),
        (
          Icons.star_outline_rounded,
          l10n.ratingsTitle,
          l10n.ratingsLinkSubtitle,
          AppRoutes.ratings,
        ),
        (
          Icons.workspace_premium_outlined,
          l10n.hostPlansTitle,
          l10n.settingsLinkHostPlansSubtitle,
          AppRoutes.hostPlans,
        ),
      ] else ...[
        (
          Icons.monetization_on_outlined,
          l10n.settingsLinkWalletTitle,
          l10n.settingsLinkWalletSubtitle,
          AppRoutes.wallet,
        ),
        (
          Icons.auto_awesome_outlined,
          l10n.spotlightTitle,
          l10n.settingsLinkSpotlightSubtitle,
          AppRoutes.spotlight,
        ),
        (
          Icons.card_giftcard_rounded,
          l10n.referralsTitle,
          l10n.referralsLinkSubtitle,
          AppRoutes.referrals,
        ),
      ],
      (
        Icons.help_outline,
        l10n.settingsLinkHelpTitle,
        l10n.settingsLinkHelpSubtitle,
        AppRoutes.help,
      ),
      (
        Icons.headset_mic_outlined,
        l10n.supportContactUsTitle,
        l10n.settingsLinkContactSubtitle,
        AppRoutes.supportRequests,
      ),
      (
        Icons.menu_book_outlined,
        l10n.legalGuidelinesTitle,
        l10n.legalGuidelinesSubtitle,
        AppRoutes.guidelines,
      ),
      (
        Icons.child_care_rounded,
        l10n.legalChildSafetyTitle,
        l10n.legalChildSafetySubtitle,
        AppRoutes.childSafety,
      ),
      (
        Icons.description_outlined,
        l10n.legalTermsTitle,
        l10n.legalTermsSubtitle,
        AppRoutes.terms,
      ),
      (
        Icons.privacy_tip_outlined,
        l10n.legalPrivacyTitle,
        l10n.legalPrivacySubtitle,
        AppRoutes.privacy,
      ),
    ];
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (final (icon, title, subtitle, path) in links)
            Semantics(
              button: true,
              label: '$title. $subtitle',
              excludeSemantics: true,
              child: ListTile(
                minVerticalPadding: 12,
                leading: Icon(icon, color: Palette.violet),
                title: Text(title, style: Styles.quicksand14Bold),
                subtitle: Text(
                  subtitle,
                  style: Styles.quicksand11.copyWith(color: colors.textMuted),
                ),
                trailing: Icon(Icons.chevron_right, color: colors.textDim),
                onTap: () => context.push(path),
              ),
            ),
        ],
      ),
    );
  }
}
