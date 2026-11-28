import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_tokens.dart';
import '../../core/text/english_text.dart';
import '../../features/auth/presentation/screens/auth_screens.dart';
import '../../features/profile/presentation/state/demo_controller.dart';
import '../widgets/lvz_header.dart';
import 'app_routes.dart';

class AppShell extends ConsumerWidget {
  const AppShell({required this.child, super.key});
  final Widget child;

  /// Route, text key of the label, icon.
  static const _tabs = [
    (AppRoutes.home, 'common.nav.home', Icons.home_rounded),
    (AppRoutes.discover, 'common.nav.discover', Icons.explore_outlined),
    (AppRoutes.calls, 'common.nav.calls', Icons.videocam_outlined),
    (AppRoutes.chats, 'common.nav.chats', Icons.chat_bubble_outline_rounded),
    (AppRoutes.earnings, 'common.nav.earnings', Icons.star_border_rounded),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final demo = ref.watch(demoControllerProvider);
    if (!demo.signedIn) return const WelcomeScreen();
    final location = GoRouterState.of(context).uri.path;
    if (location.startsWith('/call/') || location == '/live-preview') {
      return child;
    }
    final selected = _tabs.indexWhere(
      (tab) =>
          location == tab.$1 ||
          (location.startsWith('/profile/') && tab.$1 == AppRoutes.discover) ||
          (location.startsWith('/chats/') && tab.$1 == AppRoutes.chats) ||
          (location == AppRoutes.lounge && tab.$1 == AppRoutes.calls),
    );
    final l10n = EnglishText.instance;
    return Scaffold(
      backgroundColor: AppTokens.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const LuvzyHeader(),
            Expanded(child: child),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          decoration: const BoxDecoration(
            color: AppTokens.background,
            border: Border(top: BorderSide(color: AppTokens.line)),
          ),
          padding: const EdgeInsets.fromLTRB(6, 7, 6, 4),
          child: Row(
            children: [
              for (var i = 0; i < _tabs.length; i++)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: selected == i,
                    label: l10n.t(_tabs[i].$2),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(15),
                      onTap: () => context.go(_tabs[i].$1),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _tabs[i].$3,
                              size: 22,
                              color: selected == i
                                  ? AppTokens.violet
                                  : AppTokens.dim,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              l10n.t(_tabs[i].$2),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10,
                                color: selected == i
                                    ? AppTokens.violet
                                    : AppTokens.dim,
                                fontWeight: selected == i
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
