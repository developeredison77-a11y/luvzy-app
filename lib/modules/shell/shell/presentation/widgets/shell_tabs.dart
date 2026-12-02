import 'package:flutter/material.dart';

import '../../../../../core/navigation/app_routes.dart';
import '../../../../../core/text/text.dart';

/// One bottom-navigation destination.
class ShellTab {
  const ShellTab({
    required this.route,
    required this.icon,
    required this.label,
    this.badgesChats = false,
  });

  final String route;
  final IconData icon;
  final String Function(AppText text) label;

  /// The unread-messages badge shows on this tab.
  final bool badgesChats;
}

/// The bottom navigation, in order.
final List<ShellTab> shellTabs = [
  ShellTab(
    route: AppRoutes.home,
    icon: Icons.home_rounded,
    label: (text) => text.commonNavHome,
  ),
  ShellTab(
    route: AppRoutes.discover,
    icon: Icons.explore_outlined,
    label: (text) => text.commonNavDiscover,
  ),
  ShellTab(
    route: AppRoutes.calls,
    icon: Icons.videocam_outlined,
    label: (text) => text.commonNavCalls,
  ),
  ShellTab(
    route: AppRoutes.chats,
    icon: Icons.chat_bubble_outline_rounded,
    label: (text) => text.commonNavChats,
    badgesChats: true,
  ),
  ShellTab(
    route: AppRoutes.earnings,
    icon: Icons.star_border_rounded,
    label: (text) => text.commonNavEarnings,
  ),
];

/// The index of the tab [location] belongs to, or -1 when none does. A
/// member profile (`/profile/7`) belongs to Discover and a conversation
/// (`/chats/9`) to Chats.
int selectedShellTab(String location) {
  for (var i = 0; i < shellTabs.length; i++) {
    final route = shellTabs[i].route;
    if (location == route ||
        location.startsWith('$route/') ||
        (route == AppRoutes.discover && location.startsWith('/profile/'))) {
      return i;
    }
  }
  return -1;
}
