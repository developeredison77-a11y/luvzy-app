import 'package:flutter/material.dart';

import '../../../../../core/navigation/app_routes.dart';
import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/app_dimens.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import 'shell_tabs.dart';

/// The bottom navigation: five tabs, the selected one highlighted, the
/// unread-messages count on Chats. Each tab is at least 48 dp tall.
class ShellNavBar extends StatelessWidget {
  const ShellNavBar({
    required this.selected,
    required this.unreadChats,
    required this.onSelected,
    this.showEarnings = false,
    super.key,
  });

  /// Index into [shellTabs], or -1 when no tab is selected.
  final int selected;
  final int unreadChats;
  final ValueChanged<String> onSelected;

  /// The Earnings tab is for hosts only; it stays hidden while the role is
  /// unknown.
  final bool showEarnings;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = appText;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.background,
        border: Border(top: BorderSide(color: colors.divider)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 4, 6, 4),
          child: Row(
            children: [
              for (var i = 0; i < shellTabs.length; i++)
                if (showEarnings || shellTabs[i].route != AppRoutes.earnings)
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
          ),
        ),
      ),
    );
  }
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

  @override
  Widget build(BuildContext context) {
    final color = selected ? Palette.violet : AppColors.of(context).textDim;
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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Badge(
                isLabelVisible: unread > 0,
                label: Text('$unread'),
                child: Icon(tab.icon, size: 22, color: color),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Styles.quicksandDynamic(
                  size: 10,
                  weight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
