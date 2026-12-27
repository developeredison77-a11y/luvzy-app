// A call may show over the lock screen only with its full screen up. Leaving
// that screen for the rest of the app needs the phone unlocked first.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/modules/calls/call_dock/presentation/bloc/call_dock_event.dart';
import 'package:luvzy_app/modules/calls/data/services/method_channel_call_keyguard.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/pages/live_call_page.dart';

import '../../fakes/calls/call_harness.dart';
import '../../fakes/calls/call_widgets.dart';

final _window = find.byKey(const ValueKey('call-dock-window'));

Future<CallRig> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final rig = CallRig(
    role: 'girl',
    activeCall: (h) => ScriptedActiveCallBloc(h, scriptedState()),
  );
  await rig.pump(tester);
  return rig;
}

Future<void> _flush(WidgetTester tester) async {
  await tester.pump(tick);
  await tester.pump(tick);
  await tester.pump(const Duration(milliseconds: 450));
  await tester.pump(const Duration(milliseconds: 450));
}

Future<void> _openPage(WidgetTester tester) async {
  await tester.tap(_window);
  await _flush(tester);
}

void main() {
  group('minimize with the lock screen', () {
    testWidgets('unlocked: Back minimizes and asks nothing', (tester) async {
      final rig = await _pump(tester);
      await _openPage(tester);
      await tester.binding.handlePopRoute();
      await _flush(tester);
      expect(find.byType(LiveCallPage), findsNothing);
      expect(_window, findsOneWidget);
      expect(rig.h.keyguard.dismissRequests, 0);
      await rig.tearDown(tester);
    });

    testWidgets('locked and unlocked by the member: Back minimizes', (
      tester,
    ) async {
      final rig = await _pump(tester);
      await _openPage(tester);
      rig.h.keyguard.locked = true;
      await tester.binding.handlePopRoute();
      await _flush(tester);
      expect(rig.h.keyguard.dismissRequests, 1);
      expect(find.byType(LiveCallPage), findsNothing);
      expect(_window, findsOneWidget);
      expect((rig.bloc as ScriptedActiveCallBloc).hangUps, 0);
      await rig.tearDown(tester);
    });

    testWidgets('locked and the unlock cancelled: the call screen stays, '
        'nothing else changes, never Home', (tester) async {
      final rig = await _pump(tester);
      await _openPage(tester);
      rig.h.keyguard
        ..locked = true
        ..dismissResult = false;
      for (var i = 0; i < 2; i++) {
        await tester.binding.handlePopRoute();
        await _flush(tester);
      }
      expect(rig.h.keyguard.dismissRequests, 2);
      expect(find.byType(LiveCallPage), findsOneWidget);
      expect(_window, findsNothing);
      expect(find.text('home'), findsNothing);
      expect((rig.bloc as ScriptedActiveCallBloc).hangUps, 0);
      await rig.tearDown(tester);
    });

    testWidgets('the Minimize button follows the same rule', (tester) async {
      final rig = await _pump(tester);
      await _openPage(tester);
      rig.h.keyguard
        ..locked = true
        ..dismissResult = false;
      await tester.tap(find.byTooltip('Minimize call'));
      await _flush(tester);
      expect(find.byType(LiveCallPage), findsOneWidget);

      rig.h.keyguard.dismissResult = true;
      await tester.tap(find.byTooltip('Minimize call'));
      await _flush(tester);
      expect(find.byType(LiveCallPage), findsNothing);
      expect(_window, findsOneWidget);
      await rig.tearDown(tester);
    });
  });

  group('call screen visibility for the lock screen', () {
    testWidgets('is reported on attach and on detach', (tester) async {
      final rig = await _pump(tester);
      expect(rig.h.keyguard.visibility, isEmpty);
      await _openPage(tester);
      expect(rig.h.keyguard.visibility, [true]);
      await tester.binding.handlePopRoute();
      await _flush(tester);
      expect(rig.h.keyguard.visibility, [true, false]);
      await _openPage(tester);
      expect(rig.h.keyguard.visibility, [true, false, true]);
      await rig.tearDown(tester);
    });

    testWidgets('two pages report visible once and hidden after the last', (
      tester,
    ) async {
      final rig = await _pump(tester);
      final dock = rig.h.dockBloc;
      dock
        ..add(const CallDockScreenAttached())
        ..add(const CallDockScreenAttached())
        ..add(const CallDockScreenDetached());
      await tester.pump(tick);
      expect(rig.h.keyguard.visibility, [true]);
      dock.add(const CallDockScreenDetached());
      await tester.pump(tick);
      expect(rig.h.keyguard.visibility, [true, false]);
      await rig.tearDown(tester);
    });
  });

  group('a page over the call page', () {
    testWidgets('hides the call screen from the lock screen until it is gone', (
      tester,
    ) async {
      final rig = await _pump(tester);
      await _openPage(tester);
      expect(rig.h.keyguard.visibility, [true]);
      unawaited(rig.router.push<void>(AppRoutes.wallet));
      await _flush(tester);
      expect(find.text('wallet page'), findsOneWidget);
      expect(rig.h.keyguard.visibility, [true, false]);
      rig.router.pop();
      await _flush(tester);
      expect(rig.h.keyguard.visibility, [true, false, true]);
      await rig.tearDown(tester);
    });

    testWidgets('a cancelled unlock keeps the wallet closed', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final rig = CallRig(
        role: 'boy',
        activeCall: (h) => ScriptedActiveCallBloc(
          h,
          scriptedState(lowBalance: true, secondsRemaining: 12),
        ),
      );
      await rig.pump(tester);
      await _openPage(tester);
      rig.h.keyguard
        ..locked = true
        ..dismissResult = false;
      await tester.tap(find.byTooltip('Add coins'));
      await _flush(tester);
      expect(rig.h.keyguard.dismissRequests, 1);
      expect(find.text('wallet page'), findsNothing);
      expect(find.byType(LiveCallPage), findsOneWidget);
      rig.h.keyguard.dismissResult = true;
      await tester.tap(find.byTooltip('Add coins'));
      await _flush(tester);
      expect(rig.h.keyguard.dismissRequests, 2);
      expect(find.text('wallet page'), findsOneWidget);
      await rig.tearDown(tester);
    });
  });

  group('MethodChannelCallKeyguard', () {
    const channel = MethodChannel('luvzy/incoming_call');

    void answer(Future<Object?> Function(MethodCall call)? handler) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, handler);
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
    }

    test('a failing lock check counts as locked', () async {
      answer((call) async => throw PlatformException(code: 'boom'));
      final keyguard = MethodChannelCallKeyguard(android: true);
      expect(await keyguard.isLocked(), isTrue);
      expect(await keyguard.requestDismiss(), isFalse);
    });

    test('other platforms are never locked', () async {
      final keyguard = MethodChannelCallKeyguard(android: false);
      expect(await keyguard.isLocked(), isFalse);
      expect(await keyguard.requestDismiss(), isFalse);
    });

    test('an unanswered unlock request times out as cancelled', () async {
      final never = Completer<Object?>();
      answer((call) => never.future);
      final keyguard = MethodChannelCallKeyguard(
        android: true,
        dismissTimeout: const Duration(milliseconds: 20),
      );
      expect(await keyguard.requestDismiss(), isFalse);
    });
  });
}
