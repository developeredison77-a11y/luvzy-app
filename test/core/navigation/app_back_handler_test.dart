import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/composition/app_module.dart';
import 'package:luvzy_app/core/navigation/app_back_handler.dart';
import 'package:luvzy_app/core/navigation/app_navigator.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/shared/widgets/busy_back_guard.dart';

class _Module extends AppModule {
  const _Module();

  @override
  List<RouteBase> routes() => [
    GoRoute(
      path: AppRoutes.settings,
      builder: (_, _) => const Scaffold(body: Text('settings')),
    ),
    GoRoute(
      path: AppRoutes.wallet,
      builder: (_, _) => const BusyBackGuard(
        busy: true,
        child: Scaffold(body: Text('wallet')),
      ),
    ),
    GoRoute(
      path: AppRoutes.welcome,
      builder: (_, _) => const Scaffold(body: Text('welcome')),
    ),
  ];

  @override
  List<RouteBase> shellRoutes() => [
    GoRoute(
      path: AppRoutes.home,
      builder: (_, _) => const Scaffold(body: Text('home')),
    ),
    GoRoute(
      path: AppRoutes.explore,
      builder: (_, _) => const Scaffold(body: Text('explore')),
    ),
  ];

  @override
  RouteBase? shell(List<RouteBase> children) =>
      ShellRoute(builder: (_, _, child) => child, routes: children);
}

class _Rig {
  _Rig(this.navigator);

  final AppNavigator navigator;
  int exits = 0;

  String get location =>
      navigator.router.routerDelegate.currentConfiguration.uri.path;

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pump();
  }
}

Future<_Rig> _pump(
  WidgetTester tester,
  String initial, {
  bool Function()? blocked,
}) async {
  final navigator = AppNavigator(
    modules: const [_Module()],
    initialLocation: initial,
  );
  addTearDown(navigator.dispose);
  final rig = _Rig(navigator);
  if (blocked != null) navigator.backBlockers.add(blocked);
  await tester.pumpWidget(
    MaterialApp.router(
      routerConfig: navigator.router,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: const [Locale('en')],
      builder: (context, child) => AppBackHandler(
        router: navigator.router,
        navigatorKey: navigator.navigatorKey,
        blockers: navigator.backBlockers,
        exitApp: () async => rig.exits++,
        child: child!,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return rig;
}

/// Lets the toast and the exit window run out.
Future<void> _drain(WidgetTester tester) =>
    tester.pump(const Duration(seconds: 5));

void main() {
  testWidgets('a shell page that is not Home goes Home', (tester) async {
    final rig = await _pump(tester, AppRoutes.explore);
    expect(find.text('explore'), findsOneWidget);
    await rig.back(tester);
    await tester.pumpAndSettle();
    expect(rig.location, AppRoutes.home);
    expect(find.text('home'), findsOneWidget);
    expect(rig.exits, 0);
  });

  testWidgets('a top-level page opened with go goes Home', (tester) async {
    final rig = await _pump(tester, AppRoutes.settings);
    await rig.back(tester);
    await tester.pumpAndSettle();
    expect(rig.location, AppRoutes.home);
    expect(rig.exits, 0);
  });

  testWidgets('Home: press back twice within 2 seconds to exit', (
    tester,
  ) async {
    final rig = await _pump(tester, AppRoutes.home);
    await rig.back(tester);
    expect(find.text('Press back again to exit'), findsOneWidget);
    expect(rig.exits, 0);
    await tester.pump(const Duration(milliseconds: 1500));
    await rig.back(tester);
    expect(rig.exits, 1);
    await _drain(tester);
  });

  testWidgets('Home: the exit window resets after 2 seconds', (tester) async {
    final rig = await _pump(tester, AppRoutes.home);
    await rig.back(tester);
    await tester.pump(const Duration(milliseconds: 2100));
    await rig.back(tester);
    expect(rig.exits, 0);
    expect(find.text('Press back again to exit'), findsOneWidget);
    await _drain(tester);
  });

  testWidgets('a signed-out start screen also asks before exiting', (
    tester,
  ) async {
    final rig = await _pump(tester, AppRoutes.welcome);
    await rig.back(tester);
    expect(rig.location, AppRoutes.welcome);
    expect(find.text('Press back again to exit'), findsOneWidget);
    await rig.back(tester);
    expect(rig.exits, 1);
    await _drain(tester);
  });

  testWidgets('a pushed page pops back to what is underneath', (tester) async {
    final rig = await _pump(tester, AppRoutes.home);
    rig.navigator.push(AppRoutes.settings);
    await tester.pumpAndSettle();
    expect(find.text('settings'), findsOneWidget);
    await rig.back(tester);
    await tester.pumpAndSettle();
    expect(rig.location, AppRoutes.home);
    expect(find.text('Press back again to exit'), findsNothing);
    expect(rig.exits, 0);
  });

  testWidgets('a dialog closes before anything else happens', (tester) async {
    final rig = await _pump(tester, AppRoutes.settings);
    final context = rig.navigator.navigatorKey.currentContext!;
    unawaited(
      showDialog<void>(
        context: context,
        builder: (_) => const AlertDialog(title: Text('dialog')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('dialog'), findsOneWidget);
    await rig.back(tester);
    await tester.pumpAndSettle();
    expect(find.text('dialog'), findsNothing);
    expect(rig.location, AppRoutes.settings);
  });

  testWidgets('a bottom sheet closes before anything else happens', (
    tester,
  ) async {
    final rig = await _pump(tester, AppRoutes.explore);
    final context = rig.navigator.navigatorKey.currentContext!;
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        builder: (_) => const SizedBox(height: 120, child: Text('sheet')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('sheet'), findsOneWidget);
    await rig.back(tester);
    await tester.pumpAndSettle();
    expect(find.text('sheet'), findsNothing);
    expect(rig.location, AppRoutes.explore);
  });

  testWidgets('a busy page blocks Back and says why', (tester) async {
    final rig = await _pump(tester, AppRoutes.wallet);
    await rig.back(tester);
    await tester.pumpAndSettle();
    expect(rig.location, AppRoutes.wallet);
    expect(find.text('Please wait until this finishes'), findsOneWidget);
    expect(rig.exits, 0);
    await _drain(tester);
  });

  testWidgets('a blocker swallows Back', (tester) async {
    var blocked = true;
    final rig = await _pump(tester, AppRoutes.settings, blocked: () => blocked);
    await rig.back(tester);
    expect(rig.location, AppRoutes.settings);
    blocked = false;
    await rig.back(tester);
    await tester.pumpAndSettle();
    expect(rig.location, AppRoutes.home);
  });
}
