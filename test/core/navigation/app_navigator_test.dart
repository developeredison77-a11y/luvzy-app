import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/composition/app_module.dart';
import 'package:luvzy_app/core/navigation/app_navigator.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:luvzy_app/shared/widgets/boot_view.dart';

class _PagesModule extends AppModule {
  const _PagesModule();

  @override
  List<RouteBase> routes() => [
    GoRoute(path: AppRoutes.welcome, builder: (_, _) => const Text('welcome')),
  ];

  @override
  List<RouteBase> shellRoutes() => [
    GoRoute(path: AppRoutes.home, builder: (_, _) => const Text('home')),
  ];
}

class _GateModule extends AppModule {
  const _GateModule(this.open);

  final bool Function() open;

  @override
  String? redirect(BuildContext context, GoRouterState state) =>
      open() ? null : AppRoutes.welcome;
}

class _ShellModule extends AppModule {
  const _ShellModule();

  @override
  RouteBase? shell(List<RouteBase> children) => ShellRoute(
    builder: (_, _, child) => Column(
      children: [
        const Text('shell'),
        Expanded(child: child),
      ],
    ),
    routes: children,
  );
}

Future<AppNavigator> _pump(WidgetTester tester, List<AppModule> modules) async {
  final navigator = AppNavigator(modules: modules);
  addTearDown(navigator.dispose);
  await tester.pumpWidget(
    MaterialApp.router(
      routerConfig: navigator.router,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: const [Locale('en')],
    ),
  );
  await tester.pump();
  return navigator;
}

void main() {
  testWidgets('starts on the boot route', (tester) async {
    await _pump(tester, const [_PagesModule()]);
    expect(find.byType(BootView), findsOneWidget);
  });

  testWidgets('module redirects run and refresh re-evaluates them', (
    tester,
  ) async {
    var open = false;
    final navigator = await _pump(tester, [
      _GateModule(() => open),
      const _PagesModule(),
      const _ShellModule(),
    ]);
    expect(find.text('welcome'), findsOneWidget);

    open = true;
    navigator.go(AppRoutes.home);
    await tester.pumpAndSettle();
    expect(find.text('shell'), findsOneWidget);
    expect(find.text('home'), findsOneWidget);

    open = false;
    navigator.refresh();
    await tester.pumpAndSettle();
    expect(find.text('welcome'), findsOneWidget);
  });

  testWidgets('without a shell module shell routes are top-level', (
    tester,
  ) async {
    final navigator = await _pump(tester, const [_PagesModule()]);
    navigator.go(AppRoutes.home);
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
    expect(find.text('shell'), findsNothing);
  });

  test('route helpers build concrete paths', () {
    expect(AppRoutes.memberProfileFor(9), '/profile/9');
    expect(AppRoutes.threadFor(4), '/chats/4');
    expect(AppRoutes.supportThreadFor('SR-1'), '/contact-us/SR-1');
    expect(AppRoutes.storyCommentsFor(3), '/stories/3/comments');
  });
}
