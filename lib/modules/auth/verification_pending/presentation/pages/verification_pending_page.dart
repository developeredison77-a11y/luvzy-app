import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/member_avatar.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../domain/entities/account.dart';
import '../../../gate/presentation/bloc/auth_gate_bloc.dart';
import '../../../gate/presentation/bloc/auth_gate_state.dart';
import '../bloc/verification_pending_bloc.dart';
import '../bloc/verification_pending_event.dart';
import '../bloc/verification_pending_state.dart';

/// A girl waiting for the LUVZY team's verification. She can check again,
/// accept the Host Terms when they are due, contact support, read the
/// guidelines and FAQ, delete her account or sign out.
class VerificationPendingPage extends StatelessWidget {
  const VerificationPendingPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final account = context.select<AuthGateBloc, Account?>(
      (gate) => gate.state.account,
    );
    final name = account?.name.trim() ?? '';
    final firstName = name.isEmpty ? name : name.split(RegExp(r'\s+')).first;
    return Scaffold(
      body: SafeArea(
        child: BlocConsumer<VerificationPendingBloc, VerificationPendingState>(
          listenWhen: (previous, current) =>
              current is VerificationPendingCheckFailure ||
              current is VerificationPendingSignOutRefused,
          listener: (context, state) {
            if (state is VerificationPendingCheckFailure) {
              AppToast.error(context, l10n.failureMessage(state.failure));
            } else if (state is VerificationPendingSignOutRefused) {
              AppToast.error(context, l10n.signOutInCallToast);
            }
          },
          builder: (context, state) {
            final checking = state is VerificationPendingChecking;
            final signingOut = state is VerificationPendingSigningOut;
            final bloc = context.read<VerificationPendingBloc>();
            return PageScroll(
              onRefresh: () async =>
                  bloc.add(const VerificationPendingCheckRequested()),
              children: [
                Center(
                  child: MemberAvatar(
                    name: name,
                    photoUrl: account?.photoUrl,
                    size: 84,
                    border: true,
                  ),
                ),
                const SizedBox(height: 18),
                PageHeading(
                  eyebrow: l10n.authPendingEyebrow,
                  title: l10n.authPendingTitle,
                  subtitle: l10n.authPendingIntro(firstName),
                ),
                if (account?.hostTermsRequired ?? false)
                  _TermsCard(onOpen: () => context.push(AppRoutes.hostTerms))
                else
                  _StatusCard(
                    checking: checking,
                    lastChecked: state.lastChecked,
                    onCheck: checking || signingOut
                        ? null
                        : () => bloc.add(
                            const VerificationPendingCheckRequested(),
                          ),
                  ),
                const SizedBox(height: 12),
                AppOutlineButton(
                  label: signingOut
                      ? l10n.authSigningOut
                      : l10n.authSignOutButton,
                  icon: Icons.logout_rounded,
                  onPressed: signingOut
                      ? null
                      : () => bloc.add(
                          const VerificationPendingSignOutRequested(),
                        ),
                ),
                const SizedBox(height: 26),
                Semantics(
                  header: true,
                  child: Text(
                    l10n.authPendingWhileYouWait,
                    style: Styles.quicksand17Bold,
                  ),
                ),
                const SizedBox(height: 10),
                _LinkTile(
                  icon: Icons.support_agent_rounded,
                  title: l10n.authPendingSupportTitle,
                  message: l10n.authPendingSupportMessage,
                  onTap: () => context.push(AppRoutes.supportRequests),
                ),
                _LinkTile(
                  icon: Icons.verified_user_outlined,
                  title: l10n.authPendingGuidelinesTitle,
                  message: l10n.authPendingGuidelinesMessage,
                  onTap: () => context.push(AppRoutes.guidelines),
                ),
                _LinkTile(
                  icon: Icons.help_outline_rounded,
                  title: l10n.commonNavHelpFaq,
                  message: l10n.authPendingHelpMessage,
                  onTap: () => context.push(AppRoutes.help),
                ),
                _LinkTile(
                  icon: Icons.person_remove_outlined,
                  title: l10n.authPendingDeleteTitle,
                  message: l10n.authPendingDeleteMessage,
                  onTap: () => context.push(AppRoutes.deleteAccount),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.checking,
    required this.lastChecked,
    required this.onCheck,
  });

  final bool checking;
  final DateTime? lastChecked;
  final VoidCallback? onCheck;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final checked = lastChecked;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            liveRegion: true,
            child: Row(
              children: [
                const Icon(Icons.hourglass_top_rounded, color: Palette.gold),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.authPendingStatus,
                        style: Styles.quicksand15Bold,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        checked == null
                            ? l10n.authPendingAutoCheck
                            : '${l10n.authPendingAutoCheck} '
                                  '${l10n.authPendingLastChecked(DateFormat.jm(l10n.localeName).format(checked))}',
                        style: Styles.quicksand12.copyWith(
                          color: colors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          GradientButton(
            label: checking
                ? l10n.authPendingChecking
                : l10n.authPendingCheckNow,
            icon: Icons.refresh_rounded,
            busy: checking,
            onPressed: onCheck,
          ),
        ],
      ),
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

class _LinkTile extends StatelessWidget {
  const _LinkTile({
    required this.icon,
    required this.title,
    required this.message,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String message;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: AppCard(
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Semantics(
        button: true,
        child: Row(
          children: [
            Icon(icon, color: Palette.violet),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Styles.quicksand14Bold),
                  const SizedBox(height: 2),
                  Text(
                    message,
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
