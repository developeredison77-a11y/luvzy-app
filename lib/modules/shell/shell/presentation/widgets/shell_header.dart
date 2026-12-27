import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/navigation/app_routes.dart';
import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_dimens.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_header_base.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/confirm_dialog.dart';
import '../../../../../shared/widgets/member_avatar.dart';
import '../../../../../shared/widgets/skeletons.dart';
import '../bloc/shell_bloc.dart';
import '../bloc/shell_event.dart';
import '../bloc/shell_state.dart';

/// The header of every shell page: the wordmark, then the girl's presence
/// switch or the boy's coin balance, the notifications bell with its unread
/// count and the member's avatar.
class ShellHeader extends StatelessWidget {
  const ShellHeader({
    required this.state,
    this.homeStyle = false,
    this.placeholderRole,
    super.key,
  });

  final ShellState state;

  /// The boy Home look: the balance becomes a compact surface pill and the
  /// actions are evenly spaced. Text and destinations are unchanged.
  final bool homeStyle;

  /// The role (`boy` or `girl`) to draw bone placeholders for while the
  /// profile is still loading: the balance pill or the presence dot, and the
  /// avatar. Null shows only what needs no profile.
  final String? placeholderRole;

  @override
  Widget build(BuildContext context) {
    final text = appText;
    final current = state;
    final ready = current is ShellReady ? current : null;
    final bones = current is ShellInitial ? placeholderRole : null;
    final unread = switch (current) {
      ShellReady() => current.unreadNotifications,
      ShellInitial() => current.unreadNotifications,
    };
    final header = AppHeaderBase(
      onLogoTap: () => context.go(AppRoutes.home),
      actions: [
        if (bones == 'girl')
          const _PresenceDotPlaceholder(
            key: ValueKey('shell-presence-placeholder'),
          ),
        if (bones == 'boy')
          const _BalancePlaceholder(key: ValueKey('shell-balance-placeholder')),
        if (ready != null && ready.isGirl)
          _PresenceDot(
            online: ready.online,
            busy: ready.presenceBusy,
            locked: ready.presenceLocked,
            onToggle: () => context.read<ShellBloc>().add(
              ShellPresenceToggled(!ready.online),
            ),
          ),
        if (ready != null && !ready.isGirl)
          _BalanceChip(
            balance: ready.balance,
            onTap: () => context.push(AppRoutes.wallet),
            pill: homeStyle,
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
              child: bones != null
                  ? const SkeletonBones(
                      key: ValueKey('shell-avatar-placeholder'),
                      color: Skeletons.raisedBone,
                      child: SkeletonCircle(size: 36),
                    )
                  : MemberAvatar(
                      name: ready?.name ?? '',
                      photoUrl: ready?.photoUrl,
                      size: 36,
                    ),
            ),
          ),
        ),
      ],
    );
    if (!homeStyle) return header;
    // Keep the pill and icons on one line at large text sizes.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: header,
    );
  }
}

/// The girl's presence toggle: a small switch, like the website header. A
/// tap asks to confirm ("Go online?" / "Go offline?") before it changes.
class _PresenceDot extends StatelessWidget {
  const _PresenceDot({
    required this.online,
    required this.busy,
    required this.locked,
    required this.onToggle,
  });

  final bool online;
  final bool busy;
  final bool locked;
  final VoidCallback onToggle;

  Future<void> _confirm(BuildContext context) async {
    final text = appText;
    final goingOnline = !online;
    final ok = await showConfirmDialog(
      context,
      title: goingOnline
          ? text.presenceConfirmOnlineTitle
          : text.presenceConfirmOfflineTitle,
      message: goingOnline
          ? text.presenceConfirmOnlineMessage
          : text.presenceConfirmOfflineMessage,
      confirm: goingOnline
          ? text.presenceConfirmOnlineAction
          : text.presenceConfirmOfflineAction,
    );
    if (ok == true) onToggle();
  }

  @override
  Widget build(BuildContext context) {
    final text = appText;
    final label = online
        ? text.commonPresenceOnline
        : text.commonPresenceOffline;
    return Tooltip(
      message: locked ? text.presenceLockedInCallHint : label,
      child: Semantics(
        button: true,
        toggled: online,
        enabled: !busy,
        label: text.commonPresenceOnline,
        excludeSemantics: true,
        child: InkWell(
          onTap: busy
              ? null
              : locked
              ? () => AppToast.info(context, text.presenceLockedInCallToast)
              : () => _confirm(context),
          customBorder: const StadiumBorder(),
          child: SizedBox(
            width: AppDimens.minTapTarget,
            height: AppDimens.minTapTarget,
            child: Center(
              child: _MiniSwitch(on: online, dim: busy || locked),
            ),
          ),
        ),
      ),
    );
  }
}

/// The small presence switch: green track with the knob on
/// the end side when online, muted track with the knob on the start side
/// when offline.
class _MiniSwitch extends StatelessWidget {
  const _MiniSwitch({required this.on, required this.dim});

  final bool on;
  final bool dim;

  @override
  Widget build(BuildContext context) {
    const width = 34.0;
    const height = 20.0;
    const knob = 14.0;
    final track = on ? Palette.good : Palette.violet.withValues(alpha: .35);
    return Opacity(
      opacity: dim ? .55 : 1,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: width,
        height: height,
        padding: const EdgeInsets.all((height - knob) / 2),
        decoration: BoxDecoration(
          color: track,
          borderRadius: BorderRadius.circular(height / 2),
        ),
        child: AnimatedAlign(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          alignment: on
              ? AlignmentDirectional.centerEnd
              : AlignmentDirectional.centerStart,
          child: Container(
            width: knob,
            height: knob,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ),
    );
  }
}

/// The girl's presence dot while the profile loads: a 12 dp bone in the same
/// 48 dp box as the real button.
class _PresenceDotPlaceholder extends StatelessWidget {
  const _PresenceDotPlaceholder({super.key});

  @override
  Widget build(BuildContext context) => const ExcludeSemantics(
    child: IgnorePointer(
      child: SizedBox.square(
        dimension: AppDimens.minTapTarget,
        child: Center(
          child: SkeletonBones(
            color: Skeletons.raisedBone,
            child: SkeletonCircle(size: 12),
          ),
        ),
      ),
    ),
  );
}

/// The boy's balance pill while the profile loads: the same pill, with a
/// bone for the coin and one for the amount. Not tappable.
class _BalancePlaceholder extends StatelessWidget {
  const _BalancePlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    final label = Text(
      '🪙 —',
      maxLines: 1,
      style: Styles.quicksand13Bold.copyWith(color: Palette.gold),
    );
    return Flexible(
      flex: 1000,
      child: Align(
        alignment: Alignment.centerRight,
        child: ExcludeSemantics(
          child: IgnorePointer(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppDimens.minTapTarget,
                minWidth: AppDimens.minTapTarget,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Center(
                  widthFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Glass.fieldFill,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Glass.border),
                    ),
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(
                        start: 8,
                        end: 4,
                        top: 4,
                        bottom: 4,
                      ),
                      // Same Plus slot as the real pill, so nothing moves
                      // when the balance arrives.
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // The real label sets the height; the bones sit on it.
                          ConstrainedBox(
                            constraints: const BoxConstraints(minWidth: 40),
                            child: Stack(
                              children: [
                                Opacity(opacity: 0, child: label),
                                const Positioned.fill(
                                  child: SkeletonBones(
                                    color: Skeletons.raisedBone,
                                    child: Row(
                                      children: [
                                        SkeletonCircle(size: 14),
                                        SizedBox(width: 6),
                                        Expanded(
                                          child: Center(
                                            child: SkeletonLine(height: 8),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          const SkeletonBones(
                            color: Skeletons.raisedBone,
                            child: SkeletonCircle(size: _BuyCoinsPlus.size),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The small violet Plus beside the boy's coin balance: it shows that a tap
/// buys coins. Drawn only; the balance chip around it handles the tap.
class _BuyCoinsPlus extends StatelessWidget {
  const _BuyCoinsPlus();

  static const double size = 24;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('shell-buy-coins-plus'),
      width: size,
      height: size,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: Palette.gradient,
      ),
      child: const Icon(Icons.add_rounded, size: 16, color: Palette.white),
    );
  }
}

class _BalanceChip extends StatelessWidget {
  const _BalanceChip({
    required this.balance,
    required this.onTap,
    this.pill = false,
  });

  /// Null while the server's balance is unknown.
  final int? balance;
  final VoidCallback onTap;

  /// Boy Home look: dark rounded surface behind the coin and amount.
  final bool pill;

  @override
  Widget build(BuildContext context) {
    final shown = balance == null ? '—' : '$balance';
    final label = Text(
      '🪙 $shown',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Styles.quicksand13Bold.copyWith(color: Palette.gold),
    );
    // The balance and its Plus open the same page (Buy coins), so they share
    // one tap target instead of two buttons side by side.
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(child: label),
        const SizedBox(width: 6),
        const _BuyCoinsPlus(),
      ],
    );
    final chip = Semantics(
      button: true,
      label:
          '${appText.homeBalanceTitle}: $shown, ${appText.settingsLinkWalletTitle}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(pill ? 24 : 18),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: AppDimens.minTapTarget,
            minWidth: pill ? AppDimens.minTapTarget : 0,
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: pill ? 4 : 8),
            child: Center(
              // The chip hugs its content, so the slot's Align can place it
              // next to the bell.
              widthFactor: 1,
              child: pill
                  ? DecoratedBox(
                      decoration: BoxDecoration(
                        color: Glass.fieldFill,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: Glass.border),
                      ),
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(
                          start: 8,
                          end: 4,
                          top: 4,
                          bottom: 4,
                        ),
                        child: content,
                      ),
                    )
                  : content,
            ),
          ),
        ),
      ),
    );
    // The chip (pill or plain) may shrink (ellipsis) rather than overflow the
    // header row on a small phone. A large flex so the header's Spacer does
    // not take half the room. Right-aligned inside its slot, next to the bell.
    return Flexible(
      flex: 1000,
      child: Align(alignment: Alignment.centerRight, child: chip),
    );
  }
}
