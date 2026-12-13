// The boy Home frame: accent pill in the nav bar on Home only; the round
// sticky button on Home and every other page that shows it; hosts get
// neither.
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_bloc.dart';
import 'package:luvzy_app/modules/shell/shell/presentation/bloc/shell_bloc.dart';
import 'package:luvzy_app/modules/shell/shell/presentation/bloc/shell_event.dart';
import 'package:luvzy_app/modules/shell/shell/presentation/pages/shell_page.dart';
import 'package:luvzy_app/modules/shell/shell/presentation/widgets/shell_nav_bar.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';

import '../../fakes/calls/call_harness.dart';
import '../../fakes/shell/shell_kit.dart';
import '../../fakes/support/module_test_kit.dart';

final _en = appText;

Future<void> _pump(
  WidgetTester tester, {
  required String role,
  required String initial,
}) async {
  final kit = ModuleTestKit();
  final shell = ShellKit(kit, role: role);
  final bloc = shell.bloc()..add(const ShellStarted());
  final calls = CallHarness(role: role);
  addTearDown(() async {
    AppToast.dismiss();
    await calls.dispose();
    await bloc.close();
    await shell.dispose();
    await kit.dispose();
  });
  await pumpRouted(
    tester,
    routes: [
      ShellRoute(
        builder: (context, state, child) => MultiBlocProvider(
          providers: [
            BlocProvider<ShellBloc>.value(value: bloc),
            BlocProvider<ActiveCallBloc>.value(value: calls.bloc),
          ],
          child: ShellPage(location: state.uri.path, child: child),
        ),
        routes: [
          stubRoute(AppRoutes.home, 'page-home'),
          stubRoute(AppRoutes.explore, 'page-explore'),
        ],
      ),
    ],
    initial: initial,
    mediaAuth: shell.mediaAuth,
  );
}

/// The glowing bar under the selected nav label: exactly one, on every frame
/// that has a selected tab.
final _indicator = find.byKey(const ValueKey('nav-selected-indicator'));

void main() {
  const stickyKey = Key('sticky-random-call');

  testWidgets(
    'boy on home: selected nav indicator and a round centred sticky button',
    (tester) async {
      await _pump(tester, role: 'boy', initial: AppRoutes.home);
      final screen =
          tester.view.physicalSize.width / tester.view.devicePixelRatio;
      expect(_indicator, findsOneWidget);
      expect(find.text(_en.randomCallStickyLabel), findsOneWidget);
      final circle = find.descendant(
        of: find.byKey(stickyKey),
        matching: find.byWidgetPredicate(
          (w) =>
              w is AnimatedContainer &&
              (w.decoration as BoxDecoration?)?.shape == BoxShape.circle,
        ),
      );
      expect(tester.getSize(circle), const Size(60, 60));
      expect(tester.getCenter(circle).dx, closeTo(screen / 2, .5));
      expect(
        tester.getCenter(find.text(_en.randomCallStickyLabel)).dx,
        closeTo(screen / 2, .5),
      );
      // The label sits under the circle, above the bottom navigation.
      expect(
        tester.getTopLeft(find.text(_en.randomCallStickyLabel)).dy,
        greaterThan(tester.getBottomLeft(circle).dy),
      );
      expect(
        tester.getBottomLeft(find.byKey(stickyKey)).dy,
        lessThanOrEqualTo(tester.getTopLeft(find.byType(ShellNavBar)).dy),
      );
      expect(find.text('🪙 610'), findsOneWidget);
    },
  );

  // Every other page with the sticky gets the same round button and label.
  for (final route in const [AppRoutes.explore]) {
    testWidgets('boy on $route: the same round sticky, one nav indicator', (
      tester,
    ) async {
      await _pump(tester, role: 'boy', initial: route);
      final screen =
          tester.view.physicalSize.width / tester.view.devicePixelRatio;
      expect(_indicator, findsOneWidget);
      final circle = find.descendant(
        of: find.byKey(stickyKey),
        matching: find.byWidgetPredicate(
          (w) =>
              w is AnimatedContainer &&
              (w.decoration as BoxDecoration?)?.shape == BoxShape.circle,
        ),
      );
      expect(tester.getSize(circle), const Size(60, 60));
      expect(tester.getCenter(circle).dx, closeTo(screen / 2, .5));
      expect(find.text(_en.randomCallStickyLabel), findsOneWidget);
      expect(
        tester.getBottomLeft(find.byKey(stickyKey)).dy,
        lessThanOrEqualTo(tester.getTopLeft(find.byType(ShellNavBar)).dy),
      );
    });
  }

  testWidgets('girl on home: one nav indicator, no sticky button', (
    tester,
  ) async {
    await _pump(tester, role: 'girl', initial: AppRoutes.home);
    expect(_indicator, findsOneWidget);
    expect(find.byKey(stickyKey), findsNothing);
    expect(find.text(_en.randomCallStickyLabel), findsNothing);
  });
}
