import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/navigation/app_routes.dart';
import '../../../../../core/text/text.dart';
import '../widgets/locked_account_view.dart';

/// A suspended or self-closed account that signed in again. It can contact
/// the team, read the help and guidelines, or sign out; the auth gate moves
/// it to Home as soon as the account is active again.
class DeactivatedAccountPage extends StatelessWidget {
  const DeactivatedAccountPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    return LockedAccountView(
      title: l10n.authLockedDeactivatedTitle,
      intro: l10n.authLockedDeactivatedIntro,
      statusTitle: l10n.authLockedDeactivatedStatus,
      statusIcon: Icons.block_rounded,
      tiles: [
        LockedLinkTile(
          icon: Icons.support_agent_rounded,
          title: l10n.authPendingSupportTitle,
          message: l10n.authLockedSupportMessage,
          onTap: () => context.push(AppRoutes.supportRequests),
        ),
        LockedLinkTile(
          icon: Icons.help_outline_rounded,
          title: l10n.commonNavHelpFaq,
          message: l10n.authPendingHelpMessage,
          onTap: () => context.push(AppRoutes.help),
        ),
        LockedLinkTile(
          icon: Icons.verified_user_outlined,
          title: l10n.authPendingGuidelinesTitle,
          message: l10n.authPendingGuidelinesMessage,
          onTap: () => context.push(AppRoutes.guidelines),
        ),
      ],
    );
  }
}
