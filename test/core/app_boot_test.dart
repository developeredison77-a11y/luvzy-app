import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/app.dart';
import 'package:luvzy_app/core/composition/session_hooks.dart';
import 'package:luvzy_app/core/config/app_env.dart';
import 'package:luvzy_app/injection_container.dart';

import '../helpers/pump_app.dart';

void main() {
  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await initDependencyInjection(
      env: const AppEnv(apiBaseUrl: 'https://api.test'),
    );
  });

  tearDown(resetServiceLocator);

  testWidgets('the app boots to the welcome page in the dark theme', (
    tester,
  ) async {
    await tester.pumpWidget(const LuvzyApp());
    await tester.pumpAndSettle();
    expect(find.text('Find your kind of conversation.'), findsOneWidget);
    final context = tester.element(find.text('Find your kind of conversation.'));
    expect(Theme.of(context).brightness, Brightness.dark);
    expect(Localizations.localeOf(context), const Locale('en'));
  });

  testWidgets('a previously saved language does not change English', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({'luvzy_app_language': 'ml'});
    await tester.pumpWidget(const LuvzyApp());
    await tester.pumpAndSettle();
    expect(find.text('Find your kind of conversation.'), findsOneWidget);
    expect(
      Localizations.localeOf(
        tester.element(find.text('Find your kind of conversation.')),
      ),
      const Locale('en'),
    );
  });

  test('session hooks are wired and survive no-op modules', () async {
    final hooks = sl<SessionHooks>();
    await hooks.started(
      const SessionContext(userId: 1, role: 'boy', isActive: true),
    );
    await hooks.ended();
  });
}
