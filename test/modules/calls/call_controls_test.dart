// Regression tests for the in-call controls: media state chosen before the
// join, failed controls put back, headset routing, the peer's camera and
// microphone, a hang-up that can never stick, and the end-of-call texts.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_outcomes.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_target.dart';
import 'package:luvzy_app/modules/calls/domain/services/rtc_engine.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_event.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_state.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/widgets/live_call_sections.dart';

import '../../fakes/calls/call_fakes.dart';
import '../../fakes/calls/call_harness.dart';
import '../../fakes/calls/call_widgets.dart';

/// A callee in a running call (the call is `ongoing` from the accept).
Future<CallHarness> _ongoing(
  WidgetTester tester, {
  String type = 'video',
  CallPermissionResult permission = CallPermissionResult.granted,
}) async {
  final h = CallHarness(role: 'girl', permission: permission);
  h.api
    ..reply(
      'GET',
      '/calls/5',
      200,
      callBody(callJson(status: 'ongoing', direction: 'incoming', type: type)),
    )
    ..reply(
      'POST',
      '/calls/5/heartbeat',
      200,
      callBody(callJson(status: 'ongoing', direction: 'incoming', type: type)),
    )
    ..reply(
      'POST',
      '/calls/5/end',
      200,
      callBody(callJson(status: 'ended', endReason: 'hangup')),
    );
  await h.acceptCall(tester, type: type);
  return h;
}

Future<void> _toggle(
  WidgetTester tester,
  CallHarness h,
  ActiveCallEvent event,
) async {
  h.bloc.add(event);
  await tester.pump(tick);
}

/// An `ended` call the server reports, answered or not.
Map<String, Object?> _endedJson({
  required String reason,
  String status = 'ended',
  String direction = 'outgoing',
  bool answered = true,
}) => {
  ...callJson(status: status, direction: direction, endReason: reason),
  'answered_at': answered ? '2026-11-19T10:00:05+00:00' : null,
};

void main() {
  group('media chosen before the channel is joined', () {
    testWidgets('mute, camera and speaker picked while starting reach join', (
      tester,
    ) async {
      final h = CallHarness();
      h.api.reply('POST', '/calls', 201, sessionBody(callJson()));
      h.api.hold('/calls');
      h.bloc.add(const OutgoingCallRequested(StartCallRequest.random()));
      await tester.pump(tick);
      h.bloc.add(const OutgoingCallConfirmed());
      await tester.pump(tick);
      expect(h.phase, CallPhase.starting);
      var starting = h.state as ActiveCallStarting;
      expect(starting.speakerOn, isTrue, reason: 'video defaults to speaker');

      await _toggle(tester, h, const ActiveCallMuteToggled());
      await _toggle(tester, h, const ActiveCallCameraToggled());
      await _toggle(tester, h, const ActiveCallSpeakerToggled());
      starting = h.state as ActiveCallStarting;
      expect(starting.muted, isTrue);
      expect(starting.cameraOff, isTrue);
      expect(starting.speakerOn, isFalse);

      h.api.release('/calls');
      await tester.pump(tick);
      await tester.pump(tick);
      expect(h.phase, CallPhase.ringing);
      expect(h.rtc.joinedMuted, isTrue);
      expect(h.rtc.joinedCameraOff, isTrue);
      expect(h.rtc.joinedSpeakerOn, isFalse);
      expect(h.live.muted, isTrue, reason: 'the choice survives the join');
      expect(h.live.cameraOff, isTrue);
      expect(h.live.speakerOn, isFalse);
      await h.close(tester);
    });

    testWidgets('accepting keeps what was picked while starting', (
      tester,
    ) async {
      final h = CallHarness(role: 'girl');
      h.api
        ..reply(
          'POST',
          '/calls/5/accept',
          200,
          sessionBody(callJson(status: 'ongoing', direction: 'incoming')),
        )
        ..reply(
          'POST',
          '/calls/5/heartbeat',
          200,
          callBody(callJson(status: 'ongoing', direction: 'incoming')),
        )
        ..hold('/calls/5/accept');
      h.bloc.add(
        IncomingCallAcceptRequested(
          callRecord(callJson(direction: 'incoming')),
        ),
      );
      await tester.pump(tick);
      expect(h.phase, CallPhase.starting);
      await _toggle(tester, h, const ActiveCallCameraToggled());
      await _toggle(tester, h, const ActiveCallSpeakerToggled());
      h.api.release('/calls/5/accept');
      await tester.pump(tick);
      await tester.pump(tick);
      expect(h.rtc.joinedCameraOff, isTrue);
      expect(h.rtc.joinedSpeakerOn, isFalse);
      expect(h.live.cameraOff, isTrue);
      expect(h.live.speakerOn, isFalse);
      await h.close(tester);
    });
  });

  group('a control the engine refuses is put back', () {
    testWidgets('mic: reverted and reported once', (tester) async {
      final h = await _ongoing(tester);
      h.rtc.failMute = true;
      await _toggle(tester, h, const ActiveCallMuteToggled());
      expect(h.live.muted, isFalse);
      expect(h.live.controlIssue, CallControlIssue.microphone);
      expect(h.live.controlSeq, 1);
      await h.close(tester);
    });

    testWidgets('speaker: reverted and reported', (tester) async {
      final h = await _ongoing(tester);
      expect(h.live.speakerOn, isTrue);
      h.rtc.failSpeaker = true;
      await _toggle(tester, h, const ActiveCallSpeakerToggled());
      expect(h.live.speakerOn, isTrue);
      expect(h.live.controlIssue, CallControlIssue.speaker);
      await h.close(tester);
    });

    testWidgets('camera off refused: stays on, generic failure', (
      tester,
    ) async {
      final h = await _ongoing(tester);
      h.rtc.failCamera = true;
      await _toggle(tester, h, const ActiveCallCameraToggled());
      expect(h.live.cameraOff, isFalse);
      expect(h.live.controlIssue, CallControlIssue.camera);
      await h.close(tester);
    });

    testWidgets('camera on refused while access is gone: permission message', (
      tester,
    ) async {
      final h = await _ongoing(tester);
      await _toggle(tester, h, const ActiveCallCameraToggled());
      expect(h.live.cameraOff, isTrue);
      h.rtc.failCamera = true;
      h.permissions.result = CallPermissionResult.permanentlyDenied;
      await _toggle(tester, h, const ActiveCallCameraToggled());
      await tester.pump(tick);
      expect(h.live.cameraOff, isTrue, reason: 'it did not turn on');
      expect(h.live.controlIssue, CallControlIssue.cameraPermission);
      await h.close(tester);
    });

    testWidgets('mic on refused while access is gone: permission message', (
      tester,
    ) async {
      final h = await _ongoing(tester, type: 'audio');
      await _toggle(tester, h, const ActiveCallMuteToggled());
      expect(h.live.muted, isTrue);
      h.rtc.failMute = true;
      h.permissions.result = CallPermissionResult.denied;
      await _toggle(tester, h, const ActiveCallMuteToggled());
      await tester.pump(tick);
      expect(h.live.muted, isTrue);
      expect(h.live.controlIssue, CallControlIssue.microphonePermission);
      await h.close(tester);
    });

    testWidgets('flip: guarded while the camera is off, caught on failure', (
      tester,
    ) async {
      final h = await _ongoing(tester);
      await _toggle(tester, h, const ActiveCallCameraToggled());
      await _toggle(tester, h, const ActiveCallCameraSwitched());
      expect(h.rtc.switches, 0, reason: 'no camera, nothing to flip');
      expect(h.live.controlSeq, 0);

      await _toggle(tester, h, const ActiveCallCameraToggled());
      h.rtc.failFlip = true;
      await _toggle(tester, h, const ActiveCallCameraSwitched());
      expect(h.live.controlIssue, CallControlIssue.flip);
      expect(tester.takeException(), isNull);
      await h.close(tester);
    });

    testWidgets('an audio call has no camera to toggle or flip', (
      tester,
    ) async {
      final h = await _ongoing(tester, type: 'audio');
      await _toggle(tester, h, const ActiveCallCameraToggled());
      await _toggle(tester, h, const ActiveCallCameraSwitched());
      expect(h.live.cameraOff, isFalse);
      expect(h.rtc.cameraOff, isNull);
      expect(h.rtc.switches, 0);
      await h.close(tester);
    });
  });

  group('what the engine reports', () {
    testWidgets('a headset taking over shows the real output', (tester) async {
      final h = await _ongoing(tester);
      expect(h.live.speakerOn, isTrue);
      h.rtc.emit(const RtcAudioRouteChanged(speaker: false));
      await tester.pump(tick);
      expect(h.live.speakerOn, isFalse);
      h.rtc.emit(const RtcAudioRouteChanged(speaker: true));
      await tester.pump(tick);
      expect(h.live.speakerOn, isTrue);
      await h.close(tester);
    });

    testWidgets('the peer camera and microphone are tracked', (tester) async {
      final h = await _ongoing(tester);
      h.rtc.emit(const RtcRemoteJoined(77));
      await tester.pump(tick);
      expect(h.live.remoteCameraOff, isFalse);
      h.rtc.emit(const RtcRemoteVideoChanged(77, off: true));
      h.rtc.emit(const RtcRemoteAudioChanged(77, muted: true));
      await tester.pump(tick);
      expect(h.live.remoteCameraOff, isTrue);
      expect(h.live.remoteMuted, isTrue);
      h.rtc.emit(const RtcRemoteVideoChanged(77, off: false));
      h.rtc.emit(const RtcRemoteAudioChanged(77, muted: false));
      await tester.pump(tick);
      expect(h.live.remoteCameraOff, isFalse);
      expect(h.live.remoteMuted, isFalse);
      // Another uid is not the peer.
      h.rtc.emit(const RtcRemoteVideoChanged(5, off: true));
      await tester.pump(tick);
      expect(h.live.remoteCameraOff, isFalse);
      await h.close(tester);
    });
  });

  group('hang-up never sticks', () {
    testWidgets('a hung leaveChannel still ends the call', (tester) async {
      final h = await _ongoing(tester);
      h.rtc.hangLeave = true;
      h.bloc.add(const ActiveCallHangUpRequested());
      await tester.pump(tick);
      expect(h.phase, CallPhase.ending);
      await tester.pump(const Duration(seconds: 4));
      await tester.pump(tick);
      expect(h.phase, CallPhase.ended);
      expect(h.api.sent('POST', '/calls/5/end'), hasLength(1));
      expect(h.rtc.released, isTrue);
      await h.close(tester);
    });

    testWidgets('a leave that throws still ends the call', (tester) async {
      final h = await _ongoing(tester);
      h.rtc.throwLeave = true;
      h.bloc.add(const ActiveCallHangUpRequested());
      await tester.pump(tick);
      await tester.pump(tick);
      expect(h.phase, CallPhase.ended);
      expect(h.rtc.released, isTrue);
      await h.close(tester);
    });

    testWidgets('a server that never answers does not hold the screen', (
      tester,
    ) async {
      final h = await _ongoing(tester);
      h.api.hold('/calls/5/end');
      h.bloc.add(const ActiveCallHangUpRequested());
      await tester.pump(tick);
      expect(h.phase, CallPhase.ending);
      await tester.pump(const Duration(seconds: 7));
      await tester.pump(tick);
      expect(h.phase, CallPhase.ended);
      expect(h.rtc.released, isTrue);
      h.api.release('/calls/5/end');
      await h.close(tester);
    });

    testWidgets('hanging up while the call is created cancels it after', (
      tester,
    ) async {
      final h = CallHarness();
      h.api
        ..reply('POST', '/calls', 201, sessionBody(callJson()))
        ..reply(
          'POST',
          '/calls/5/end',
          200,
          callBody(callJson(status: 'cancelled')),
        )
        ..hold('/calls');
      h.bloc.add(const OutgoingCallRequested(StartCallRequest.random()));
      await tester.pump(tick);
      h.bloc.add(const OutgoingCallConfirmed());
      await tester.pump(tick);
      h.bloc.add(const ActiveCallHangUpRequested());
      await tester.pump(tick);
      expect(h.phase, CallPhase.ended);
      h.api.release('/calls');
      await tester.pump(tick);
      await tester.pump(tick);
      expect(h.api.sent('POST', '/calls/5/end'), hasLength(1));
      expect(h.api.sent('POST', '/calls/5/cancel'), isEmpty);
      expect(h.rtc.joined, isFalse, reason: 'the withdrawn call never joins');
      await h.close(tester);
    });

    testWidgets('an end that fails falls back to cancel', (tester) async {
      final h = CallHarness();
      h.api
        ..reply('POST', '/calls', 201, sessionBody(callJson()))
        ..reply('POST', '/calls/5/end', 500, {'message': 'boom'})
        ..reply(
          'POST',
          '/calls/5/cancel',
          200,
          callBody(callJson(status: 'cancelled')),
        )
        ..hold('/calls');
      h.bloc.add(const OutgoingCallRequested(StartCallRequest.random()));
      await tester.pump(tick);
      h.bloc.add(const OutgoingCallConfirmed());
      await tester.pump(tick);
      h.bloc.add(const ActiveCallHangUpRequested());
      await tester.pump(tick);
      h.api.release('/calls');
      await tester.pump(tick);
      await tester.pump(tick);
      expect(h.api.sent('POST', '/calls/5/cancel'), hasLength(1));
      expect(h.api.sent('POST', '/calls/5/end'), hasLength(1));
      await h.close(tester);
    });
  });

  group('hang-up during the join and other races', () {
    Future<CallHarness> ringingOutgoing(
      WidgetTester tester, {
      FakeRtc? rtc,
      FakeBackgroundService? background,
    }) async {
      final h = CallHarness(rtcEngine: rtc, backgroundService: background);
      h.api
        ..reply('POST', '/calls', 201, sessionBody(callJson()))
        ..reply('GET', '/calls/5', 200, callBody(callJson()))
        ..reply(
          'POST',
          '/calls/5/end',
          200,
          callBody(callJson(status: 'cancelled')),
        )
        ..reply(
          'POST',
          '/calls/5/cancel',
          200,
          callBody(callJson(status: 'cancelled')),
        );
      await h.placeCall(tester);
      return h;
    }

    testWidgets('a hang-up while the join is pending ends once, cleanly', (
      tester,
    ) async {
      final rtc = FakeRtc()..joinGate = Completer<void>();
      final h = await ringingOutgoing(tester, rtc: rtc);
      expect(h.rtc.joined, isFalse, reason: 'the join is still pending');
      final states = <ActiveCallState>[];
      final sub = h.bloc.stream.listen(states.add);

      h.bloc.add(const ActiveCallHangUpRequested());
      await tester.pump(tick);
      await tester.pump(tick);
      expect(h.phase, CallPhase.ended);
      expect(rtc.released, isTrue);
      expect(h.background.stops, greaterThanOrEqualTo(1));

      // The join now fails because the engine is gone.
      rtc.joinGate!.complete();
      await tester.pump(tick);
      await tester.pump(tick);
      expect(h.phase, CallPhase.ended);
      expect(states.whereType<ActiveCallEnded>(), hasLength(1));
      expect(
        states.whereType<ActiveCallEnding>(),
        hasLength(1),
        reason: 'no second ending after the failed join',
      );
      expect(endMessageOf(h.state), isNull, reason: 'not "could not connect"');
      expect(h.api.sent('POST', '/calls/5/end'), hasLength(1));
      unawaited(sub.cancel());
      await h.close(tester);
    });

    testWidgets('a hang-up while the service starts stops it afterwards', (
      tester,
    ) async {
      final background = FakeBackgroundService()..startGate = Completer<void>();
      final h = await ringingOutgoing(tester, background: background);
      expect(background.starts, [true]);
      h.bloc.add(const ActiveCallHangUpRequested());
      await tester.pump(tick);
      await tester.pump(tick);
      expect(h.phase, CallPhase.ended);
      final stopsBefore = background.stops;
      background.startGate!.complete();
      await tester.pump(tick);
      await tester.pump(tick);
      expect(background.stops, greaterThan(stopsBefore));
      expect(h.rtc.joined, isFalse, reason: 'no join after the hang-up');
      expect(h.api.sent('POST', '/calls/5/end'), hasLength(1));
      await h.close(tester);
    });

    testWidgets('hanging up a ringing call uses end, not cancel', (
      tester,
    ) async {
      final h = await ringingOutgoing(tester);
      expect(h.phase, CallPhase.ringing);
      h.bloc.add(const ActiveCallHangUpRequested());
      await tester.pump(tick);
      await tester.pump(tick);
      expect(h.phase, CallPhase.ended);
      expect(h.api.sent('POST', '/calls/5/end'), hasLength(1));
      expect(h.api.sent('POST', '/calls/5/cancel'), isEmpty);
      await h.close(tester);
    });

    testWidgets('quick camera toggles reach the engine in order', (
      tester,
    ) async {
      final h = await _ongoing(tester);
      h.rtc.cameraGate = Completer<void>();
      h.bloc.add(const ActiveCallCameraToggled());
      h.bloc.add(const ActiveCallCameraToggled());
      await tester.pump(tick);
      expect(h.live.cameraOff, isFalse, reason: 'off, then on again');
      h.rtc.cameraGate!.complete();
      await tester.pump(tick);
      await tester.pump(tick);
      expect(h.rtc.cameraCalls, [true, false]);
      expect(h.live.cameraOff, isFalse);
      expect(h.rtc.cameraOff, isFalse);
      await h.close(tester);
    });

    testWidgets('a toggle made during the join is applied by the engine', (
      tester,
    ) async {
      final rtc = FakeRtc()..joinGate = Completer<void>();
      final h = await ringingOutgoing(tester, rtc: rtc);
      await _toggle(tester, h, const ActiveCallMuteToggled());
      await _toggle(tester, h, const ActiveCallSpeakerToggled());
      expect(h.live.muted, isTrue);
      expect(h.live.speakerOn, isFalse);
      rtc.joinGate!.complete();
      await tester.pump(tick);
      await tester.pump(tick);
      expect(h.live.muted, isTrue, reason: 'the join did not undo it');
      expect(h.live.speakerOn, isFalse);
      expect(rtc.muted, isTrue);
      expect(rtc.speakerOn, isFalse);
      await h.close(tester);
    });

    testWidgets('the heartbeat keeps running while the app is paused', (
      tester,
    ) async {
      final h = await _ongoing(tester);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump(const Duration(seconds: 16));
      expect(h.api.sent('POST', '/calls/5/heartbeat'), hasLength(1));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pump(const Duration(seconds: 15));
      expect(h.api.sent('POST', '/calls/5/heartbeat'), hasLength(2));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await h.close(tester);
    });
  });

  group('end reasons', () {
    Future<String?> endedWith(
      WidgetTester tester,
      Map<String, Object?> json,
    ) async {
      final h = await _ongoing(tester);
      h.api.reply('POST', '/calls/5/heartbeat', 200, callBody(json));
      h.bloc.add(const ActiveCallHeartbeatDue());
      await tester.pump(tick);
      await tester.pump(tick);
      final message = endMessageOf(h.state);
      await h.close(tester);
      return message;
    }

    testWidgets('timeout without an answer: nobody picked up', (tester) async {
      expect(
        await endedWith(
          tester,
          _endedJson(reason: 'timeout', status: 'missed', answered: false),
        ),
        'Ananya did not answer.',
      );
    });

    testWidgets('timeout on a connected call is a connection problem', (
      tester,
    ) async {
      expect(
        await endedWith(tester, _endedJson(reason: 'timeout')),
        'Call ended because the connection was lost.',
      );
    });

    testWidgets('connection_lost on a connected call', (tester) async {
      expect(
        await endedWith(tester, _endedJson(reason: 'connection_lost')),
        'Call ended because the connection was lost.',
      );
    });

    testWidgets('the caller sees the balance ran out, the callee a plain end', (
      tester,
    ) async {
      expect(
        await endedWith(
          tester,
          _endedJson(reason: 'insufficient_balance', direction: 'outgoing'),
        ),
        'Call ended because your coin balance ran out.',
      );
      expect(
        await endedWith(
          tester,
          _endedJson(reason: 'insufficient_balance', direction: 'incoming'),
        ),
        'The call ended.',
      );
    });

    testWidgets('the peer hanging up names them', (tester) async {
      expect(
        await endedWith(tester, _endedJson(reason: 'hangup')),
        'Ananya ended the call.',
      );
    });

    testWidgets('rejected, cancelled and blocked keep their texts', (
      tester,
    ) async {
      expect(
        await endedWith(
          tester,
          _endedJson(reason: 'rejected', status: 'rejected', answered: false),
        ),
        'Ananya declined the call.',
      );
      expect(
        await endedWith(
          tester,
          _endedJson(reason: 'cancelled', status: 'cancelled', answered: false),
        ),
        'The call was cancelled.',
      );
      expect(
        await endedWith(
          tester,
          _endedJson(reason: 'blocked', status: 'failed', answered: false),
        ),
        'This call could not be connected.',
      );
      expect(
        await endedWith(tester, _endedJson(reason: 'ineligible')),
        'The call ended.',
        reason: 'an answered call was not "not connected"',
      );
      expect(
        await endedWith(
          tester,
          _endedJson(reason: 'ineligible', status: 'failed', answered: false),
        ),
        'Ananya is not available right now.',
        reason: 'the callee went offline while the caller rang',
      );
      expect(
        await endedWith(
          tester,
          _endedJson(
            reason: 'ineligible',
            status: 'failed',
            answered: false,
            direction: 'incoming',
          ),
        ),
        'This call could not be connected.',
        reason: 'the host who went offline keeps the neutral text',
      );
    });
  });

  group('live screen', () {
    testWidgets('the starting view shows the toggles the member made', (
      tester,
    ) async {
      await pumpLive(
        tester,
        const ActiveCallStarting(
          video: true,
          speakerOn: false,
          muted: true,
          cameraOff: true,
        ),
      );
      expect(find.text('Muted'), findsOneWidget);
      expect(find.text('Camera off'), findsOneWidget);
      expect(find.text('Speaker off'), findsOneWidget);
    });

    testWidgets('flip is inert while the camera is off', (tester) async {
      final bloc = await pumpLive(tester, scriptedState(cameraOff: true));
      await tester.tap(find.text('Flip'));
      await tester.pump(tick);
      expect(
        bloc.events.whereType<ActiveCallCameraSwitched>(),
        isEmpty,
        reason: 'the button is off',
      );
    });

    testWidgets('flip works while the camera is on', (tester) async {
      final bloc = await pumpLive(tester, scriptedState());
      await tester.tap(find.text('Flip'));
      await tester.pump(tick);
      expect(bloc.events.whereType<ActiveCallCameraSwitched>(), hasLength(1));
    });

    testWidgets('flip is inert while the call is still being set up', (
      tester,
    ) async {
      final bloc = await pumpLive(
        tester,
        const ActiveCallStarting(video: true, speakerOn: true),
      );
      await tester.tap(find.text('Flip'));
      await tester.pump(tick);
      expect(bloc.events.whereType<ActiveCallCameraSwitched>(), isEmpty);
    });

    testWidgets('a peer with the camera off shows their avatar, not video', (
      tester,
    ) async {
      final call = scriptedCall();
      await pumpLive(
        tester,
        ActiveCallOngoing(
          call: call,
          rtc: scriptedRtc,
          remoteUid: 12,
          remoteCameraOff: true,
          speakerOn: true,
          elapsedSeconds: 7,
          balance: 560,
        ),
      );
      expect(find.byKey(const ValueKey('remote-view')), findsNothing);
      expect(find.byKey(const ValueKey('call-center-avatar')), findsOneWidget);
      expect(find.text('Ananya turned the camera off'), findsOneWidget);
    });

    testWidgets('a muted peer gets a small badge, an unmuted one none', (
      tester,
    ) async {
      final call = scriptedCall();
      await pumpLive(
        tester,
        ActiveCallOngoing(
          call: call,
          rtc: scriptedRtc,
          remoteUid: 12,
          remoteMuted: true,
          speakerOn: true,
          elapsedSeconds: 7,
          balance: 560,
        ),
      );
      expect(find.byType(PeerMutedPill), findsOneWidget);
      expect(find.text('Ananya is muted'), findsOneWidget);
      expect(find.byKey(const ValueKey('remote-view')), findsOneWidget);
    });

    testWidgets('no badge when the peer is not muted', (tester) async {
      await pumpLive(tester, scriptedState());
      expect(find.byType(PeerMutedPill), findsNothing);
    });

    testWidgets('a refused control shows a toast', (tester) async {
      final call = scriptedCall();
      final bloc = await pumpLive(tester, scriptedState());
      bloc.show(
        ActiveCallOngoing(
          call: call,
          rtc: scriptedRtc,
          remoteUid: 12,
          speakerOn: true,
          elapsedSeconds: 7,
          balance: 560,
          controlIssue: CallControlIssue.microphone,
          controlSeq: 1,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        find.text('The microphone could not be switched. Try again.'),
        findsOneWidget,
      );
      bloc.show(
        ActiveCallOngoing(
          call: call,
          rtc: scriptedRtc,
          remoteUid: 12,
          speakerOn: true,
          elapsedSeconds: 8,
          balance: 560,
          controlIssue: CallControlIssue.cameraPermission,
          controlSeq: 2,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        find.text('Microphone and camera access are needed for video calls.'),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 4));
    });
  });
}
