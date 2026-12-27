// The floating call window: a call that is minimized keeps running and shows
// as a small draggable window over every in-app screen.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/app_status/domain/entities/app_block.dart';
import 'package:luvzy_app/modules/app_status/gate/presentation/bloc/app_status_state.dart';
import 'package:luvzy_app/modules/calls/call_dock/presentation/bloc/call_dock_event.dart';
import 'package:luvzy_app/modules/calls/call_dock/presentation/bloc/call_dock_state.dart';
import 'package:luvzy_app/modules/calls/call_summary/presentation/widgets/call_summary_view.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_outcomes.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_event.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_state.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/pages/live_call_page.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/widgets/call_messages.dart';
import 'package:luvzy_app/shared/style/palette.dart';

import '../../fakes/calls/call_fakes.dart';
import '../../fakes/calls/call_harness.dart';
import '../../fakes/calls/call_widgets.dart';

final _window = find.byKey(const ValueKey('call-dock-window'));
final _remote = find.byKey(const ValueKey('remote-view'));
final _local = find.byKey(const ValueKey('local-view'));
final _chip = find.byKey(const ValueKey('dock-chip'));

class _Dock {
  _Dock(this.rig, this.rtc);

  final CallRig rig;
  final FakeRtc rtc;

  ScriptedActiveCallBloc get bloc => rig.bloc as ScriptedActiveCallBloc;
}

Future<_Dock> _pumpDock(
  WidgetTester tester, {
  ActiveCallState? state,
  String role = 'girl',
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final rtc = FakeRtc()..countViews = true;
  final rig = CallRig(
    rtc: rtc,
    role: role,
    activeCall: (h) => ScriptedActiveCallBloc(h, state ?? scriptedState()),
  );
  await rig.pump(tester);
  return _Dock(rig, rtc);
}

Future<void> _flush(WidgetTester tester) async {
  await tester.pump(tick);
  await tester.pump(tick);
  await tester.pump(const Duration(milliseconds: 450));
  await tester.pump(const Duration(milliseconds: 450));
}

/// Opens the full call screen the way a member does: by tapping the window.
Future<void> _openPage(WidgetTester tester, _Dock dock) async {
  await tester.tap(_window);
  await _flush(tester);
}

String _chipText(WidgetTester tester) => tester
    .widget<Text>(find.descendant(of: _chip, matching: find.byType(Text)))
    .data!;

void main() {
  group('floating call window', () {
    testWidgets('shows the peer video on Home while a video call runs', (
      tester,
    ) async {
      final dock = await _pumpDock(tester);
      expect(find.text('home'), findsOneWidget);
      expect(_window, findsOneWidget);
      expect(_remote, findsOneWidget);
      // Never the member's own camera.
      expect(_local, findsNothing);
      expect(tester.getSize(_window), const Size(110, 160));
      expect(_chipText(tester), '00:07');
      await dock.rig.tearDown(tester);
    });

    testWidgets('is absent without a call and appears and goes with it', (
      tester,
    ) async {
      final dock = await _pumpDock(tester, state: const ActiveCallIdle());
      expect(_window, findsNothing);
      dock.bloc.show(scriptedState());
      await tester.pump(tick);
      expect(_window, findsOneWidget);
      dock.bloc.show(const ActiveCallIdle());
      await tester.pump(tick);
      expect(_window, findsNothing);
      await dock.rig.tearDown(tester);
    });

    testWidgets('the router subtree is never rebuilt from scratch', (
      tester,
    ) async {
      final dock = await _pumpDock(tester, state: const ActiveCallIdle());
      final home = tester.element(find.text('home'));
      dock.bloc.show(scriptedState());
      await tester.pump(tick);
      expect(_window, findsOneWidget);
      expect(tester.element(find.text('home')), same(home));
      dock.bloc.show(const ActiveCallIdle());
      await tester.pump(tick);
      expect(tester.element(find.text('home')), same(home));
      await dock.rig.tearDown(tester);
    });

    testWidgets('the timer keeps counting on Home', (tester) async {
      final dock = await _pumpDock(tester);
      expect(_chipText(tester), '00:07');
      dock.bloc.show(scriptedState(elapsed: 8));
      await tester.pump(tick);
      expect(_chipText(tester), '00:08');
      await dock.rig.tearDown(tester);
    });

    testWidgets('a ringing or connecting call shows a status, not a clock', (
      tester,
    ) async {
      final dock = await _pumpDock(
        tester,
        state: scriptedState(ringing: true, remoteUid: null),
      );
      expect(_remote, findsNothing);
      expect(find.text('Ringing…'), findsOneWidget);
      dock.bloc.show(scriptedState(ringing: true, direction: 'incoming'));
      await tester.pump(tick);
      expect(find.text('Connecting…'), findsOneWidget);
      await dock.rig.tearDown(tester);
    });

    testWidgets('a peer with the camera off gets the card, not the video', (
      tester,
    ) async {
      final dock = await _pumpDock(tester);
      dock.bloc.show(
        ActiveCallOngoing(
          call: scriptedCall(),
          rtc: scriptedRtc,
          remoteUid: 12,
          remoteCameraOff: true,
          elapsedSeconds: 9,
        ),
      );
      await tester.pump(tick);
      expect(_remote, findsNothing);
      expect(find.text('Ananya'), findsOneWidget);
      expect(find.text('00:09'), findsOneWidget);
      await dock.rig.tearDown(tester);
    });

    testWidgets('an audio call is a small card with name and clock', (
      tester,
    ) async {
      final dock = await _pumpDock(tester, state: scriptedState(type: 'audio'));
      expect(_window, findsOneWidget);
      expect(_remote, findsNothing);
      expect(find.text('Ananya'), findsOneWidget);
      expect(find.byKey(const ValueKey('dock-status')), findsOneWidget);
      expect(find.text('00:07'), findsOneWidget);
      expect(tester.getSize(_window), const Size(156, 96));
      await dock.rig.tearDown(tester);
    });

    testWidgets('a low balance tints the window border', (tester) async {
      final dock = await _pumpDock(
        tester,
        state: scriptedState(lowBalance: true, secondsRemaining: 20),
      );
      final tinted = find.descendant(
        of: _window,
        matching: find.byWidgetPredicate((widget) {
          if (widget is! DecoratedBox) return false;
          final decoration = widget.decoration;
          if (decoration is! BoxDecoration) return false;
          final border = decoration.border;
          return border is Border && border.top.color == Palette.gold;
        }),
      );
      expect(tinted, findsOneWidget);
      dock.bloc.show(scriptedState());
      await tester.pump(tick);
      expect(tinted, findsNothing);
      await dock.rig.tearDown(tester);
    });

    testWidgets('Mute toggles the microphone through the bloc', (tester) async {
      final dock = await _pumpDock(tester);
      await tester.tap(find.byKey(const ValueKey('dock-mute')));
      await tester.pump(tick);
      expect(dock.bloc.events.whereType<ActiveCallMuteToggled>(), hasLength(1));
      expect(find.byType(LiveCallPage), findsNothing);
      expect(dock.bloc.hangUps, 0);
      await dock.rig.tearDown(tester);
    });

    testWidgets('End asks first and hangs up once on confirm', (tester) async {
      final dock = await _pumpDock(tester);
      await tester.tap(find.byKey(const ValueKey('dock-end')));
      await tester.pumpAndSettle();
      expect(find.text('End this call?'), findsOneWidget);
      expect(dock.bloc.hangUps, 0);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(dock.bloc.hangUps, 0);

      await tester.tap(find.byKey(const ValueKey('dock-end')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('End call'),
        ),
      );
      await tester.pumpAndSettle();
      expect(dock.bloc.hangUps, 1);
      await dock.rig.tearDown(tester);
    });

    testWidgets('the End and Mute buttons are off while the call is ending', (
      tester,
    ) async {
      final dock = await _pumpDock(tester);
      dock.bloc.show(ActiveCallEnding(call: scriptedCall(), rtc: scriptedRtc));
      await tester.pump(tick);
      await tester.tap(find.byKey(const ValueKey('dock-end')));
      await tester.tap(find.byKey(const ValueKey('dock-mute')));
      await tester.pumpAndSettle();
      expect(find.text('End this call?'), findsNothing);
      expect(dock.bloc.events.whereType<ActiveCallMuteToggled>(), isEmpty);
      await dock.rig.tearDown(tester);
    });
  });

  group('minimize and return', () {
    testWidgets('the window waits while the full screen shows and returns '
        'after Back, with the call untouched', (tester) async {
      final dock = await _pumpDock(tester);
      expect(_window, findsOneWidget);

      await _openPage(tester, dock);
      expect(find.byType(LiveCallPage), findsOneWidget);
      expect(_window, findsNothing);
      expect(_remote, findsOneWidget);
      expect(dock.rig.h.dockBloc.state, isA<CallDockScreenShown>());

      await tester.binding.handlePopRoute();
      await _flush(tester);
      expect(find.byType(LiveCallPage), findsNothing);
      expect(_window, findsOneWidget);
      expect(_remote, findsOneWidget);
      expect(dock.bloc.hangUps, 0);
      expect(dock.rtc.released, isFalse);
      await dock.rig.tearDown(tester);
    });

    testWidgets('a deferred app block keeps the call screen and says why', (
      tester,
    ) async {
      final dock = await _pumpDock(tester);
      await _openPage(tester, dock);
      dock.rig.h.appBlockDeferred = true;

      await tester.binding.handlePopRoute();
      await _flush(tester);
      expect(find.byType(LiveCallPage), findsOneWidget);
      expect(_window, findsNothing);
      expect(
        find.text('You can go back to the app after this call ends.'),
        findsOneWidget,
      );
      expect(dock.bloc.hangUps, 0);

      // The block clears: minimizing works as before.
      dock.rig.h.appBlockDeferred = false;
      await tester.binding.handlePopRoute();
      await _flush(tester);
      expect(find.byType(LiveCallPage), findsNothing);
      expect(_window, findsOneWidget);
      await dock.rig.tearDown(tester);
    });

    testWidgets('a block that turns on while the call is minimized brings the '
        'call screen back and says why', (tester) async {
      final dock = await _pumpDock(tester);
      expect(_window, findsOneWidget);

      dock.rig.h.statusBloc.set(
        const AppStatusBlocked(block: AppBlockMaintenance(), deferred: true),
      );
      await _flush(tester);
      expect(find.byType(LiveCallPage), findsOneWidget);
      expect(_window, findsNothing);
      expect(
        find.text('You can go back to the app after this call ends.'),
        findsOneWidget,
      );
      expect(dock.bloc.hangUps, 0);
      await dock.rig.tearDown(tester);
    });

    testWidgets('a block that turns on with the call screen open or no call '
        'minimized does nothing extra', (tester) async {
      final dock = await _pumpDock(tester);
      await _openPage(tester, dock);
      dock.rig.h.statusBloc.set(
        const AppStatusBlocked(block: AppBlockMaintenance(), deferred: true),
      );
      await _flush(tester);
      expect(find.byType(LiveCallPage), findsOneWidget);
      expect(
        find.text('You can go back to the app after this call ends.'),
        findsNothing,
      );
      await dock.rig.tearDown(tester);
    });

    testWidgets('a block that is not deferred leaves the floating window', (
      tester,
    ) async {
      final dock = await _pumpDock(tester);
      dock.rig.h.statusBloc.set(
        const AppStatusBlocked(block: AppBlockMaintenance(), deferred: false),
      );
      await _flush(tester);
      expect(find.byType(LiveCallPage), findsNothing);
      expect(_window, findsOneWidget);
      await dock.rig.tearDown(tester);
    });

    testWidgets('tapping the window returns to the full call screen with the '
        'remote video and the same clock', (tester) async {
      final dock = await _pumpDock(tester);
      await tester.tap(_window);
      await _flush(tester);
      expect(find.byType(LiveCallPage), findsOneWidget);
      expect(_window, findsNothing);
      expect(_remote, findsOneWidget);
      expect(tester.getSize(_remote), const Size(390, 844));
      expect(find.text('Age 24 · 00:07 · 40 coins/min'), findsOneWidget);
      expect(dock.bloc.hangUps, 0);
      await dock.rig.tearDown(tester);
    });

    testWidgets('the peer video is never mounted twice, over many round '
        'trips', (tester) async {
      final dock = await _pumpDock(tester);
      for (var i = 0; i < 3; i++) {
        await tester.tap(_window);
        await _flush(tester);
        expect(find.byType(LiveCallPage), findsOneWidget);
        expect(_remote, findsOneWidget);
        await tester.binding.handlePopRoute();
        await _flush(tester);
        expect(_window, findsOneWidget);
        expect(_remote, findsOneWidget);
      }
      expect(dock.rtc.remoteMaxLive, 1);
      await dock.rig.tearDown(tester);
    });

    testWidgets('go() away from the page keeps the call and the window, and '
        'the window still reopens the page', (tester) async {
      final dock = await _pumpDock(tester);
      await _openPage(tester, dock);
      dock.rig.router.go('/home');
      await _flush(tester);
      expect(find.byType(LiveCallPage), findsNothing);
      expect(_window, findsOneWidget);
      expect(dock.bloc.hangUps, 0);

      await tester.tap(_window);
      await _flush(tester);
      expect(find.byType(LiveCallPage), findsOneWidget);
      expect(dock.rtc.remoteMaxLive, 1);
      await dock.rig.tearDown(tester);
    });

    testWidgets('the window floats over other screens too', (tester) async {
      final dock = await _pumpDock(tester);
      dock.rig.router.go(AppRoutes.wallet);
      await _flush(tester);
      expect(find.text('wallet page'), findsOneWidget);
      expect(_window, findsOneWidget);
      await dock.rig.tearDown(tester);
    });
  });

  group('drag', () {
    testWidgets('dragging moves the window to the nearest edge and does not '
        'open the call', (tester) async {
      final dock = await _pumpDock(tester);
      final start = tester.getTopLeft(_window);
      expect(start.dx, greaterThan(195));

      final gesture = await tester.startGesture(tester.getCenter(_window));
      await gesture.moveBy(const Offset(-20, 10));
      await gesture.moveBy(const Offset(-260, 150));
      await tester.pump(tick);
      final held = tester.getRect(_window);
      expect(held.left, lessThan(start.dx));
      expect(held.top, greaterThan(start.dy));
      await gesture.up();
      await tester.pumpAndSettle();

      final end = tester.getRect(_window);
      expect(end.left, lessThan(20));
      expect(end.top, greaterThan(start.dy));
      expect(find.byType(LiveCallPage), findsNothing);
      expect(dock.bloc.hangUps, 0);

      // It keeps its place for the rest of the session.
      dock.bloc.show(scriptedState(elapsed: 9));
      await tester.pump(tick);
      expect(tester.getTopLeft(_window), end.topLeft);
      await dock.rig.tearDown(tester);
    });

    testWidgets('the window stays inside the screen', (tester) async {
      final dock = await _pumpDock(tester);
      final gesture = await tester.startGesture(tester.getCenter(_window));
      await gesture.moveBy(const Offset(-10, 10));
      await gesture.moveBy(const Offset(900, 3000));
      await tester.pump(tick);
      const screen = Rect.fromLTWH(0, 0, 390, 844);
      final rect = tester.getRect(_window);
      expect(screen.contains(rect.topLeft), isTrue);
      expect(screen.contains(rect.bottomRight), isTrue);
      await gesture.up();
      await tester.pumpAndSettle();
      await dock.rig.tearDown(tester);
    });
  });

  group('a call that ends while only the window shows it', () {
    testWidgets('an answered call opens the summary', (tester) async {
      final dock = await _pumpDock(tester);
      dock.rig.api.reply(
        'GET',
        '/calls/5',
        200,
        callBody(
          callJson(
            status: 'ended',
            answered: true,
            duration: 140,
            endReason: 'hangup',
          ),
        ),
      );
      final answered = callRecord(
        callJson(
          status: 'ended',
          answered: true,
          duration: 140,
          endReason: 'hangup',
        ),
      );
      dock.bloc.show(
        ActiveCallEnded(call: answered, reason: CallEndReason.peerEnded),
      );
      await _flush(tester);
      expect(_window, findsNothing);
      expect(find.byType(LiveCallPage), findsOneWidget);
      expect(find.byType(CallSummaryView), findsOneWidget);
      await dock.rig.tearDown(tester);
    });

    testWidgets('a call that never connected toasts the reason, opens no '
        'page and resets the call', (tester) async {
      final dock = await _pumpDock(
        tester,
        state: scriptedState(ringing: true, remoteUid: null),
      );
      dock.bloc.show(const ActiveCallEnded(reason: CallEndReason.noAnswer));
      await _flush(tester);
      expect(find.byType(LiveCallPage), findsNothing);
      expect(_window, findsNothing);
      expect(
        find.text(appText.callEndMessage(CallEndReason.noAnswer, null)!),
        findsOneWidget,
      );
      expect(dock.bloc.events.whereType<ActiveCallReset>(), hasLength(1));
      await dock.rig.tearDown(tester);
    });

    testWidgets('a session end shows neither a page nor a toast', (
      tester,
    ) async {
      final dock = await _pumpDock(tester);
      dock.bloc.show(const ActiveCallEnded(reason: CallEndReason.callEnded));
      // The bloc resets at once after a session end.
      dock.bloc.show(const ActiveCallIdle());
      await _flush(tester);
      expect(find.byType(LiveCallPage), findsNothing);
      expect(_window, findsNothing);
      expect(dock.bloc.events.whereType<ActiveCallReset>(), isEmpty);
      await dock.rig.tearDown(tester);
    });
  });

  group('item fixes', () {
    testWidgets('a video call with the camera on shows a camera-on chip', (
      tester,
    ) async {
      final dock = await _pumpDock(tester);
      expect(find.byKey(const ValueKey('dock-camera-on')), findsOneWidget);
      expect(find.text('Camera on'), findsOneWidget);
      dock.bloc.show(scriptedState(cameraOff: true));
      await tester.pump(tick);
      expect(find.byKey(const ValueKey('dock-camera-on')), findsNothing);
      dock.bloc.show(scriptedState(type: 'audio'));
      await tester.pump(tick);
      expect(find.byKey(const ValueKey('dock-camera-on')), findsNothing);
      await dock.rig.tearDown(tester);
    });

    testWidgets('the End question speaks for both sides and closes with the '
        'call, only its own route', (tester) async {
      final dock = await _pumpDock(tester);
      await tester.tap(find.byKey(const ValueKey('dock-end')));
      await tester.pumpAndSettle();
      expect(find.text('This ends the call for both of you.'), findsOneWidget);
      expect(find.text('Going back would leave the call.'), findsNothing);

      dock.bloc.show(const ActiveCallEnded(reason: CallEndReason.noAnswer));
      await _flush(tester);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('home'), findsOneWidget);
      expect(dock.bloc.hangUps, 0);
      await dock.rig.tearDown(tester);
    });

    testWidgets('a tap on the window is ignored while the End question is '
        'open', (tester) async {
      final dock = await _pumpDock(tester);
      await tester.tap(find.byKey(const ValueKey('dock-end')));
      await tester.pumpAndSettle();
      tester.widget<GestureDetector>(_window).onTap!();
      await _flush(tester);
      expect(find.byType(LiveCallPage), findsNothing);
      expect(find.byType(AlertDialog), findsOneWidget);
      await dock.rig.tearDown(tester);
    });

    testWidgets('a starting call shows its page and never a window', (
      tester,
    ) async {
      final dock = await _pumpDock(tester, state: const ActiveCallIdle());
      dock.bloc.show(const ActiveCallStarting(video: true, speakerOn: true));
      for (var i = 0; i < 4; i++) {
        await tester.pump(tick);
        expect(_window, findsNothing);
      }
      await _flush(tester);
      expect(find.byType(LiveCallPage), findsOneWidget);
      expect(_window, findsNothing);
      await dock.rig.tearDown(tester);
    });

    testWidgets('a call that starts while the old page is still closing '
        'still gets the full screen', (tester) async {
      final dock = await _pumpDock(tester);
      await _openPage(tester, dock);
      expect(find.byType(LiveCallPage), findsOneWidget);

      // The old call ends: its page starts to pop (an animation).
      dock.bloc.show(const ActiveCallIdle());
      await tester.pump(tick);
      await tester.pump(tick);
      expect(find.byType(LiveCallPage), findsOneWidget);
      dock.bloc.show(const ActiveCallStarting(video: true, speakerOn: true));
      await _flush(tester);
      // The old page is gone; the retry opens the new one.
      await _flush(tester);
      expect(find.byType(LiveCallPage), findsOneWidget);
      expect(dock.rig.h.dockBloc.state, isA<CallDockScreenShown>());
      await dock.rig.tearDown(tester);
    });

    testWidgets('minimizing a ringing call does not reopen it', (tester) async {
      final dock = await _pumpDock(
        tester,
        state: scriptedState(ringing: true, remoteUid: null),
      );
      await _openPage(tester, dock);
      await tester.binding.handlePopRoute();
      await _flush(tester);
      expect(find.byType(LiveCallPage), findsNothing);
      expect(_window, findsOneWidget);
      await dock.rig.tearDown(tester);
    });
  });

  group('the dock bloc', () {
    testWidgets('counts pages: hidden only after the last one is gone', (
      tester,
    ) async {
      final dock = await _pumpDock(tester, state: const ActiveCallIdle());
      final bloc = dock.rig.h.dockBloc;
      expect(bloc.state, isA<CallDockScreenHidden>());
      bloc
        ..add(const CallDockScreenAttached())
        ..add(const CallDockScreenAttached());
      await tester.pump(tick);
      expect(bloc.state, isA<CallDockScreenShown>());
      bloc.add(const CallDockScreenDetached());
      await tester.pump(tick);
      expect(bloc.state, isA<CallDockScreenShown>());
      bloc.add(const CallDockScreenDetached());
      await tester.pump(tick);
      expect(bloc.state, isA<CallDockScreenHidden>());
      // An extra detach cannot go below zero.
      bloc
        ..add(const CallDockScreenDetached())
        ..add(const CallDockScreenAttached());
      await tester.pump(tick);
      expect(bloc.state, isA<CallDockScreenShown>());
      await dock.rig.tearDown(tester);
    });
  });
}
