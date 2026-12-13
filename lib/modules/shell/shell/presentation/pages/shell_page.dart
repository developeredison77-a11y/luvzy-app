import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/navigation/app_routes.dart';
import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../calls/random/presentation/sticky_random_call_button.dart';
import '../bloc/shell_bloc.dart';
import '../bloc/shell_state.dart';
import '../widgets/shell_header.dart';
import '../widgets/shell_nav_bar.dart';
import '../widgets/shell_tabs.dart';

/// Shell pages where the sticky random-call button floats: the tabs that
/// browse people and the member's own profile. Not Calls (it has its own
/// Find button), forms (edit profile) or a single conversation.
bool showsStickyRandomCall(String location) => const {
  AppRoutes.home,
  AppRoutes.explore,
  AppRoutes.online,
  AppRoutes.likes,
  AppRoutes.matches,
  AppRoutes.chats,
  AppRoutes.myProfile,
}.contains(location);

/// Bottom reserve for the round sticky button (12 offset, the circle and its
/// label, 16 clearance) and the height of the fade behind it.
double _stickyReserve(BuildContext context) =>
    12 + roundRandomCallHeight(context) + 16;

/// The signed-in frame: header on top, the current tab's page ([child]) and
/// the bottom navigation. [location] is the router's current path.
class ShellPage extends StatelessWidget {
  const ShellPage({
    required this.location,
    required this.child,
    this.roleHint,
    super.key,
  });

  final String location;
  final Widget child;

  /// The signed-in account's role (`boy` or `girl`) from the auth gate, known
  /// before the profile loads. On Home it fixes the frame (header, sticky
  /// button, navigation) and draws bone placeholders while the profile is
  /// still loading. Null leaves the frame neutral until then.
  final String? roleHint;

  @override
  Widget build(BuildContext context) => BlocConsumer<ShellBloc, ShellState>(
    listenWhen: (previous, next) =>
        next is ShellPresenceFailed || next is ShellPresenceChanged,
    listener: (context, state) {
      if (state is ShellPresenceFailed) {
        AppToast.error(context, appText.failureMessage(state.failure));
      } else if (state is ShellPresenceChanged) {
        AppToast.success(
          context,
          state.online
              ? appText.commonToastPresenceOnline
              : appText.commonToastPresenceOffline,
        );
      }
    },
    builder: (context, state) {
      final role = state is ShellReady ? state.role : null;
      final onHome = location == AppRoutes.home;
      // Until the profile arrives, Home draws the frame for the hinted role.
      final frameRole = role ?? (onHome ? roleHint : null);
      final placeholders = state is ShellInitial && onHome && roleHint != null;
      // Read above the Scaffold, which consumes the keyboard inset.
      final keyboardHidden = MediaQuery.viewInsetsOf(context).bottom == 0;
      final sticky =
          frameRole == 'boy' &&
          keyboardHidden &&
          showsStickyRandomCall(location);
      // The boy's Home gets the redesigned frame: styled header and nav bar.
      // The round sticky button is the same on every page that shows it.
      final boyHome = frameRole == 'boy' && onHome;
      return Scaffold(
        backgroundColor: AppColors.of(context).background,
        body: SafeArea(
          bottom: false,
          child: Stack(
            children: [
              Column(
                children: [
                  ShellHeader(
                    state: state,
                    homeStyle: boyHome,
                    placeholderRole: placeholders ? roleHint : null,
                  ),
                  Expanded(
                    // Pages scrolling under the button read this bottom
                    // padding (see PageScroll) to keep their last item clear.
                    child: Builder(
                      builder: (context) => MediaQuery(
                        data: MediaQuery.of(context).copyWith(
                          padding: MediaQuery.paddingOf(context).copyWith(
                            bottom: sticky ? _stickyReserve(context) : 0,
                          ),
                        ),
                        child: child,
                      ),
                    ),
                  ),
                ],
              ),
              if (sticky)
                // Content fades out under the round button instead of a hard
                // cut. Never takes taps.
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: _stickyReserve(context) + 16,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        // Solid from about the circle's middle down, so the
                        // label never sits on top of page content.
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: const [0, .58],
                          colors: [
                            AppColors.of(
                              context,
                            ).background.withValues(alpha: 0),
                            AppColors.of(context).background,
                          ],
                        ),
                      ),
                    ),
                  ),
                )
              else
                const SizedBox.shrink(),
              Positioned(
                left: 0,
                right: 0,
                bottom: 12,
                child: Center(
                  child: StickyRandomCallButton(
                    visible: sticky,
                    placeholder: placeholders,
                    readRole: () => role,
                  ),
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: ShellNavBar(
          selected: selectedShellTab(location),
          unreadChats: state is ShellReady ? state.unreadChats : 0,
          onSelected: context.go,
          showEarnings: frameRole == 'girl',
          showDiscover: frameRole != 'girl',
          homeStyle: boyHome,
        ),
      );
    },
  );
}
