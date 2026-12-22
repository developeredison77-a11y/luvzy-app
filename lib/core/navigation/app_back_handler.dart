import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../shared/widgets/app_toast.dart';
import '../text/text.dart';
import 'app_routes.dart';

/// Screens that must swallow the system Back button while they are on
/// top (for example the ring overlay, which is not a route). Each check
/// returns true while Back must do nothing.
class AppBackBlockers {
  final _checks = <bool Function()>{};

  /// Registers [check]; call the returned function to remove it.
  VoidCallback add(bool Function() check) {
    _checks.add(check);
    return () => _checks.remove(check);
  }

  bool get blocked => _checks.any((check) => check());

  final _exitHooks = <bool Function()>{};

  /// Registers [hook], asked when Back would otherwise arm or perform the
  /// exit at a root screen. It returns true to hold the exit (for example
  /// while a call is active, after bringing the call screen back); call the
  /// returned function to remove it.
  VoidCallback addExitHook(bool Function() hook) {
    _exitHooks.add(hook);
    return () => _exitHooks.remove(hook);
  }

  /// Asks every exit hook (all of them run) and is true when one holds.
  bool get exitHeld {
    var held = false;
    for (final hook in List.of(_exitHooks)) {
      if (hook()) held = true;
    }
    return held;
  }
}

/// The one handler for the Android system Back button, Facebook style.
///
/// In order: a blocker swallows Back; anything the router can pop (dialogs,
/// sheets, pushed pages, a page's own `PopScope`) pops; away from Home, Back
/// goes Home; on Home (or a start screen) the first Back asks to press again
/// and a second one within [exitWindow] closes the app.
class AppBackHandler extends StatefulWidget {
  const AppBackHandler({
    required this.router,
    required this.navigatorKey,
    required this.child,
    this.blockers,
    this.exitWindow = const Duration(seconds: 2),
    this.exitApp = _systemExit,
    super.key,
  });

  final GoRouter router;
  final GlobalKey<NavigatorState> navigatorKey;
  final AppBackBlockers? blockers;
  final Duration exitWindow;

  /// Closes the app; replaceable in tests.
  final Future<void> Function() exitApp;
  final Widget child;

  static Future<void> _systemExit() => SystemNavigator.pop();

  /// Keeps Flutter in charge of Android Back. The framework default tells
  /// Android "Flutter can handle Back" only while something can pop, so on
  /// Home, shell tabs and `go`-opened pages Android 16 (predictive back)
  /// handles Back itself and closes the app without asking [AppBackHandler].
  /// Wire to `MaterialApp.router(onNavigationNotification: ...)`.
  static bool onNavigationNotification(NavigationNotification notification) {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    // Same guard as the framework default: not while the app is not ready.
    if (lifecycle == null || lifecycle == AppLifecycleState.detached) {
      return true;
    }
    SystemNavigator.setFrameworkHandlesBack(true);
    return true;
  }

  /// Locations where Back exits instead of going Home: Home itself and the
  /// signed-out start screens, which sit at the bottom of their own stack.
  static const rootLocations = {
    AppRoutes.home,
    AppRoutes.boot,
    AppRoutes.welcome,
    AppRoutes.login,
    AppRoutes.otp,
    AppRoutes.phoneLink,
    AppRoutes.phoneLinkOtp,
    AppRoutes.register,
    AppRoutes.setup,
    AppRoutes.verificationPending,
    AppRoutes.accountDeactivated,
    AppRoutes.accountUnverified,
  };

  @override
  State<AppBackHandler> createState() => _AppBackHandlerState();
}

class _AppBackHandlerState extends State<AppBackHandler>
    with WidgetsBindingObserver {
  Timer? _exitTimer;

  @override
  void initState() {
    super.initState();
    // Registered before the router's own observer, so this one decides.
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _exitTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Re-assert after returning to the app, in case the engine flag was
    // reset while it was away.
    if (state == AppLifecycleState.resumed) {
      SystemNavigator.setFrameworkHandlesBack(true);
    }
  }

  @override
  Future<bool> didPopRoute() async {
    if (widget.blockers?.blocked ?? false) return true;
    if (await widget.router.routerDelegate.popRoute()) return true;
    final location = widget.router.routerDelegate.currentConfiguration.uri.path;
    if (!AppBackHandler.rootLocations.contains(location)) {
      widget.router.go(AppRoutes.home);
      return true;
    }
    // Back never leaves the app while a call is active.
    if (widget.blockers?.exitHeld ?? false) {
      _exitTimer?.cancel();
      return true;
    }
    if (_exitTimer?.isActive ?? false) {
      _exitTimer?.cancel();
      await widget.exitApp();
      return true;
    }
    _exitTimer = Timer(widget.exitWindow, () {});
    _toast();
    return true;
  }

  void _toast() {
    final overlay = widget.navigatorKey.currentState?.overlay;
    if (overlay == null || !overlay.mounted) return;
    BuildContext? inside;
    overlay.context.visitChildElements((child) => inside ??= child);
    final context = inside;
    if (context != null) AppToast.info(context, appText.commonBackExitHint);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
