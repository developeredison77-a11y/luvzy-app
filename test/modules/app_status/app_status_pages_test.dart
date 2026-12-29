import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/composition/app_module.dart';
import 'package:luvzy_app/core/lifecycle/app_lifecycle.dart';
import 'package:luvzy_app/core/navigation/app_navigator.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/app_status/domain/entities/app_status.dart';
import 'package:luvzy_app/modules/app_status/domain/usecases/get_app_status.dart';
import 'package:luvzy_app/modules/app_status/domain/usecases/get_installed_version.dart';
import 'package:luvzy_app/modules/app_status/domain/usecases/open_store.dart';
import 'package:luvzy_app/modules/app_status/domain/usecases/watch_app_status.dart';
import 'package:luvzy_app/modules/app_status/force_update/presentation/pages/force_update_page.dart';
import 'package:luvzy_app/modules/app_status/gate/app_status_redirect.dart';
import 'package:luvzy_app/modules/app_status/gate/presentation/bloc/app_status_bloc.dart';
import 'package:luvzy_app/modules/app_status/gate/presentation/bloc/app_status_event.dart';
import 'package:luvzy_app/modules/app_status/gate/presentation/bloc/app_status_state.dart';
import 'package:luvzy_app/modules/app_status/gate/presentation/widgets/app_status_listener.dart';
import 'package:luvzy_app/modules/app_status/maintenance/presentation/pages/maintenance_page.dart';
import 'package:luvzy_app/modules/app_status/migration/presentation/pages/migration_page.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/sign_out.dart';
import 'package:luvzy_app/shared/style/app_theme.dart';

import '../../fakes/app_status/fake_app_status_repository.dart';
import '../../fakes/auth/fake_auth_repository.dart';

const _store = 'https://play.google.com/store/apps/details?id=in.luvzy.app';

void main() {
  late FakeAppStatusRepository repository;
  late FakeAuthRepository auth;
  late AppLifecycle lifecycle;
  late StreamController<bool> calls;
  late AppStatusBloc bloc;

  setUp(() {
    repository = FakeAppStatusRepository();
    auth = FakeAuthRepository();
    lifecycle = AppLifecycle();
    calls = StreamController<bool>.broadcast();
    bloc = AppStatusBloc(
      getAppStatus: GetAppStatus(repository),
      getInstalledVersion: GetInstalledVersion(repository),
      openStore: OpenStore(repository),
      signOut: SignOut(auth),
      watchRealtime: WatchAppStatusRealtime(repository),
      watchHints: WatchAppStatusHints(repository),
      lifecycle: lifecycle,
      callInProgress: () => false,
      callActivity: calls.stream,
      pollInterval: const Duration(hours: 1),
    );
  });

  tearDown(() async {
    await bloc.close();
    await calls.close();
    await repository.dispose();
    lifecycle.dispose();
  });

  Future<void> startBloc(WidgetTester tester) async {
    bloc.add(const AppStatusStarted());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
  }

  Future<void> pumpPage(WidgetTester tester, Widget page) => tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.dark,
      home: BlocProvider<AppStatusBloc>.value(value: bloc, child: page),
    ),
  );

  group('maintenance page', () {
    testWidgets('shows server texts and Log out when signed in', (
      tester,
    ) async {
      repository.status = const AppStatus(
        maintenance: MaintenanceStatus(
          enabled: true,
          title: 'Upgrading servers',
          description: 'We are improving LUVZY.',
          restoreMessage: 'Back at 5 pm.',
        ),
      );
      await startBloc(tester);
      await pumpPage(tester, const MaintenancePage(signedIn: true));
      expect(find.text('Upgrading servers'), findsOneWidget);
      expect(find.text('We are improving LUVZY.'), findsOneWidget);
      expect(find.text('Back at 5 pm.'), findsOneWidget);

      await tester.tap(find.text('Log out'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      expect(auth.signOutCalls, 1);
    });

    testWidgets('no Log out when signed out; default texts without server '
        'texts', (tester) async {
      repository.status = const AppStatus(
        maintenance: MaintenanceStatus(enabled: true),
      );
      await startBloc(tester);
      await pumpPage(tester, const MaintenancePage(signedIn: false));
      expect(find.text(appText.appStatusMaintenanceTitle), findsOneWidget);
      expect(find.text(appText.appStatusMaintenanceMessage), findsOneWidget);
      expect(find.text('Log out'), findsNothing);
    });

    testWidgets('the system Back button does not leave', (tester) async {
      repository.status = const AppStatus(
        maintenance: MaintenanceStatus(enabled: true),
      );
      await startBloc(tester);
      await pumpPage(tester, const MaintenancePage(signedIn: false));
      expect(tester.widget<PopScope>(find.byType(PopScope)).canPop, isFalse);
    });
  });

  group('migration page', () {
    testWidgets('shows the new app and opens its store link', (tester) async {
      repository.status = const AppStatus(
        migration: MigrationStatus(
          enabled: true,
          appName: 'LUVZY Plus',
          storeUrl: _store,
          title: 'We moved',
          description: 'Install the new app.',
        ),
      );
      await startBloc(tester);
      await pumpPage(tester, const MigrationPage(signedIn: false));
      expect(find.text('We moved'), findsOneWidget);
      expect(find.text('Install the new app.'), findsOneWidget);
      expect(find.text('New app: LUVZY Plus'), findsOneWidget);

      await tester.tap(find.text('Install new app'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      expect(repository.opened, [_store]);
    });

    testWidgets('a store that cannot open shows a toast', (tester) async {
      repository.storeOpens = false;
      repository.status = const AppStatus(
        migration: MigrationStatus(enabled: true, storeUrl: _store),
      );
      await startBloc(tester);
      await pumpPage(tester, const MigrationPage(signedIn: false));
      await tester.tap(find.text('Install new app'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump();
      expect(find.text(appText.appStatusStoreUnavailable), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('without a store link there is no button', (tester) async {
      repository.status = const AppStatus(
        migration: MigrationStatus(enabled: true),
      );
      await startBloc(tester);
      await pumpPage(tester, const MigrationPage(signedIn: false));
      expect(find.text('Install new app'), findsNothing);
    });
    testWidgets('Log out only when signed in', (tester) async {
      repository.status = const AppStatus(
        migration: MigrationStatus(enabled: true, storeUrl: _store),
      );
      await startBloc(tester);
      await pumpPage(tester, const MigrationPage(signedIn: false));
      expect(find.text('Log out'), findsNothing);

      await pumpPage(tester, const MigrationPage(signedIn: true));
      await tester.tap(find.text('Log out'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      expect(auth.signOutCalls, 1);
    });
  });

  group('force update page', () {
    testWidgets('Update now opens the store; Back is blocked', (tester) async {
      repository.version = '1.0.0';
      repository.status = const AppStatus(
        update: UpdateStatus(
          minimumVersion: '2.0.0',
          mode: UpdateMode.mandatory,
          storeUrl: _store,
          message: 'Please update now.',
        ),
      );
      await startBloc(tester);
      await pumpPage(tester, const ForceUpdatePage(signedIn: false));
      expect(find.text('Please update now.'), findsOneWidget);
      expect(tester.widget<PopScope>(find.byType(PopScope)).canPop, isFalse);
      await tester.tap(find.text('Update now'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      expect(repository.opened, [_store]);
    });

    testWidgets('mandatory update page has no Skip or Later', (tester) async {
      repository.version = '1.0.0';
      repository.status = const AppStatus(
        update: UpdateStatus(
          latestVersion: '2.0.0',
          mode: UpdateMode.mandatory,
          storeUrl: _store,
        ),
      );
      await startBloc(tester);
      await pumpPage(tester, const ForceUpdatePage(signedIn: false));
      expect(find.text('Update now'), findsOneWidget);
      expect(find.text('Skip'), findsNothing);
      expect(find.text('Later'), findsNothing);
      expect(tester.widget<PopScope>(find.byType(PopScope)).canPop, isFalse);
    });

    testWidgets('Log out only when signed in', (tester) async {
      repository.version = '1.0.0';
      repository.status = const AppStatus(
        update: UpdateStatus(
          minimumVersion: '2.0.0',
          mode: UpdateMode.mandatory,
          storeUrl: _store,
        ),
      );
      await startBloc(tester);
      await pumpPage(tester, const ForceUpdatePage(signedIn: false));
      expect(find.text('Log out'), findsNothing);

      await pumpPage(tester, const ForceUpdatePage(signedIn: true));
      await tester.tap(find.text('Log out'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      expect(auth.signOutCalls, 1);
    });
  });

  group('optional update dialog and redirects', () {
    late AppNavigator navigator;

    Future<void> pumpApp(WidgetTester tester) async {
      navigator = AppNavigator(modules: [_ShellModule(() => bloc)]);
      addTearDown(navigator.dispose);
      await tester.pumpWidget(
        MaterialApp.router(
          theme: AppTheme.dark,
          routerConfig: navigator.router,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          supportedLocales: const [Locale('en')],
          builder: (context, child) => BlocProvider<AppStatusBloc>.value(
            value: bloc,
            child: AppStatusListener(
              navigator: navigator,
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    Future<void> afterWork(WidgetTester tester) async {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    setUp(() {
      repository.version = '1.0.0';
      repository.status = const AppStatus(
        update: UpdateStatus(latestVersion: '1.5.0', storeUrl: _store),
      );
    });

    testWidgets('shows once; Update now opens the store and keeps it open', (
      tester,
    ) async {
      await pumpApp(tester);
      bloc.add(const AppStatusStarted());
      await afterWork(tester);
      expect(find.text(appText.appStatusOptionalUpdateTitle), findsOneWidget);
      expect(
        find.text(appText.appStatusOptionalUpdateMessage('1.5.0')),
        findsOneWidget,
      );
      expect(find.text('Update now'), findsOneWidget);
      expect(find.text('Later'), findsOneWidget);

      await tester.tap(find.text('Update now'));
      await afterWork(tester);
      expect(repository.opened, [_store]);
      expect(find.text(appText.appStatusOptionalUpdateTitle), findsOneWidget);
    });

    testWidgets('Later closes it and is remembered', (tester) async {
      await pumpApp(tester);
      bloc.add(const AppStatusStarted());
      await afterWork(tester);
      await tester.tap(find.text('Later'));
      await afterWork(tester);
      expect(find.text(appText.appStatusOptionalUpdateTitle), findsNothing);
      expect(bloc.state, const AppStatusClear());

      repository.realtime.add(null);
      await afterWork(tester);
      expect(find.text(appText.appStatusOptionalUpdateTitle), findsNothing);
    });

    testWidgets('a disabled update shows no dialog', (tester) async {
      repository.status = const AppStatus(
        update: UpdateStatus(
          enabled: false,
          latestVersion: '1.5.0',
          storeUrl: _store,
        ),
      );
      await pumpApp(tester);
      bloc.add(const AppStatusStarted());
      await afterWork(tester);
      expect(find.text(appText.appStatusOptionalUpdateTitle), findsNothing);
    });

    testWidgets('a forced block moves the router to the update screen and '
        'back when lifted', (tester) async {
      repository.status = const AppStatus(
        update: UpdateStatus(
          minimumVersion: '2.0.0',
          mode: UpdateMode.mandatory,
          storeUrl: _store,
        ),
      );
      await pumpApp(tester);
      bloc.add(const AppStatusStarted());
      await afterWork(tester);
      expect(find.byType(ForceUpdatePage), findsOneWidget);

      repository.status = const AppStatus();
      repository.realtime.add(null);
      await afterWork(tester);
      expect(find.byType(ForceUpdatePage), findsNothing);
      expect(find.text('start'), findsOneWidget);
    });
  });
}

/// A start page plus the block routes, with the app status redirect first and
/// a gate that would send everything else to the start page.
class _ShellModule extends AppModule {
  const _ShellModule(this.bloc);

  final AppStatusBloc Function() bloc;

  @override
  List<RouteBase> routes() => [
    GoRoute(path: AppRoutes.welcome, builder: (_, _) => const Text('start')),
    GoRoute(
      path: AppRoutes.appUpdate,
      builder: (_, _) => const ForceUpdatePage(signedIn: false),
    ),
  ];

  @override
  String? redirect(BuildContext context, GoRouterState state) =>
      appStatusRedirect(bloc().state, state.uri.path) ??
      (state.uri.path == AppRoutes.boot ? AppRoutes.welcome : null);
}
