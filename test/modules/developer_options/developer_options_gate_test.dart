import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/lifecycle/call_block.dart';
import 'package:luvzy_app/core/navigation/app_back_handler.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/developer_options/domain/usecases/close_app.dart';
import 'package:luvzy_app/modules/developer_options/domain/usecases/get_developer_options_enabled.dart';
import 'package:luvzy_app/modules/developer_options/domain/usecases/open_developer_options_settings.dart';
import 'package:luvzy_app/modules/developer_options/domain/usecases/watch_developer_options.dart';
import 'package:luvzy_app/modules/developer_options/presentation/bloc/developer_options_bloc.dart';
import 'package:luvzy_app/modules/developer_options/presentation/bloc/developer_options_event.dart';
import 'package:luvzy_app/modules/developer_options/presentation/widgets/developer_options_gate.dart';
import 'package:luvzy_app/shared/style/app_theme.dart';

import '../../fakes/developer_options/fake_developer_options_repository.dart';

void main() {
  late FakeDeveloperOptionsRepository repository;
  late StreamController<bool> foreground;
  late AppBackBlockers blockers;
  late DeveloperOptionsBloc bloc;
  late int childTaps;

  /// Lets the bloc finish its check and the gate rebuild.
  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
  }

  Future<void> pump(WidgetTester tester) async {
    bloc.add(const DeveloperOptionsStarted());
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        builder: (context, child) => BlocProvider.value(
          value: bloc,
          child: DeveloperOptionsGate(backBlockers: blockers, child: child!),
        ),
        home: Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () => childTaps++,
              child: const Text('App button'),
            ),
          ),
        ),
      ),
    );
    await settle(tester);
  }

  setUp(() {
    repository = FakeDeveloperOptionsRepository();
    foreground = StreamController<bool>.broadcast();
    blockers = AppBackBlockers();
    childTaps = 0;
    bloc = DeveloperOptionsBloc(
      getEnabled: GetDeveloperOptionsEnabled(repository),
      openSettings: OpenDeveloperOptionsSettings(repository),
      closeApp: CloseApp(repository),
      watchChanges: WatchDeveloperOptions(repository),
      callBlock: CallBlock(),
      foreground: foreground.stream,
      resumes: const Stream<void>.empty(),
      enforced: true,
      callInProgress: () => false,
      callActivity: const Stream<bool>.empty(),
      endCalls: () {},
    );
  });

  tearDown(() async {
    await bloc.close();
    await foreground.close();
  });

  testWidgets('allowed: the app is usable, no popup, Back not blocked', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text(appText.developerOptionsTitle), findsNothing);
    await tester.tap(find.text('App button'));
    expect(childTaps, 1);
    expect(blockers.blocked, isFalse);
  });

  testWidgets('blocked: popup with both buttons, taps dispatch', (
    tester,
  ) async {
    repository.enabled = true;
    await pump(tester);
    expect(find.text(appText.developerOptionsTitle), findsOneWidget);
    expect(find.text(appText.developerOptionsMessage), findsOneWidget);

    await tester.tap(find.text(appText.developerOptionsOpenSettings));
    await tester.pump();
    expect(repository.opened, 1);

    await tester.tap(find.text(appText.developerOptionsCloseApp));
    await tester.pump();
    expect(repository.closed, 1);
  });

  testWidgets('blocked: the app underneath cannot be tapped', (tester) async {
    repository.enabled = true;
    await pump(tester);
    await tester.tap(find.text('App button'), warnIfMissed: false);
    expect(childTaps, 0);
  });

  testWidgets('blocked: Back is swallowed through AppBackBlockers', (
    tester,
  ) async {
    repository.enabled = true;
    await pump(tester);
    expect(blockers.blocked, isTrue);
  });

  testWidgets('returning with the switch off removes the popup', (
    tester,
  ) async {
    repository.enabled = true;
    await pump(tester);
    expect(find.text(appText.developerOptionsTitle), findsOneWidget);

    repository.enabled = false;
    foreground.add(true);
    await settle(tester);
    expect(find.text(appText.developerOptionsTitle), findsNothing);
    expect(blockers.blocked, isFalse);
    await tester.tap(find.text('App button'));
    expect(childTaps, 1);
  });

  testWidgets('returning with the switch still on keeps the popup', (
    tester,
  ) async {
    repository.enabled = true;
    await pump(tester);
    foreground.add(true);
    await settle(tester);
    expect(find.text(appText.developerOptionsTitle), findsOneWidget);
  });

  testWidgets('back blocker is released when the gate is disposed', (
    tester,
  ) async {
    repository.enabled = true;
    await pump(tester);
    expect(blockers.blocked, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(blockers.blocked, isFalse);
  });

  testWidgets('renders without overflow at 320x568 and text scale 2.0', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    repository.enabled = true;
    bloc.add(const DeveloperOptionsStarted());
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(2.0)),
          child: BlocProvider.value(
            value: bloc,
            child: DeveloperOptionsGate(backBlockers: blockers, child: child!),
          ),
        ),
        home: const Scaffold(body: SizedBox()),
      ),
    );
    await settle(tester);
    expect(find.text(appText.developerOptionsTitle), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
