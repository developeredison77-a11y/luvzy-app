import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../../core/navigation/app_routes.dart';
import '../../../../../core/text/text.dart';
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
import '../bloc/account_locked_bloc.dart';
import '../bloc/account_locked_event.dart';
import '../bloc/account_locked_state.dart';

/// One row of the "While you wait" list.
class LockedLinkTile extends StatelessWidget {
  const LockedLinkTile({
    required this.icon,
    required this.title,
    required this.message,
    required this.onTap,
    super.key,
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

/// The shared layout of the deactivated and unverified pages; it mirrors the
/// verification waiting page (avatar, heading, status card, sign out, link
/// tiles) and adds a prominent "Contact us" card. Needs an
/// [AccountLockedBloc] and the [AuthGateBloc] above it.
class LockedAccountView extends StatelessWidget {
  const LockedAccountView({
    required this.title,
    required this.intro,
    required this.statusTitle,
    required this.statusIcon,
    required this.tiles,
    this.extra,
    super.key,
  });

  final String title;

  /// Builds the sentence under the title from the member's first name.
  final String Function(String firstName) intro;
  final String statusTitle;
  final IconData statusIcon;

  /// The "While you wait" tiles.
  final List<Widget> tiles;

  /// An optional card between the status card and sign out.
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final account = context.select<AuthGateBloc, Account?>(
      (gate) => gate.state.account,
    );
    final name = account?.name.trim() ?? '';
    final firstName = name.isEmpty ? name : name.split(RegExp(r'\s+')).first;
    final extraCard = extra;
    return Scaffold(
      body: SafeArea(
        child: BlocConsumer<AccountLockedBloc, AccountLockedState>(
          listenWhen: (previous, current) =>
              current is AccountLockedCheckFailure ||
              current is AccountLockedSignOutRefused,
          listener: (context, state) {
            if (state is AccountLockedCheckFailure) {
              AppToast.error(context, l10n.failureMessage(state.failure));
            } else if (state is AccountLockedSignOutRefused) {
              AppToast.error(context, l10n.signOutInCallToast);
            }
          },
          builder: (context, state) {
            final checking = state is AccountLockedChecking;
            final signingOut = state is AccountLockedSigningOut;
            final bloc = context.read<AccountLockedBloc>();
            return PageScroll(
              onRefresh: () async =>
                  bloc.add(const AccountLockedCheckRequested()),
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
                  eyebrow: l10n.authLockedEyebrow,
                  title: title,
                  subtitle: intro(firstName),
                ),
                _ContactCard(
                  onContact: () => context.push(AppRoutes.newSupportRequest),
                ),
                const SizedBox(height: 12),
                _StatusCard(
                  title: statusTitle,
                  icon: statusIcon,
                  checking: checking,
                  lastChecked: state.lastChecked,
                  onCheck: checking || signingOut
                      ? null
                      : () => bloc.add(const AccountLockedCheckRequested()),
                ),
                if (extraCard != null) ...[
                  const SizedBox(height: 12),
                  extraCard,
                ],
                const SizedBox(height: 12),
                AppOutlineButton(
                  label: signingOut
                      ? l10n.authSigningOut
                      : l10n.authSignOutButton,
                  icon: Icons.logout_rounded,
                  onPressed: signingOut
                      ? null
                      : () => bloc.add(const AccountLockedSignOutRequested()),
                ),
                const SizedBox(height: 26),
                Semantics(
                  header: true,
                  child: Text(
                    l10n.authLockedNeedHelp,
                    style: Styles.quicksand17Bold,
                  ),
                ),
                const SizedBox(height: 10),
                ...tiles,
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ContactCard extends StatelessWidget {
  const _ContactCard({required this.onContact});

  final VoidCallback onContact;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.support_agent_rounded, color: Palette.violet),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l10n.authLockedContactTitle,
                  style: Styles.quicksand15Bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            l10n.authLockedContactMessage,
            style: Styles.quicksand13.copyWith(
              color: AppColors.of(context).textMuted,
            ),
          ),
          const SizedBox(height: 14),
          GradientButton(
            label: l10n.authLockedContactAction,
            icon: Icons.chat_bubble_outline_rounded,
            onPressed: onContact,
          ),
        ],
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.title,
    required this.icon,
    required this.checking,
    required this.lastChecked,
    required this.onCheck,
  });

  final String title;
  final IconData icon;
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
                Icon(icon, color: Palette.gold),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: Styles.quicksand15Bold),
                      const SizedBox(height: 3),
                      Text(
                        checked == null
                            ? l10n.authLockedAutoOpen
                            : '${l10n.authLockedAutoOpen} '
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
          AppOutlineButton(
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
