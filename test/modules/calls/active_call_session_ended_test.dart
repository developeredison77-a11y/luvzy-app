// A call never outlives the session: sign-out or a forced session end hangs
// a running call up and clears it without a summary.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_event.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_state.dart';

import '../../fakes/calls/call_harness.dart';

void main() {
  testWidgets('hangs up a running call, releases the engine, goes idle', (
    tester,
  ) async {
    final h = CallHarness(role: 'girl');
    h.api.reply(
      'POST',
      '/calls/5/end',
      200,
      callBody(callJson(status: 'ended')),
    );
    await h.acceptCall(tester);
    expect(h.phase, CallPhase.ongoing);

    final seen = <ActiveCallState>[];
    final sub = h.bloc.stream.listen(seen.add);
    h.bloc.add(const ActiveCallSessionEnded());
    await tester.pump(tick);
    await tester.pump(tick);

    expect(h.api.sent('POST', '/calls/5/end'), hasLength(1));
    expect(h.rtc.released, isTrue);
    expect(h.state, const ActiveCallIdle());
    expect(h.state.isActive, isFalse);
    // The summary is never reachable: the call goes Ended -> Idle at once.
    expect(seen.last, const ActiveCallIdle());
    unawaited(sub.cancel());
    await h.close(tester);
  });

  testWidgets('ends a ringing outgoing call too', (tester) async {
    final h = CallHarness();
    h.api
      ..reply('POST', '/calls', 201, sessionBody(callJson()))
      ..reply('GET', '/calls/5', 200, callBody(callJson()))
      ..reply(
        'POST',
        '/calls/5/end',
        200,
        callBody(callJson(status: 'cancelled')),
      );
    await h.placeCall(tester);
    expect(h.phase, CallPhase.ringing);

    h.bloc.add(const ActiveCallSessionEnded());
    await tester.pump(tick);
    await tester.pump(tick);
    expect(h.api.sent('POST', '/calls/5/end'), hasLength(1));
    expect(h.state, const ActiveCallIdle());
    await h.close(tester);
  });

  testWidgets('does nothing when there is no call', (tester) async {
    final h = CallHarness();
    h.bloc.add(const ActiveCallSessionEnded());
    await tester.pump(tick);
    expect(h.state, const ActiveCallIdle());
    expect(h.api.sent('POST', '/calls/5/end'), isEmpty);
    await h.close(tester);
  });

  testWidgets('a hang-up already under way finishes as idle, never ended', (
    tester,
  ) async {
    final h = CallHarness(role: 'girl');
    h.api.reply(
      'POST',
      '/calls/5/end',
      200,
      callBody(callJson(status: 'ended')),
    );
    await h.acceptCall(tester);
    final seen = <ActiveCallState>[];
    final sub = h.bloc.stream.listen(seen.add);

    h.bloc
      ..add(const ActiveCallHangUpRequested())
      ..add(const ActiveCallSessionEnded());
    await tester.pump(tick);
    await tester.pump(tick);

    expect(seen.whereType<ActiveCallEnded>(), isEmpty);
    expect(h.state, const ActiveCallIdle());
    expect(h.rtc.released, isTrue);
    unawaited(sub.cancel());
    await h.close(tester);
  });

  testWidgets('clears a finished call that still waits on its summary', (
    tester,
  ) async {
    final h = CallHarness(role: 'girl');
    h.api.reply(
      'POST',
      '/calls/5/end',
      200,
      callBody(callJson(status: 'ended')),
    );
    await h.acceptCall(tester);
    h.bloc.add(const ActiveCallHangUpRequested());
    await tester.pump(tick);
    expect(h.phase, CallPhase.ended);

    h.bloc.add(const ActiveCallSessionEnded());
    await tester.pump(tick);
    expect(h.state, const ActiveCallIdle());
    await h.close(tester);
  });
}
