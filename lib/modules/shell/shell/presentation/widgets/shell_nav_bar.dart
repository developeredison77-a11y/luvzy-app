import 'package:flutter/material.dart';

import '../../../../../core/navigation/app_routes.dart';
import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_dimens.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/glass/glass_bar.dart';
import 'shell_nav_icon.dart';
import 'shell_tabs.dart';

/// The bottom navigation: five tabs, the selected one highlighted, the
/// unread-messages count on Chats. Each tab is at least 48 dp tall.
class ShellNavBar extends StatelessWidget {
  const ShellNavBar({
    required this.selected,
    required this.unreadChats,
    required this.onSelected,
    this.showEarnings = false,
    this.showDiscover = true,
    this.homeStyle = false,
    super.key,
  });

  /// Index into [shellTabs], or -1 when no tab is selected.
  final int selected;
  final int unreadChats;
  final ValueChanged<String> onSelected;

  /// The Earnings tab is for hosts only; it stays hidden while the role is
  /// unknown.
  final bool showEarnings;

  /// Discover (Explore) is for boys; girls do not get the tab.
  final bool showDiscover;

  /// Kept for the boy Home frame; the bar looks the same everywhere.
  final bool homeStyle;

  @override
  Widget build(BuildContext context) {
    final text = appText;
    final visible = [
      for (var i = 0; i < shellTabs.length; i++)
        if ((showEarnings || shellTabs[i].route != AppRoutes.earnings) &&
            (showDiscover || shellTabs[i].route != AppRoutes.explore))
          i,
    ];
    return GlassBar(
      top: true,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 4, 6, 4),
          child: Row(
            children: [
              for (final i in visible) ...[
                if (i != visible.first) const _NavDivider(),
                Expanded(
                  child: _NavItem(
                    tab: shellTabs[i],
                    label: shellTabs[i].label(text),
                    selected: selected == i,
                    unread: shellTabs[i].badgesChats ? unreadChats : 0,
                    onTap: () => onSelected(shellTabs[i].route),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Thin, faint vertical line between two items.
class _NavDivider extends StatelessWidget {
  const _NavDivider();

  @override
  Widget build(BuildContext context) => const SizedBox(
    width: 1,
    height: 26,
    child: DecoratedBox(decoration: BoxDecoration(color: Glass.hairline)),
  );
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.tab,
    required this.label,
    required this.selected,
    required this.unread,
    required this.onTap,
  });

  final ShellTab tab;
  final String label;
  final bool selected;
  final int unread;
  final VoidCallback onTap;

  /// The short bar under the selected label.
  static const indicatorKey = ValueKey('nav-selected-indicator');

  @override
  Widget build(BuildContext context) {
    final color = selected ? Palette.violet : Glass.navLabel;
    return Semantics(
      button: true,
      selected: selected,
      label: unread > 0 ? '$label, ${appText.chatListUnread(unread)}' : label,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppDimens.minTapTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Badge(
                  isLabelVisible: unread > 0,
                  label: Text('$unread'),
                  child: ShellNavIcon(
                    route: tab.route,
                    icon: tab.icon,
                    selected: selected,
                  ),
                ),
                const SizedBox(height: 4),
                // Shrinks (rather than overflows) on narrow bars and at large
                // text sizes.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: Styles.quicksandDynamic(
                      size: 13.5,
                      weight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: color,
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                _Indicator(selected: selected),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A short 20 x 3 brand-gradient bar under the selected label. An
/// unselected item keeps the same (empty) space, so the bar never changes
/// height.
class _Indicator extends StatelessWidget {
  const _Indicator({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 3,
    child: selected
        // A real 20 x 3 bar: an empty box inside a Flexible collapses to zero
        // width and leaves only the glow. Shrinks on very narrow tabs.
        ? Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints.tightFor(width: 20, height: 3),
              child: DecoratedBox(
                key: _NavItem.indicatorKey,
                decoration: BoxDecoration(
                  gradient: Palette.gradient,
                  borderRadius: BorderRadius.circular(1.5),
                ),
              ),
            ),
          )
        : null,
  );
}
