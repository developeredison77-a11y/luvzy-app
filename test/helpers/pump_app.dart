import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:luvzy_app/core/api/api_support.dart';
import 'package:luvzy_app/core/api/media_auth.dart';
import 'package:luvzy_app/core/config/app_env.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:luvzy_app/shared/style/app_theme.dart';

import '../fakes/core/fake_http_adapter.dart';
import '../fakes/core/memory_token_store.dart';

/// [MediaAuth] over a fake client on [testApiBase] holding [token].
MediaAuth testMediaAuth({String? token = 'test-token'}) {
  ApiSupport.configure(const AppEnv(apiBaseUrl: testApiBase));
  return MediaAuth(
    testClient(FakeHttpAdapter(), tokens: MemoryTokenStore(token)),
  );
}

/// Pumps [child] the way the app shows it: dark Quicksand theme, the app's
/// localizations in [locale], and a `MediaAuth` for API images.
Future<void> pumpApp(
  WidgetTester tester,
  Widget child, {
  Locale locale = const Locale('en'),
  MediaAuth? mediaAuth,
  List<BlocProvider> providers = const [],
  bool scaffold = true,
}) async {
  Widget app = MaterialApp(
    theme: AppTheme.dark,
    locale: const Locale('en'),
    supportedLocales: const [Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: scaffold ? Scaffold(body: child) : child,
  );
  if (providers.isNotEmpty) {
    app = MultiBlocProvider(providers: providers, child: app);
  }
  await tester.pumpWidget(
    RepositoryProvider<MediaAuth>.value(
      value: mediaAuth ?? testMediaAuth(),
      child: app,
    ),
  );
}

/// Clears the service locator between tests that register services.
Future<void> resetServiceLocator() => GetIt.instance.reset();
