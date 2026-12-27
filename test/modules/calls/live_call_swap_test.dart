// Tapping the small video swaps the big and the small one on this device
// only: no event, no engine call, no video view rebuilt.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_state.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/call_pip_event.dart';

import '../../fakes/calls/call_fakes.dart';
import '../../fakes/calls/call_harness.dart';
import '../../fakes/calls/call_widgets.dart';

final _remote = find.byKey(const ValueKey('remote-view'));
final _local = find.byKey(const ValueKey('local-view'));
final _preview = find.byKey(const ValueKey('local-preview'));
const _full = Size(390, 844);

Future<ScriptedActiveCallBloc> _pump(
  WidgetTester tester,
  FakeRtc rtc, [
  ActiveCallState? state,
]) => pumpLive(tester, state ?? scriptedState(), rtc: rtc);

Future<void> _tapSmall(WidgetTester tester) async {
  await tester.tap(_preview);
  await tester.pump(tick);
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  testWidgets('a tap swaps the big and the small video, a second tap swaps '
      'back', (tester) async {
    final rtc = FakeRtc()..countViews = true;
    await _pump(tester, rtc);
    final small = tester.getSize(_local);
    expect(tester.getSize(_remote), _full);
    expect(small.width, lessThan(200));

    await _tapSmall(tester);
    expect(tester.getSize(_local), _full);
    expect(tester.getSize(_remote), small);

    await _tapSmall(tester);
    expect(tester.getSize(_remote), _full);
    expect(tester.getSize(_local), small);
  });

  testWidgets('a swap sends nothing: no bloc event, no engine control', (
    tester,
  ) async {
    final rtc = FakeRtc()..countViews = true;
    final bloc = await _pump(tester, rtc);
    for (var i = 0; i < 3; i++) {
      await _tapSmall(tester);
    }
    expect(bloc.events, isEmpty);
    expect(bloc.hangUps, 0);
    expect(rtc.muted, isNull);
    expect(rtc.cameraOff, isNull);
    expect(rtc.cameraCalls, isEmpty);
    expect(rtc.speakerOn, isNull);
    expect(rtc.switches, 0);
    expect(rtc.released, isFalse);
  });

  testWidgets('no video view is rebuilt or mounted twice over many swaps', (
    tester,
  ) async {
    final rtc = FakeRtc()..countViews = true;
    await _pump(tester, rtc);
    expect(rtc.remoteInits, 1);
    expect(rtc.localInits, 1);
    for (var i = 0; i < 5; i++) {
      await _tapSmall(tester);
    }
    expect(rtc.remoteInits, 1, reason: 'the remote view kept its element');
    expect(rtc.localInits, 1, reason: 'the local view kept its element');
    expect(rtc.remoteMaxLive, 1);
    expect(rtc.remoteLive, 1);
    expect(rtc.localLive, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a drag moves the small video and never swaps', (tester) async {
    final rtc = FakeRtc()..countViews = true;
    await _pump(tester, rtc);
    final small = tester.getSize(_local);
    final start = tester.getTopLeft(_preview);
    final gesture = await tester.startGesture(tester.getCenter(_preview));
    await gesture.moveBy(const Offset(-30, 40));
    await gesture.moveBy(const Offset(-200, 300));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(_preview), isNot(start));
    expect(tester.getSize(_remote), _full);
    expect(tester.getSize(_local), small);
  });

  testWidgets('with the camera off there is nothing to swap', (tester) async {
    final rtc = FakeRtc()..countViews = true;
    await _pump(tester, rtc, scriptedState(cameraOff: true));
    expect(_local, findsNothing);
    await _tapSmall(tester);
    expect(tester.getSize(_remote), _full);
    expect(rtc.remoteInits, 1);
  });

  testWidgets('while the peer camera is off the default layout shows; the '
      'swap comes back with the video', (tester) async {
    final rtc = FakeRtc()..countViews = true;
    final bloc = await _pump(tester, rtc);
    await _tapSmall(tester);
    expect(tester.getSize(_local), _full);

    bloc.show(
      ActiveCallOngoing(
        call: scriptedCall(),
        rtc: scriptedRtc,
        remoteUid: 12,
        remoteCameraOff: true,
        elapsedSeconds: 8,
      ),
    );
    await tester.pump(tick);
    await tester.pump(const Duration(milliseconds: 300));
    expect(_remote, findsNothing);
    expect(find.text('Ananya'), findsWidgets);
    expect(tester.getSize(_local).width, lessThan(200));

    bloc.show(scriptedState());
    await tester.pump(tick);
    await tester.pump(const Duration(milliseconds: 300));
    expect(_remote, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an ending call returns to the default layout', (tester) async {
    final rtc = FakeRtc()..countViews = true;
    final bloc = await _pump(tester, rtc);
    await _tapSmall(tester);
    expect(tester.getSize(_local), _full);
    bloc.show(ActiveCallEnding(call: scriptedCall(), rtc: scriptedRtc));
    await tester.pump(tick);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.getSize(_local).width, lessThan(200));
  });

  testWidgets('Picture-in-Picture shows the peer even while swapped', (
    tester,
  ) async {
    final rtc = FakeRtc()..countViews = true;
    final bloc = await _pump(tester, rtc);
    bloc.harness.pipBloc.add(const CallPipStarted());
    await tester.pump(tick);
    await _tapSmall(tester);
    expect(tester.getSize(_local), _full);

    bloc.harness.pip.emitChange(inPip: true);
    await tester.pump(tick);
    await tester.pump(tick);
    expect(_remote, findsOneWidget);
    expect(_local, findsNothing);
    expect(tester.getSize(_remote), _full);
    expect(rtc.remoteInits, 1, reason: 'the remote view kept its element');

    bloc.harness.pip.emitChange(inPip: false);
    await tester.pump(tick);
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    expect(_remote, findsOneWidget);
    expect(rtc.remoteInits, 1);
  });

  testWidgets('a reopened screen starts in the default layout', (tester) async {
    final rtc = FakeRtc()..countViews = true;
    await _pump(tester, rtc);
    await _tapSmall(tester);
    expect(tester.getSize(_local), _full);
    await tester.pumpWidget(const SizedBox.shrink());
    await _pump(tester, rtc);
    expect(tester.getSize(_remote), _full);
  });

  testWidgets('an audio call has no preview to tap', (tester) async {
    final rtc = FakeRtc()..countViews = true;
    await _pump(tester, rtc, scriptedState(type: 'audio'));
    expect(_preview, findsNothing);
  });
}
