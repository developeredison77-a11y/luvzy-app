import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/api/media_auth.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:luvzy_app/shared/style/app_theme.dart';

import '../../helpers/pump_app.dart';

/// A route that only shows its path (and `extra`), for pages a test
/// navigates to but does not exercise.
GoRoute stubRoute(String path) => GoRoute(
  path: path,
  builder: (context, state) =>
      Scaffold(body: Text('stub:${state.uri.path}', key: ValueKey(path))),
);

/// Pumps [routes] like the app does (dark theme, l10n, MediaAuth) starting
/// at [initial]. Returns the router.
Future<GoRouter> pumpRouter(
  WidgetTester tester, {
  required List<RouteBase> routes,
  required String initial,
  Object? initialExtra,
  Locale locale = const Locale('en'),
  List<BlocProvider> providers = const [],
}) async {
  final router = GoRouter(
    initialLocation: initial,
    initialExtra: initialExtra,
    routes: routes,
  );
  addTearDown(router.dispose);
  Widget app = MaterialApp.router(
    theme: AppTheme.dark,
    locale: locale,
    supportedLocales: const [Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    routerConfig: router,
  );
  if (providers.isNotEmpty) {
    app = MultiBlocProvider(providers: providers, child: app);
  }
  await tester.pumpWidget(
    RepositoryProvider<MediaAuth>.value(value: testMediaAuth(), child: app),
  );
  await tester.pumpAndSettle();
  return router;
}
