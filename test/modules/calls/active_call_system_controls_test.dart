// The system side of a call (notification, Picture-in-Picture): what the call
// pushes to it, how its actions map onto the call, and when the background
// service starts.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_record.dart';
import 'package:luvzy_app/modules/calls/domain/entities/ongoing_call_ui.dart';
import 'package:luvzy_app/modules/calls/domain/services/rtc_engine.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_event.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_state.dart';

import '../../fakes/calls/call_fakes.dart';
import '../../fakes/calls/call_harness.dart';
import '../../fakes/core/fake_http_adapter.dart';

Future<CallHarness> _ringingOutgoing(WidgetTester tester) async {
  final h = CallHarness();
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

void main() {
  testWidgets('a ringing call starts the service once and tells the system', (
    tester,
  ) async {
    final h = await _ringingOutgoing(tester);
    expect(h.state, isA<ActiveCallRinging>());
    expect(h.background.starts, hasLength(1));
    expect(h.systemControls.last.phase, OngoingCallPhase.ringing);
    await h.close(tester);
  });

  testWidgets('hang up from the system ends the call and clears it', (
    tester,
  ) async {
    final h = await _ringingOutgoing(tester);
    h.systemControls.raise(CallControlAction.hangUp);
    await tester.pump(tick);
    expect(h.api.sent('POST', '/calls/5/end'), hasLength(1));
    expect(h.background.stops, greaterThan(0));
    await h.close(tester);
    expect(h.systemControls.last, OngoingCallSnapshot.none);
  });

  testWidgets('mute and unmute are set-actions', (tester) async {
    final h = await _ringingOutgoing(tester);
    h.systemControls.raise(CallControlAction.unmute);
    await tester.pump(tick);
    expect(h.live.muted, isFalse);
    h.systemControls.raise(CallControlAction.mute);
    h.systemControls.raise(CallControlAction.mute);
    await tester.pump(tick);
    expect(h.live.muted, isTrue);
    expect(h.systemControls.last.muted, isTrue);
    h.systemControls.raise(CallControlAction.unmute);
    await tester.pump(tick);
    expect(h.live.muted, isFalse);
    await h.close(tester);
  });

  testWidgets('a hang-up while the service starts leaves it stopped', (
    tester,
  ) async {
    final background = FakeBackgroundService()..startGate = Completer();
    final h = CallHarness(backgroundService: background);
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
    h.bloc.add(const ActiveCallHangUpRequested());
    await tester.pump(tick);
    background.startGate!.complete();
    await tester.pump(tick);
    expect(background.stops, greaterThan(0));
    await h.close(tester);
  });

  testWidgets(
    'snapshots follow ringing, ongoing, ending, none and never repeat per '
    'clock tick',
    (tester) async {
      final h = CallHarness();
      var polls = 0;
      h.api
        ..reply('POST', '/calls', 201, sessionBody(callJson()))
        ..reply(
          'POST',
          '/calls/5/end',
          200,
          callBody(callJson(status: 'ended', endReason: 'hangup')),
        )
        ..reply(
          'POST',
          '/calls/5/heartbeat',
          200,
          callBody(callJson(status: 'ongoing')),
        );
      h.api.on('GET', '/calls/5', (_) {
        polls++;
        return FakeResponse.json(
          200,
          callBody(callJson(status: polls < 2 ? 'ringing' : 'ongoing')),
        );
      });
      await h.placeCall(tester);
      expect(h.systemControls.updates.map((s) => s.phase), [
        OngoingCallPhase.ringing,
      ]);
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 2));
      expect(h.state, isA<ActiveCallOngoing>());
      final afterAnswer = h.systemControls.updates.length;
      expect(h.systemControls.last.phase, OngoingCallPhase.ongoing);
      expect(h.systemControls.last.ongoingSince, isNotNull);

      // Seconds of clock ticks (elapsedSeconds changes on each one) push
      // nothing new to the system side.
      final elapsedBefore = h.live.elapsedSeconds;
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      expect(h.live.elapsedSeconds, greaterThan(elapsedBefore));
      expect(h.systemControls.updates, hasLength(afterAnswer));

      h.bloc.add(const ActiveCallHangUpRequested());
      await tester.pump(tick);
      await tester.pump(tick);

      final phases = h.systemControls.updates.map((s) => s.phase).toList();
      expect(phases.first, OngoingCallPhase.ringing);
      expect(phases.last, OngoingCallPhase.none);
      expect(
        phases,
        containsAllInOrder([
          OngoingCallPhase.ringing,
          OngoingCallPhase.ongoing,
          OngoingCallPhase.ending,
          OngoingCallPhase.none,
        ]),
      );
      // Never two equal neighbours.
      for (var i = 1; i < h.systemControls.updates.length; i++) {
        expect(
          h.systemControls.updates[i],
          isNot(h.systemControls.updates[i - 1]),
        );
      }
      // The answer time is set once and carried unchanged.
      final since = h.systemControls.updates
          .where((s) => s.ongoingSince != null)
          .map((s) => s.ongoingSince)
          .toSet();
      expect(since, hasLength(1));
      await h.close(tester);
    },
  );

  testWidgets('a mute change is pushed once with the ongoing time kept', (
    tester,
  ) async {
    final h = CallHarness(role: 'girl');
    h.api
      ..reply(
        'GET',
        '/calls/5',
        200,
        callBody(callJson(status: 'ongoing', direction: 'incoming')),
      )
      ..reply(
        'POST',
        '/calls/5/heartbeat',
        200,
        callBody(callJson(status: 'ongoing', direction: 'incoming')),
      )
      ..reply('POST', '/calls/5/end', 200, callBody(callJson(status: 'ended')));
    await h.acceptCall(tester);
    expect(h.state, isA<ActiveCallOngoing>());
    final before = h.systemControls.updates.length;
    final since = h.systemControls.last.ongoingSince;
    expect(since, isNotNull);
    expect(h.systemControls.last.peerName, 'Ananya');
    expect(h.systemControls.last.video, isTrue);

    h.systemControls.raise(CallControlAction.mute);
    await tester.pump(tick);
    expect(h.systemControls.updates, hasLength(before + 1));
    expect(h.systemControls.last.muted, isTrue);
    expect(h.systemControls.last.ongoingSince, since);
    await h.close(tester);
  });

  testWidgets('camera actions are set-actions on a video call', (tester) async {
    final h = await _ringingOutgoing(tester);
    h.systemControls.raise(CallControlAction.cameraOn);
    await tester.pump(tick);
    expect(h.rtc.cameraCalls, isEmpty, reason: 'camera already on');

    h.systemControls.raise(CallControlAction.cameraOff);
    await tester.pump(tick);
    expect(h.rtc.cameraCalls, [true]);
    expect(h.live.cameraOff, isTrue);
    expect(h.systemControls.last.cameraOff, isTrue);

    h.systemControls.raise(CallControlAction.cameraOff);
    await tester.pump(tick);
    expect(h.rtc.cameraCalls, [true], reason: 'second cameraOff is a no-op');

    h.systemControls.raise(CallControlAction.cameraOn);
    await tester.pump(tick);
    expect(h.rtc.cameraCalls, [true, false]);
    expect(h.live.cameraOff, isFalse);
    expect(h.systemControls.last.cameraOff, isFalse);

    h.systemControls.raise(CallControlAction.cameraOn);
    await tester.pump(tick);
    expect(h.rtc.cameraCalls, [true, false]);
    await h.close(tester);
  });

  testWidgets('camera actions are ignored on an audio call', (tester) async {
    final h = CallHarness();
    h.api
      ..reply('POST', '/calls', 201, sessionBody(callJson(type: 'audio')))
      ..reply('GET', '/calls/5', 200, callBody(callJson(type: 'audio')))
      ..reply(
        'POST',
        '/calls/5/end',
        200,
        callBody(callJson(type: 'audio', status: 'cancelled')),
      )
      ..reply(
        'POST',
        '/calls/5/cancel',
        200,
        callBody(callJson(type: 'audio', status: 'cancelled')),
      );
    await h.placeCall(tester, type: CallType.audio);
    expect(h.state, isA<ActiveCallRinging>());
    expect(h.systemControls.last.video, isFalse);
    h.systemControls.raise(CallControlAction.cameraOff);
    h.systemControls.raise(CallControlAction.cameraOn);
    await tester.pump(tick);
    expect(h.rtc.cameraCalls, isEmpty);
    expect(h.live.cameraOff, isFalse);
    await h.close(tester);
  });

  testWidgets(
    'a paid call that joins after the answer does not start the service a '
    'second time',
    (tester) async {
      final h = CallHarness();
      h.api
        ..reply('POST', '/calls', 201, {
          'data': {'call': callJson(), 'rtc': null},
        })
        ..reply('POST', '/calls/5/token', 200, {
          'data': {
            'call': callJson(status: 'ongoing'),
            'rtc': rtcJson('tok-after-answer'),
          },
        });
      var polls = 0;
      h.api.on('GET', '/calls/5', (_) {
        polls++;
        return FakeResponse.json(
          200,
          callBody(callJson(status: polls < 2 ? 'ringing' : 'ongoing')),
        );
      });
      await h.placeCall(tester);
      expect(h.background.starts, [true], reason: 'started at ringing');
      expect(h.rtc.joined, isFalse);

      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 2));
      expect(h.rtc.joined, isTrue);
      expect(h.state, isA<ActiveCallOngoing>());
      expect(h.background.starts, [true], reason: 'no second start at join');
      await h.close(tester);
    },
  );

  testWidgets('an accepted incoming call starts the service at join', (
    tester,
  ) async {
    final h = CallHarness(role: 'girl');
    h.api.reply(
      'GET',
      '/calls/5',
      200,
      callBody(callJson(status: 'ongoing', direction: 'incoming')),
    );
    await h.acceptCall(tester);
    expect(h.rtc.joined, isTrue);
    expect(h.background.starts, [true]);
    await h.close(tester);
  });

  testWidgets('closing the bloc mid-call tells the system there is no call', (
    tester,
  ) async {
    final h = await _ringingOutgoing(tester);
    expect(h.systemControls.last.phase, OngoingCallPhase.ringing);
    await h.close(tester);
    expect(h.systemControls.last, OngoingCallSnapshot.none);
    // Actions after close reach nothing.
    h.systemControls.raise(CallControlAction.hangUp);
    await tester.pump(tick);
    expect(h.api.sent('POST', '/calls/5/end'), isEmpty);
  });

  testWidgets('an answer while the service starts does not stop it', (
    tester,
  ) async {
    final background = FakeBackgroundService()..startGate = Completer();
    final h = CallHarness(backgroundService: background);
    h.api
      ..reply('POST', '/calls', 201, {
        'data': {'call': callJson(), 'rtc': null},
      })
      ..reply('POST', '/calls/5/token', 200, {
        'data': {
          'call': callJson(status: 'ongoing'),
          'rtc': rtcJson('tok-after-answer'),
        },
      })
      ..reply('GET', '/calls/5', 200, callBody(callJson(status: 'ongoing')))
      ..reply(
        'POST',
        '/calls/5/heartbeat',
        200,
        callBody(callJson(status: 'ongoing')),
      )
      ..reply('POST', '/calls/5/end', 200, callBody(callJson(status: 'ended')));
    await h.placeCall(tester);
    h.bloc.add(const ActiveCallServerChanged());
    await tester.pump(tick);
    expect(h.state, isA<ActiveCallOngoing>());
    background.startGate!.complete();
    await tester.pump(tick);
    await tester.pump(tick);
    expect(h.state, isA<ActiveCallOngoing>());
    expect(background.stops, 0, reason: 'answered, not hung up');
    await h.close(tester);
  });

  testWidgets('a refused service start is tried again at the join', (
    tester,
  ) async {
    final background = _CountingRefusingService();
    final h = CallHarness(backgroundService: background);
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
    await tester.pump(tick);
    expect(background.attempts, 2);
    await h.close(tester);
  });

  group('the window goes away without the member seeing the camera', () {
    testWidgets('a dismissed window turns a video camera off, once', (
      tester,
    ) async {
      final h = await _ringingOutgoing(tester);
      h.pip.emitChange(inPip: true);
      await tester.pump(tick);
      expect(h.rtc.cameraCalls, isEmpty, reason: 'entering PiP keeps it on');

      h.pip.emitChange(inPip: false, dismissed: true);
      await tester.pump(tick);
      expect(h.rtc.cameraCalls, [true]);
      expect(h.live.cameraOff, isTrue);
      expect(h.systemControls.last.cameraOff, isTrue);

      h.pip.emitChange(inPip: false, dismissed: true);
      await tester.pump(tick);
      expect(h.rtc.cameraCalls, [true], reason: 'already off');

      // Only an explicit action brings it back.
      h.systemControls.raise(CallControlAction.cameraOn);
      await tester.pump(tick);
      expect(h.rtc.cameraCalls, [true, false]);
      expect(h.live.cameraOff, isFalse);
      await h.close(tester);
    });

    testWidgets('an expanded window and an audio call keep their media', (
      tester,
    ) async {
      final h = await _ringingOutgoing(tester);
      h.pip.emitChange(inPip: false);
      await tester.pump(tick);
      expect(h.rtc.cameraCalls, isEmpty);
      await h.close(tester);

      final audio = CallHarness();
      audio.api
        ..reply('POST', '/calls', 201, sessionBody(callJson(type: 'audio')))
        ..reply('GET', '/calls/5', 200, callBody(callJson(type: 'audio')))
        ..reply(
          'POST',
          '/calls/5/cancel',
          200,
          callBody(callJson(type: 'audio', status: 'cancelled')),
        )
        ..reply(
          'POST',
          '/calls/5/end',
          200,
          callBody(callJson(type: 'audio', status: 'cancelled')),
        );
      await audio.placeCall(tester, type: CallType.audio);
      audio.pip.emitChange(inPip: false, dismissed: true);
      await tester.pump(tick);
      expect(audio.rtc.cameraCalls, isEmpty);
      await audio.close(tester);
    });

    testWidgets('no camera change without a call', (tester) async {
      final h = CallHarness();
      h.pip.emitChange(inPip: false, dismissed: true);
      await tester.pump(tick);
      expect(h.rtc.cameraCalls, isEmpty);
      await h.close(tester);
    });
  });

  testWidgets('a microphone the engine could not mute shows as unmuted', (
    tester,
  ) async {
    final h = await _ringingOutgoing(tester);
    h.systemControls.raise(CallControlAction.mute);
    await tester.pump(tick);
    expect(h.live.muted, isTrue);
    h.rtc.emit(const RtcMuteStateChanged(muted: false));
    await tester.pump(tick);
    expect(h.live.muted, isFalse);
    expect(h.systemControls.last.muted, isFalse);
    await h.close(tester);
  });
}

/// A service the platform refuses: counts every start attempt.
class _CountingRefusingService extends FakeBackgroundService {
  int attempts = 0;

  @override
  Future<void> start({required bool video}) async {
    attempts++;
    throw StateError('foreground service refused');
  }
}
