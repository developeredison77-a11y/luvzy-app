// The floating Start Random Call button hides while the Home hero's own
// button is on screen and returns once the hero scrolls out of view. Other
// tabs are unaffected, and girls never see it.
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_bloc.dart';
import 'package:luvzy_app/modules/shell/shell/presentation/bloc/shell_bloc.dart';
import 'package:luvzy_app/modules/shell/shell/presentation/bloc/shell_event.dart';
import 'package:luvzy_app/modules/shell/shell/presentation/pages/shell_page.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';
import 'package:luvzy_app/shared/widgets/hero_call_anchor.dart';

import '../../fakes/calls/call_harness.dart';
import '../../fakes/shell/shell_kit.dart';
import '../../fakes/support/module_test_kit.dart';

const _sticky = Key('sticky-random-call');
const _heroKey = Key('test-hero-button');

/// A Home page: the hero button on top, then tall content to scroll.
Widget _home() => ListView(
  children: const [
    HeroCallAnchor(child: SizedBox(key: _heroKey, height: 56)),
    SizedBox(height: 2400),
  ],
);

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
          GoRoute(path: AppRoutes.home, builder: (context, state) => _home()),
          stubRoute(AppRoutes.explore, 'page-explore'),
          stubRoute(AppRoutes.chats, 'page-chats'),
        ],
      ),
    ],
    initial: initial,
    mediaAuth: shell.mediaAuth,
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('boy on Home at the top: sticky hidden, then shown after '
      'scrolling past the hero, hidden again when back at the top', (
    tester,
  ) async {
    await _pump(tester, role: 'boy', initial: AppRoutes.home);
    expect(find.byKey(_heroKey), findsOneWidget);
    expect(find.byKey(_sticky).hitTestable(), findsNothing);
    expect(
      tester
          .widget<AnimatedOpacity>(
            find
                .ancestor(
                  of: find.byKey(_sticky),
                  matching: find.byType(AnimatedOpacity),
                )
                .first,
          )
          .opacity,
      0,
    );

    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.byKey(_sticky).hitTestable(), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, 600));
    await tester.pumpAndSettle();
    expect(find.byKey(_sticky).hitTestable(), findsNothing);
  });

  testWidgets('boy on other tabs: sticky stays visible', (tester) async {
    await _pump(tester, role: 'boy', initial: AppRoutes.explore);
    expect(find.byKey(_sticky).hitTestable(), findsOneWidget);
  });

  testWidgets('switching from Home (hero in view) to another tab shows the '
      'sticky', (tester) async {
    await _pump(tester, role: 'boy', initial: AppRoutes.home);
    expect(find.byKey(_sticky).hitTestable(), findsNothing);
    GoRouter.of(tester.element(find.byKey(_heroKey))).go(AppRoutes.chats);
    await tester.pumpAndSettle();
    expect(find.byKey(_sticky).hitTestable(), findsOneWidget);
  });

  testWidgets('girl on Home: never a sticky button', (tester) async {
    await _pump(tester, role: 'girl', initial: AppRoutes.home);
    expect(find.byKey(_sticky), findsNothing);
  });
}
