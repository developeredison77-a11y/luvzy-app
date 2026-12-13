// The caller sees their own camera while an outgoing video call rings.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_record.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_event.dart';

import '../../fakes/calls/call_fakes.dart';
import '../../fakes/calls/call_harness.dart';
import '../../fakes/calls/call_widgets.dart';
import '../../fakes/core/fake_http_adapter.dart';

CallHarness _paidRinging({
  String type = 'video',
  Map<String, Object?>? config,
  String pollStatus = 'ringing',
  int answerAtPoll = 99,
}) {
  final h = CallHarness(config: config);
  h.api
    ..reply('POST', '/calls', 201, {
      // A paid ringing call has no media credentials.
      'data': {'call': callJson(type: type), 'rtc': null},
    })
    ..reply('POST', '/calls/5/token', 200, {
      'data': {
        'call': callJson(type: type, status: 'ongoing'),
        'rtc': rtcJson('tok-after-answer'),
      },
    })
    ..reply(
      'POST',
      '/calls/5/end',
      200,
      callBody(callJson(type: type, status: 'cancelled')),
    );
  var polls = 0;
  h.api.on('GET', '/calls/5', (_) {
    polls++;
    return FakeResponse.json(
      200,
      callBody(
        callJson(
          type: type,
          status: polls >= answerAtPoll ? 'ongoing' : pollStatus,
        ),
      ),
    );
  });
  return h;
}

void main() {
  testWidgets('paid video call: preview while ringing, no join, no publish', (
    tester,
  ) async {
    final h = _paidRinging();
    await h.placeCall(tester);
    expect(h.phase, CallPhase.ringing);
    expect(h.rtc.previewing, isTrue);
    expect(h.rtc.previewAppId, 'agora-app');
    expect(h.rtc.joined, isFalse);
    expect(h.rtc.joinedMuted, isNull, reason: 'join never called');
    expect(h.api.sent('POST', '/calls/5/token'), isEmpty);
    await h.close(tester);
  });

  testWidgets('camera toggle while ringing stops and restarts the preview', (
    tester,
  ) async {
    final h = _paidRinging();
    await h.placeCall(tester);
    h.bloc.add(const ActiveCallCameraToggled());
    await tester.pump(tick);
    expect(h.live.cameraOff, isTrue);
    expect(h.rtc.previewing, isFalse);
    expect(h.rtc.joined, isFalse);
    h.bloc.add(const ActiveCallCameraToggled());
    await tester.pump(tick);
    expect(h.live.cameraOff, isFalse);
    expect(h.rtc.previewing, isTrue);
    await h.close(tester);
  });

  testWidgets('answer joins with the same engine and no second init', (
    tester,
  ) async {
    final h = _paidRinging(answerAtPoll: 2);
    await h.placeCall(tester);
    expect(h.rtc.initCount, 1);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 2));
    expect(h.phase, CallPhase.ongoing);
    expect(h.rtc.joined, isTrue);
    expect(h.rtc.joinedToken, 'tok-after-answer');
    expect(h.rtc.joinedVideo, isTrue);
    expect(h.rtc.previewStarts, 1);
    expect(h.rtc.initCount, 1, reason: 'the preview engine is reused');
    expect(h.rtc.releaseCount, 0);
    await h.close(tester);
  });

  testWidgets('free video call: preview first, then the join, one init', (
    tester,
  ) async {
    final h = CallHarness();
    h.api
      ..reply('POST', '/calls', 201, sessionBody(callJson()))
      ..reply('GET', '/calls/5', 200, callBody(callJson()));
    await h.placeCall(tester);
    expect(h.rtc.previewStarts, 1);
    expect(h.rtc.joined, isTrue);
    expect(h.rtc.initCount, 1);
    await h.close(tester);
  });

  testWidgets('hang up while ringing stops the preview and releases', (
    tester,
  ) async {
    final h = _paidRinging();
    await h.placeCall(tester);
    expect(h.rtc.previewing, isTrue);
    h.bloc.add(const ActiveCallHangUpRequested());
    await tester.pump(tick);
    expect(h.phase, CallPhase.ended);
    expect(h.rtc.previewing, isFalse);
    expect(h.rtc.released, isTrue);
    await h.close(tester);
  });

  testWidgets('callee declines while ringing: preview stopped, released', (
    tester,
  ) async {
    final h = _paidRinging(pollStatus: 'rejected');
    await h.placeCall(tester);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(tick);
    expect(h.phase, CallPhase.ended);
    expect(h.rtc.previewing, isFalse);
    expect(h.rtc.released, isTrue);
    await h.close(tester);
  });

  testWidgets('ring timeout while ringing: preview stopped, released', (
    tester,
  ) async {
    final h = _paidRinging(pollStatus: 'missed');
    await h.placeCall(tester);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(tick);
    expect(h.phase, CallPhase.ended);
    expect(h.rtc.previewing, isFalse);
    expect(h.rtc.released, isTrue);
    await h.close(tester);
  });

  testWidgets('an audio call never starts a preview', (tester) async {
    final h = _paidRinging(type: 'audio');
    await h.placeCall(tester, type: CallType.audio);
    expect(h.phase, CallPhase.ringing);
    expect(h.rtc.previewStarts, 0);
    expect(h.rtc.previewing, isFalse);
    await h.close(tester);
  });

  testWidgets('no app id in the config: no preview, the call still works', (
    tester,
  ) async {
    final h = _paidRinging(
      config: {
        'data': {'enabled': true, 'heartbeat_interval_seconds': 15},
      },
      answerAtPoll: 2,
    );
    await h.placeCall(tester);
    expect(h.phase, CallPhase.ringing);
    expect(h.rtc.previewStarts, 0);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 2));
    expect(h.phase, CallPhase.ongoing);
    expect(h.rtc.joined, isTrue);
    await h.close(tester);
  });

  testWidgets('a refused preview does not break the call', (tester) async {
    final h = CallHarness(rtcEngine: FakeRtc()..failPreview = true);
    h.api
      ..reply('POST', '/calls', 201, sessionBody(callJson()))
      ..reply('GET', '/calls/5', 200, callBody(callJson()));
    await h.placeCall(tester);
    expect(h.rtc.previewing, isFalse);
    expect(h.rtc.joined, isTrue, reason: 'the free call still joins');
    await h.close(tester);
  });

  testWidgets('incoming call: no ringing preview, joins on accept', (
    tester,
  ) async {
    final h = CallHarness(role: 'girl');
    await h.acceptCall(tester);
    expect(h.rtc.previewStarts, 0);
    expect(h.rtc.joined, isTrue);
    expect(h.rtc.initCount, 1);
    await h.close(tester);
  });

  testWidgets('ringing video screen renders the local view, not the '
      'placeholder', (tester) async {
    await pumpLive(tester, scriptedState(ringing: true));
    expect(find.byKey(const ValueKey('local-preview')), findsOneWidget);
    expect(find.byKey(const ValueKey('local-view')), findsOneWidget);
  });
}
