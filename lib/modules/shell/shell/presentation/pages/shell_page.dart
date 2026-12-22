import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/hero_call_anchor.dart';
import '../../../../../shared/widgets/tab_reselect_scope.dart';
import '../../../../calls/call_alerts/presentation/widgets/ring_device_required_dialog.dart';
import '../../../../calls/random/presentation/sticky_random_call_button.dart';
import '../../../../profile/domain/usecases/set_presence.dart';
import '../bloc/shell_bloc.dart';
import '../bloc/shell_event.dart';
import '../bloc/shell_state.dart';
import '../widgets/shell_header.dart';
import '../widgets/shell_nav_bar.dart';
import '../widgets/shell_tabs.dart';

/// The signed-in frame: header on top, the current tab's page ([child]) and
/// the bottom navigation. [location] is the router's current path.
///
/// A boy's navigation carries the Random Call button raised in its middle,
/// on every page that shows the navigation; it hides only while the
/// keyboard is open. Girls get the flat bar without it.
class ShellPage extends StatefulWidget {
  const ShellPage({
    required this.location,
    required this.child,
    this.roleHint,
    super.key,
  });

  final String location;
  final Widget child;

  /// The signed-in account's role (`boy` or `girl`) from the auth gate, known
  /// before the profile loads. It fixes the frame (navigation, Random Call
  /// button, and on Home the header) and draws bone placeholders while the
  /// profile is still loading. Null leaves the frame neutral until then.
  final String? roleHint;

  @override
  State<ShellPage> createState() => _ShellPageState();
}

class _ShellPageState extends State<ShellPage> {
  /// Written by the Home hero's Start Random Call anchor; kept so the anchor
  /// has its scope. The bar's button no longer hides for it.
  final ValueNotifier<bool> _heroInView = ValueNotifier(false);

  /// Bumped when Home is tapped while Home is showing.
  final ValueNotifier<int> _homeReselects = ValueNotifier(0);

  @override
  void dispose() {
    // After the hero anchor's own post-frame reset (it registers first).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _heroInView.dispose();
      _homeReselects.dispose();
    });
    super.dispose();
  }

  String get location => widget.location;
  Widget get child => widget.child;
  String? get roleHint => widget.roleHint;

  @override
  Widget build(BuildContext context) => BlocConsumer<ShellBloc, ShellState>(
    listenWhen: (previous, next) =>
        next is ShellPresenceFailed ||
        next is ShellPresenceChanged ||
        next is ShellAutoOffline,
    listener: (context, state) {
      if (state is ShellPresenceFailed) {
        final bloc = context.read<ShellBloc>();
        ringDeviceRetryFailed(bloc, state.failure);
        void toast() =>
            AppToast.error(context, appText.failureMessage(state.failure));
        if (state.failure.code == SetPresence.ringDeviceRequired) {
          handleRingDeviceRequired(
            context,
            bloc,
            state.failure,
            retry: () => bloc.add(const ShellPresenceToggled(true)),
            fallback: toast,
          );
        } else {
          toast();
        }
      } else if (state is ShellAutoOffline) {
        AppToast.info(context, appText.commonToastAutoOffline);
      } else if (state is ShellPresenceChanged) {
        ringDeviceRetryDone(context.read<ShellBloc>());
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
      // Until the profile arrives the frame follows the hinted role, so the
      // navigation (with or without the raised button) never changes height
      // when the profile lands.
      final frameRole = role ?? roleHint;
      final loading = state is ShellInitial && roleHint != null;
      // Home also draws its header as bones meanwhile.
      final placeholders = loading && onHome;
      // Read above the Scaffold, which consumes the keyboard inset.
      final keyboardHidden = MediaQuery.viewInsetsOf(context).bottom == 0;
      final boy = frameRole == 'boy';
      return Scaffold(
        backgroundColor: AppColors.of(context).background,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              ShellHeader(
                state: state,
                homeStyle: boy && onHome,
                placeholderRole: placeholders ? roleHint : null,
              ),
              Expanded(
                // The navigation (with the raised button) sits below the
                // body, so pages need no extra bottom room for it.
                child: Builder(
                  builder: (context) => MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      padding: MediaQuery.paddingOf(
                        context,
                      ).copyWith(bottom: 0),
                    ),
                    child: TabReselectScope(
                      homeReselects: _homeReselects,
                      child: HeroCallScope(notifier: _heroInView, child: child),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: ShellNavBar(
          selected: selectedShellTab(location),
          onSelected: (route) {
            if (route == AppRoutes.home && location == AppRoutes.home) {
              _homeReselects.value++;
            }
            context.go(route);
          },
          showEarnings: frameRole == 'girl',
          showDiscover: frameRole != 'girl',
          center: boy
              ? StickyRandomCallButton(
                  visible: keyboardHidden,
                  placeholder: loading,
                  readRole: () => role,
                )
              : null,
        ),
      );
    },
  );
}
