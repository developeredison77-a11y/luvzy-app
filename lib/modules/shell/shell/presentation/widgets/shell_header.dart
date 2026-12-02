import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/navigation/app_routes.dart';
import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/app_dimens.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_header_base.dart';
import '../../../../../shared/widgets/member_avatar.dart';
import '../bloc/shell_bloc.dart';
import '../bloc/shell_event.dart';
import '../bloc/shell_state.dart';

/// The header of every shell page: the wordmark, then the girl's presence
/// dot or the boy's coin balance, the notifications bell with its unread
/// count and the member's avatar.
class ShellHeader extends StatelessWidget {
  const ShellHeader({required this.state, super.key});

  final ShellState state;

  @override
  Widget build(BuildContext context) {
    final text = appText;
    final current = state;
    final ready = current is ShellReady ? current : null;
    final unread = switch (current) {
      ShellReady() => current.unreadNotifications,
      ShellInitial() => current.unreadNotifications,
    };
    return AppHeaderBase(
      onLogoTap: () => context.go(AppRoutes.home),
      actions: [
        if (ready != null && ready.isGirl)
          _PresenceDot(
            online: ready.online,
            busy: ready.presenceBusy,
            onToggle: () => context.read<ShellBloc>().add(
              ShellPresenceToggled(!ready.online),
            ),
          ),
        if (ready != null && !ready.isGirl)
          _BalanceChip(
            balance: ready.balance,
            onTap: () => context.push(AppRoutes.wallet),
          ),
        IconButton(
          onPressed: () => context.push(AppRoutes.notifications),
          tooltip: unread > 0
              ? '${text.commonNavNotifications}, ${text.chatListUnread(unread)}'
              : text.commonNavNotifications,
          icon: Badge(
            isLabelVisible: unread > 0,
            label: Text('$unread'),
            child: const Icon(Icons.notifications_none_rounded),
          ),
        ),
        // Always reachable: My profile leads to Settings and sign out, even
        // while the profile is still loading or failed to load.
        Semantics(
          button: true,
          label: text.commonNavMyProfile,
          excludeSemantics: true,
          child: InkWell(
            onTap: () => context.go(AppRoutes.myProfile),
            borderRadius: BorderRadius.circular(30),
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: MemberAvatar(
                name: ready?.name ?? '',
                photoUrl: ready?.photoUrl,
                size: 36,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PresenceDot extends StatelessWidget {
  const _PresenceDot({
    required this.online,
    required this.busy,
    required this.onToggle,
  });

  final bool online;
  final bool busy;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final text = appText;
    return IconButton(
      onPressed: busy ? null : onToggle,
      tooltip: online ? text.commonPresenceOnline : text.commonPresenceOffline,
      icon: Icon(
        Icons.circle,
        size: 12,
        color: online ? Palette.good : AppColors.of(context).textDim,
      ),
    );
  }
}

class _BalanceChip extends StatelessWidget {
  const _BalanceChip({required this.balance, required this.onTap});

  /// Null while the server's balance is unknown.
  final int? balance;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final shown = balance == null ? '—' : '$balance';
    return Semantics(
      button: true,
      label: '${appText.homeBalanceTitle}: $shown',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppDimens.minTapTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Center(
              child: Text(
                '🪙 $shown',
                style: Styles.quicksand13Bold.copyWith(color: Palette.gold),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
