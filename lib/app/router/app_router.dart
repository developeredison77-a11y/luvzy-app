import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/screens/auth_screens.dart';
import '../../features/calls/presentation/screens/calls_screen.dart';
import '../../features/chat/presentation/screens/chat_screens.dart';
import '../../features/discovery/data/discovery_models.dart';
import '../../features/discovery/presentation/screens/discovery_screens.dart';
import '../../features/legal/data/legal_models.dart';
import '../../features/legal/presentation/screens/legal_screens.dart';
import '../../features/profile/presentation/screens/profile_screens.dart';
import '../../features/settings/presentation/screens/settings_screens.dart';
import '../../features/stories/presentation/screens/home_screen.dart';
import '../../features/support/data/support_models.dart';
import '../../features/support/presentation/screens/support_screens.dart';
import '../../features/wallet/presentation/screens/earnings_screen.dart';
import '../../features/wallet/presentation/screens/wallet_screens.dart';
import '../../features/session/session_controller.dart';
import '../../core/constants/app_tokens.dart';
import 'app_routes.dart';
import 'app_shell.dart';

/// Routes a signed-out member may open. Everything else needs a session.
const _publicRoutes = {
  AppRoutes.boot,
  AppRoutes.welcome,
  AppRoutes.login,
  AppRoutes.register,
  AppRoutes.terms,
  AppRoutes.privacy,
  AppRoutes.guidelines,
};

/// Pure routing rule so it can be unit tested: where should [location] go for
/// the given session status? Returns null to stay put.
String? sessionRedirect(SessionStatus status, String location) {
  switch (status) {
    case SessionStatus.unknown:
      return location == AppRoutes.boot ? null : AppRoutes.boot;
    case SessionStatus.authenticated:
      return const {
            AppRoutes.boot,
            AppRoutes.welcome,
            AppRoutes.login,
          }.contains(location)
          ? AppRoutes.home
          : null;
    case SessionStatus.unauthenticated:
      if (location == AppRoutes.boot) return AppRoutes.welcome;
      return _publicRoutes.contains(location) ? null : AppRoutes.welcome;
  }
}

class _SessionRefresh extends ChangeNotifier {
  void notify() => notifyListeners();
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refresh = _SessionRefresh();
  ref.listen<SessionState>(sessionControllerProvider, (previous, next) {
    if (previous?.status != next.status) refresh.notify();
  });
  ref.onDispose(refresh.dispose);
  return GoRouter(
    initialLocation: AppRoutes.boot,
    refreshListenable: refresh,
    redirect: (context, state) => sessionRedirect(
      ref.read(sessionControllerProvider).status,
      state.uri.path,
    ),
    routes: [
      GoRoute(
        path: AppRoutes.boot,
        builder: (context, state) => const _BootScreen(),
      ),
      GoRoute(
        path: AppRoutes.welcome,
        builder: (context, state) => const WelcomeScreen(),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => LoginScreen(
          registrationIntent:
              (state.extra as Map?)?['registrationIntent'] == true,
        ),
      ),
      GoRoute(
        path: AppRoutes.register,
        builder: (context, state) {
          final extra = state.extra is Map ? state.extra as Map : const {};
          return RegisterScreen(
            phone: extra['phone']?.toString(),
            challengeId: extra['challengeId']?.toString(),
            registrationToken: extra['registrationToken']?.toString(),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.setup,
        builder: (context, state) => const SetupScreen(),
      ),
      // Outside the shell: readable signed out (registration links them).
      GoRoute(
        path: AppRoutes.terms,
        builder: (context, state) =>
            const LegalDocumentScreen(document: LegalDocument.terms),
      ),
      GoRoute(
        path: AppRoutes.privacy,
        builder: (context, state) =>
            const LegalDocumentScreen(document: LegalDocument.privacy),
      ),
      GoRoute(
        path: AppRoutes.guidelines,
        builder: (context, state) =>
            const LegalDocumentScreen(document: LegalDocument.guidelines),
      ),
      ShellRoute(
        builder: (context, state, child) => AppShell(child: child),
        routes: [
          GoRoute(
            path: AppRoutes.home,
            builder: (context, state) => const HomeScreen(),
          ),
          GoRoute(
            path: AppRoutes.discover,
            builder: (context, state) => const DiscoverScreen(),
          ),
          GoRoute(
            path: AppRoutes.explore,
            builder: (context, state) => const ExploreScreen(),
          ),
          GoRoute(
            path: '/profile/:id',
            builder: (context, state) => ProfileDetailScreen(
              personId: int.tryParse(state.pathParameters['id'] ?? '') ?? 0,
              seed: state.extra is MemberProfile
                  ? state.extra as MemberProfile
                  : null,
            ),
          ),
          GoRoute(
            path: AppRoutes.likes,
            builder: (context, state) => const LikesScreen(),
          ),
          GoRoute(
            path: AppRoutes.matches,
            builder: (context, state) => const MatchesScreen(),
          ),
          GoRoute(
            path: AppRoutes.chats,
            builder: (context, state) => const ChatsScreen(),
          ),
          GoRoute(
            path: '/chats/:id',
            builder: (context, state) => ChatThreadScreen(
              conversationId:
                  int.tryParse(state.pathParameters['id'] ?? '') ?? 0,
            ),
          ),
          GoRoute(
            path: AppRoutes.calls,
            builder: (context, state) => const CallsScreen(),
          ),
          GoRoute(
            path: AppRoutes.lounge,
            builder: (context, state) => const LoungeScreen(),
          ),
          GoRoute(
            path: AppRoutes.liveCall,
            builder: (context, state) => const CallPreviewScreen(),
          ),
          GoRoute(
            path: '/live-preview',
            builder: (context, state) => const LivePreviewScreen(),
          ),
          GoRoute(
            path: AppRoutes.earnings,
            builder: (context, state) => const EarningsScreen(),
          ),
          GoRoute(
            path: AppRoutes.wallet,
            builder: (context, state) => const WalletScreen(),
          ),
          GoRoute(
            path: AppRoutes.notifications,
            builder: (context, state) => const NotificationsScreen(),
          ),
          GoRoute(
            path: AppRoutes.profile,
            builder: (context, state) => const MyProfileScreen(),
          ),
          GoRoute(
            path: AppRoutes.editProfile,
            builder: (context, state) => const EditProfileScreen(),
          ),
          GoRoute(
            path: AppRoutes.settings,
            builder: (context, state) => const SettingsScreen(),
          ),
          GoRoute(
            path: AppRoutes.safety,
            builder: (context, state) => const SafetyScreen(),
          ),
          GoRoute(
            path: AppRoutes.help,
            builder: (context, state) => const HelpScreen(),
          ),
          GoRoute(
            path: AppRoutes.contactUs,
            builder: (context, state) => const SupportRequestsScreen(),
          ),
          // Before `:reference`, which would otherwise match "new".
          GoRoute(
            path: AppRoutes.newSupportRequest,
            builder: (context, state) => const NewSupportRequestScreen(),
          ),
          GoRoute(
            path: AppRoutes.supportRequest,
            builder: (context, state) => SupportThreadScreen(
              reference: state.pathParameters['reference'] ?? '',
              seed: state.extra is SupportThread
                  ? state.extra as SupportThread
                  : null,
            ),
          ),
        ],
      ),
    ],
  );
});

class _BootScreen extends StatelessWidget {
  const _BootScreen();
  @override
  Widget build(BuildContext context) => const Scaffold(
    backgroundColor: AppTokens.background,
    body: Center(child: CircularProgressIndicator()),
  );
}
