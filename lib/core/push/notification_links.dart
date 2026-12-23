import '../navigation/app_routes.dart';

/// Where a notification link leads inside the app.
class NotificationDestination {
  const NotificationDestination(this.path, {this.parent, this.shell = false});

  /// The route to open.
  final String path;

  /// A route to put underneath [path] so Back has somewhere to go (a chat
  /// or a profile opened from a notification); null opens [path] alone.
  final String? parent;

  /// True when [path] is a ShellRoute child (Home, Calls, Chats). Pushing one
  /// over a full-screen page duplicates the shell page key, so it is never
  /// pushed over the live call page.
  final bool shell;
}

/// Turns a notification's `link` (a server-sent app path such as
/// `/chats/12`) into an internal route. Only the paths the backend may send
/// are accepted (`NotificationPushPayload::LINK_PATTERN`); anything else,
/// including an empty link, leads to the inbox. Pure: unit tested.
abstract final class NotificationLinks {
  /// The whole whitelist, as the server sends the paths.
  static const whitelist = <String>[
    '/home',
    '/calls',
    '/wallet',
    '/earnings',
    '/notifications',
    '/settings',
    '/host-plans',
    '/spotlight',
    '/referrals',
    '/chats',
    '/chats/{id}',
    '/profile/{id}',
  ];

  static const _fixed = <String, String>{
    '/home': AppRoutes.home,
    '/calls': AppRoutes.calls,
    '/wallet': AppRoutes.wallet,
    '/earnings': AppRoutes.earnings,
    '/notifications': AppRoutes.notifications,
    '/settings': AppRoutes.settings,
    '/host-plans': AppRoutes.hostPlans,
    '/spotlight': AppRoutes.spotlight,
    '/referrals': AppRoutes.referrals,
    '/chats': AppRoutes.chats,
  };

  static const _shell = <String>{
    AppRoutes.home,
    AppRoutes.calls,
    AppRoutes.chats,
  };

  static final _id = RegExp(r'^\d{1,12}$');

  static NotificationDestination resolve(String? link) =>
      tryResolve(link) ??
      const NotificationDestination(AppRoutes.notifications);

  /// Like [resolve], but null when [link] is absent or not on the whitelist
  /// (the caller then does not navigate at all).
  static NotificationDestination? tryResolve(String? link) {
    final value = link?.trim() ?? '';
    // A bare path only: no scheme, host, query, fragment or traversal.
    if (!value.startsWith('/') || value.startsWith('//')) return null;
    final fixed = _fixed[value];
    if (fixed != null) {
      return NotificationDestination(fixed, shell: _shell.contains(fixed));
    }
    final parts = value.split('/');
    if (parts.length == 3 && _id.hasMatch(parts[2])) {
      switch (parts[1]) {
        case 'chats':
          return NotificationDestination(
            AppRoutes.threadFor(parts[2]),
            parent: AppRoutes.home,
          );
        case 'profile':
          return NotificationDestination(
            // Full-screen route: the shell profile would open underneath
            // the full-screen inbox / chat pages.
            AppRoutes.memberProfileFullFor(parts[2]),
            parent: AppRoutes.home,
          );
      }
    }
    return null;
  }
}
