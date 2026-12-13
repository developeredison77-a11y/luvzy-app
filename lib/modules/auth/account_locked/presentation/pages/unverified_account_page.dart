import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/navigation/app_routes.dart';
import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../gate/presentation/bloc/auth_gate_bloc.dart';
import '../../../gate/presentation/bloc/auth_gate_state.dart';
import '../widgets/locked_account_view.dart';

/// A member whose verification the LUVZY team removed. Like the deactivated
/// page, plus account deletion and, for a host, the Host Terms when due.
class UnverifiedAccountPage extends StatelessWidget {
  const UnverifiedAccountPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final termsDue = context.select<AuthGateBloc, bool>(
      (gate) => gate.state.account?.hostTermsRequired ?? false,
    );
    return LockedAccountView(
      title: l10n.authLockedUnverifiedTitle,
      intro: l10n.authLockedUnverifiedIntro,
      statusTitle: l10n.authLockedUnverifiedStatus,
      statusIcon: Icons.gpp_maybe_outlined,
      extra: termsDue
          ? _TermsCard(onOpen: () => context.push(AppRoutes.hostTerms))
          : null,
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
        LockedLinkTile(
          icon: Icons.person_remove_outlined,
          title: l10n.authPendingDeleteTitle,
          message: l10n.authPendingDeleteMessage,
          onTap: () => context.push(AppRoutes.deleteAccount),
        ),
      ],
    );
  }
}

class _TermsCard extends StatelessWidget {
  const _TermsCard({required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.description_outlined, color: Palette.violet),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l10n.authPendingTermsTitle,
                  style: Styles.quicksand15Bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            l10n.authPendingTermsMessage,
            style: Styles.quicksand13.copyWith(
              color: AppColors.of(context).textMuted,
            ),
          ),
          const SizedBox(height: 14),
          GradientButton(
            label: l10n.authPendingTermsAction,
            icon: Icons.arrow_forward_rounded,
            onPressed: onOpen,
          ),
        ],
      ),
    );
  }
}
