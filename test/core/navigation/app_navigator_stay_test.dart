import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/composition/app_module.dart';
import 'package:luvzy_app/core/navigation/app_navigator.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';

class _Pages extends AppModule {
  const _Pages();

  @override
  List<RouteBase> routes() => [
    GoRoute(path: AppRoutes.welcome, builder: (_, _) => const Text('welcome')),
    GoRoute(path: AppRoutes.maintenance, builder: (_, _) => const Text('down')),
  ];
}

class _Block extends AppModule {
  const _Block();

  @override
  String? redirect(BuildContext context, GoRouterState state) =>
      AppRoutes.maintenance;
}

class _Gate extends AppModule {
  const _Gate();

  @override
  String? redirect(BuildContext context, GoRouterState state) =>
      AppRoutes.welcome;
}

void main() {
  testWidgets('a module answering the current location keeps it and stops '
      'the later modules', (tester) async {
    final navigator = AppNavigator(
      modules: const [_Block(), _Gate(), _Pages()],
    );
    addTearDown(navigator.dispose);
    await tester.pumpWidget(
      MaterialApp.router(
        routerConfig: navigator.router,
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: const [Locale('en')],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('down'), findsOneWidget);
    expect(find.text('welcome'), findsNothing);
  });
}
