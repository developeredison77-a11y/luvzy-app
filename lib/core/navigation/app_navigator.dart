import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../shared/widgets/boot_view.dart';
import '../composition/app_module.dart';
import 'app_back_handler.dart';
import 'app_route_observer.dart';
import 'app_routes.dart';

/// The app's [GoRouter], built from every module's routes. Core never
/// imports a feature: modules contribute routes, the shell, and redirects
/// through [AppModule].
class AppNavigator {
  AppNavigator({
    required List<AppModule> modules,
    GlobalKey<NavigatorState>? navigatorKey,
    String initialLocation = AppRoutes.boot,
  }) : _modules = List.unmodifiable(modules),
       navigatorKey = navigatorKey ?? GlobalKey<NavigatorState>() {
    router = GoRouter(
      navigatorKey: this.navigatorKey,
      initialLocation: initialLocation,
      routes: _routes(),
      redirect: _redirect,
      observers: [appRouteObserver],
    );
  }

  final List<AppModule> _modules;
  final GlobalKey<NavigatorState> navigatorKey;
  late final GoRouter router;

  /// Screens that swallow the system Back button (see [AppBackHandler]).
  final backBlockers = AppBackBlockers();

  /// Re-runs the redirects (call when the auth gate changes).
  void refresh() => router.refresh();

  void go(String location, {Object? extra}) =>
      router.go(location, extra: extra);

  /// Opens [location] on top of the current page.
  void push(String location, {Object? extra}) {
    unawaited(router.push<Object?>(location, extra: extra));
  }

  /// Goes back one page, or to [fallback] when nothing is underneath.
  void back(BuildContext context, {String fallback = AppRoutes.home}) {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      router.go(fallback);
    }
  }

  void dispose() => router.dispose();

  List<RouteBase> _routes() {
    final shellChildren = [
      for (final module in _modules) ...module.shellRoutes(),
    ];
    RouteBase? shell;
    if (shellChildren.isNotEmpty) {
      for (final module in _modules) {
        shell = module.shell(shellChildren);
        if (shell != null) break;
      }
    }
    return [
      GoRoute(
        path: AppRoutes.boot,
        builder: (context, state) => const BootView(),
      ),
      for (final module in _modules) ...module.routes(),
      if (shell != null) shell else ...shellChildren,
    ];
  }

  String? _redirect(BuildContext context, GoRouterState state) {
    for (final module in _modules) {
      final target = module.redirect(context, state);
      // The first answer wins; answering the current location stays put and
      // stops the other modules from moving it.
      if (target != null) {
        return target == state.matchedLocation ? null : target;
      }
    }
    return null;
  }
}
