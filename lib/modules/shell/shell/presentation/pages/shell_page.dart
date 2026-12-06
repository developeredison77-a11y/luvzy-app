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
  AppRoutes.discover,
  AppRoutes.explore,
  AppRoutes.online,
  AppRoutes.likes,
  AppRoutes.matches,
  AppRoutes.chats,
  AppRoutes.myProfile,
}.contains(location);

/// The signed-in frame: header on top, the current tab's page ([child]) and
/// the bottom navigation. [location] is the router's current path.
class ShellPage extends StatelessWidget {
  const ShellPage({required this.location, required this.child, super.key});

  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context) => BlocConsumer<ShellBloc, ShellState>(
    listenWhen: (previous, next) => next is ShellPresenceFailed,
    listener: (context, state) {
      if (state is ShellPresenceFailed) {
        AppToast.error(context, appText.failureMessage(state.failure));
      }
    },
    builder: (context, state) {
      final role = state is ShellReady ? state.role : null;
      // Read above the Scaffold, which consumes the keyboard inset.
      final keyboardHidden = MediaQuery.viewInsetsOf(context).bottom == 0;
      final sticky =
          role == 'boy' && keyboardHidden && showsStickyRandomCall(location);
      return Scaffold(
        backgroundColor: AppColors.of(context).background,
        body: SafeArea(
          bottom: false,
          child: Stack(
            children: [
              Column(
                children: [
                  ShellHeader(state: state),
                  Expanded(
                    // Pages scrolling under the button read this bottom
                    // padding (see PageScroll) to keep their last item clear.
                    child: Builder(
                      builder: (context) => MediaQuery(
                        data: MediaQuery.of(context).copyWith(
                          padding: MediaQuery.paddingOf(context).copyWith(
                            bottom: sticky ? stickyRandomCallExtent : 0,
                          ),
                        ),
                        child: child,
                      ),
                    ),
                  ),
                ],
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 12,
                child: Center(
                  child: StickyRandomCallButton(
                    visible: sticky,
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
          showEarnings: role == 'girl',
        ),
      );
    },
  );
}
