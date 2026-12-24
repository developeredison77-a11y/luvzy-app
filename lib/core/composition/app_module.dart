import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../navigation/app_navigator.dart';
import 'session_hooks.dart';

/// One feature module's contribution to the app. Modules are listed once in
/// `lib/modules/modules.dart`; the app, router and service locator are built
/// from that list, so core code never imports a feature.
///
/// Every member has a no-op default; override only what the module needs.
abstract class AppModule {
  const AppModule();

  /// Registers the module's data sources, repositories, use cases (lazy
  /// singletons) and blocs (factories; app-scoped blocs as lazy singletons).
  void register(GetIt sl) {}

  /// Top-level routes (full-screen pages outside the shell).
  List<RouteBase> routes() => const [];

  /// Routes shown inside the signed-in shell (bottom navigation, header).
  List<RouteBase> shellRoutes() => const [];

  /// The shell that hosts every module's [shellRoutes]. Only the shell module
  /// returns one; the first non-null result is used.
  RouteBase? shell(List<RouteBase> children) => null;

  /// App-scoped blocs provided above the router (for example the auth gate
  /// or the app language). Called once when the app starts.
  List<BlocProvider> rootProviders() => const [];

  /// Wraps everything under the router (for example the incoming-call
  /// overlay or the auth gate listener). Applied in module order, the first
  /// module outermost.
  Widget wrapApp(Widget child, AppNavigator navigator) => child;

  /// A redirect for [state], or null to leave the location alone. The first
  /// module returning non-null wins; returning the current location keeps it
  /// and stops the later modules (a full-screen block that no gate may move).
  String? redirect(BuildContext context, GoRouterState state) => null;

  /// A session started or its gate changed.
  Future<void> onSessionStarted(SessionContext session) async {}

  /// The session ended (sign out, expiry, closed account).
  Future<void> onSessionEnded() async {}
}
