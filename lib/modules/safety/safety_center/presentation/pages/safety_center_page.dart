import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../../../shared/widgets/error_note.dart';
import '../../../../../shared/widgets/page_scroll.dart';

/// Safety tips and the way to the blocked list, Help & FAQ and account
/// deletion. Static: nothing is loaded here.
class SafetyCenterPage extends StatelessWidget {
  const SafetyCenterPage({super.key});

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
        title: Text(l10n.commonNavSafetyCenter),
      ),
      body: SafeArea(
        top: false,
        child: PageScroll(
          children: [
            PageHeading(
              eyebrow: l10n.safetyCenterEyebrow,
              title: l10n.commonNavSafetyCenter,
              subtitle: l10n.safetyCenterSubtitle,
            ),
            _LinkTile(
              icon: Icons.block_rounded,
              title: l10n.safetyBlockedTitle,
              subtitle: l10n.safetyBlockedSubtitle,
              onTap: () => context.push(AppRoutes.blocked),
            ),
            _LinkTile(
              icon: Icons.help_outline_rounded,
              title: l10n.commonNavHelpFaq,
              subtitle: l10n.safetyCenterHelpSubtitle,
              onTap: () => context.push(AppRoutes.help),
            ),
            _LinkTile(
              icon: Icons.child_care_rounded,
              title: l10n.legalChildSafetyTitle,
              subtitle: l10n.legalChildSafetySubtitle,
              onTap: () => context.push(AppRoutes.childSafety),
            ),
            _LinkTile(
              icon: Icons.delete_outline_rounded,
              title: l10n.safetyDeleteAccountAction,
              subtitle: l10n.safetyCenterDeleteSubtitle,
              color: Palette.danger,
              onTap: () => context.push(AppRoutes.deleteAccount),
            ),
            const SizedBox(height: 8),
            for (final (icon, title, body) in [
              (
                Icons.flag_outlined,
                l10n.safetyCenterReportTitle,
                l10n.safetyCenterReportBody,
              ),
              (
                Icons.fact_check_outlined,
                l10n.safetyCenterReportsTitle,
                l10n.safetyCenterReportsMessage,
              ),
              (
                Icons.videocam_outlined,
                l10n.safetyCenterConsentTitle,
                l10n.safetyCenterConsentBody,
              ),
              (
                Icons.self_improvement_rounded,
                l10n.safetyCenterPaceTitle,
                l10n.safetyCenterPaceBody,
              ),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: StateNote(icon: icon, title: title, message: body),
              ),
          ],
        ),
      ),
    );
  }
}

class _LinkTile extends StatelessWidget {
  const _LinkTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.color = Palette.violet,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Semantics(
      button: true,
      child: AppCard(
        padding: const EdgeInsets.all(16),
        onTap: onTap,
        child: Row(
          children: [
            Icon(icon, color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Styles.quicksand15Bold),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: Styles.quicksand12.copyWith(
                      color: AppColors.of(context).textMuted,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded),
          ],
        ),
      ),
    ),
  );
}
