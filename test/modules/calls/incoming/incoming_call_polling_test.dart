// The incoming-call poll cadence: fast only while the realtime socket is
// down, a slow safety poll while it is live, immediate checks on every
// trigger, one request at a time, and no stale answer after a restart.
// Time is fake_async's clock.
import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_record.dart';
import 'package:luvzy_app/modules/calls/domain/entities/incoming_call_system_action.dart';
import 'package:luvzy_app/modules/calls/domain/repositories/call_repository.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/get_call.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/get_incoming_call.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/reject_call.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/report_call_activity.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/watch_call_changes.dart';
import 'package:luvzy_app/modules/calls/incoming/presentation/bloc/incoming_call_bloc.dart';
import 'package:luvzy_app/modules/calls/incoming/presentation/bloc/incoming_call_event.dart';
import 'package:luvzy_app/modules/calls/incoming/presentation/bloc/incoming_call_state.dart';

import '../../../fakes/calls/call_fakes.dart';
import '../../../fakes/calls/call_harness.dart';

/// Only what the incoming-call bloc touches; every poll waits for the test
/// to answer it (or answers at once with [autoAnswer]).
class _FakeCalls implements CallRepository {
  bool live = true;
  bool autoAnswer = true;
  CallRecord? answer;
  final requests = <Completer<CallRecord?>>[];
  int inFlight = 0;
  int maxInFlight = 0;
  final changes = StreamController<void>.broadcast();

  int get polls => requests.length;

  @override
  bool get isLive => live;

  @override
  Stream<void> watchChanges() => changes.stream;

  @override
  Future<CallRecord?> incoming() async {
    final completer = Completer<CallRecord?>();
    requests.add(completer);
    inFlight++;
    if (inFlight > maxInFlight) maxInFlight = inFlight;
    if (autoAnswer) completer.complete(answer);
    try {
      return await completer.future;
    } finally {
      inFlight--;
    }
  }

  @override
  void reportActivity(Object? activity) {}

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

class _Rig {
  _Rig({Duration pollInterval = const Duration(seconds: 3)}) {
    bloc = IncomingCallBloc(
      getIncomingCall: GetIncomingCall(calls),
      rejectCall: RejectCall(calls),
      watchChanges: WatchCallChanges(calls),
      reportActivity: ReportCallActivity(calls),
      getCall: GetCall(calls),
      systemUi: ui,
      pollInterval: pollInterval,
    );
    bloc.stream.listen(states.add);
    bloc.add(const IncomingCallStarted());
  }

  final calls = _FakeCalls();
  final ui = FakeIncomingCallSystemUi();
  final states = <IncomingCallState>[];
  late final IncomingCallBloc bloc;

  void signIn() => bloc.add(const IncomingCallSessionStarted(canReceive: true));
}

/// Runs [body] with a ready (signed-in, foreground) rig on a fake clock.
void _withRig(
  void Function(FakeAsync async, _Rig rig) body, {
  bool live = true,
  bool autoAnswer = true,
}) {
  fakeAsync((async) {
    final rig = _Rig();
    rig.calls
      ..live = live
      ..autoAnswer = autoAnswer;
    async.flushMicrotasks();
    rig.signIn();
    async.flushMicrotasks();
    body(async, rig);
    unawaited(rig.bloc.close());
    async.flushMicrotasks();
  });
}

CallRecord _ringing([int id = 5]) =>
    callRecord(callJson(id: id, direction: 'incoming'));

void main() {
  group('cadence', () {
    test('socket live: one safety poll in 30 s after the start poll', () {
      _withRig((async, rig) {
        expect(rig.calls.polls, 1, reason: 'start poll');
        async.elapse(const Duration(seconds: 29, milliseconds: 900));
        expect(rig.calls.polls, 1);
        async.elapse(const Duration(milliseconds: 100));
        expect(rig.calls.polls, 2);
        async.elapse(const Duration(seconds: 30));
        expect(rig.calls.polls, 3);
      });
    });

    test('socket down: every 3 s, ten polls in 30 s', () {
      _withRig(live: false, (async, rig) {
        expect(rig.calls.polls, 1);
        async.elapse(const Duration(seconds: 30));
        expect(rig.calls.polls - 1, 10);
      });
    });

    test('live to down switches to the fast cadence at the next tick', () {
      _withRig((async, rig) {
        async.elapse(const Duration(seconds: 10));
        expect(rig.calls.polls, 1);
        rig.calls.live = false;
        async.elapse(const Duration(seconds: 3));
        expect(rig.calls.polls, 2);
        async.elapse(const Duration(seconds: 3));
        expect(rig.calls.polls, 3);
      });
    });

    test('down to live slows to the safety poll', () {
      _withRig(live: false, (async, rig) {
        async.elapse(const Duration(seconds: 6));
        expect(rig.calls.polls, 3);
        rig.calls.live = true;
        async.elapse(const Duration(seconds: 26, milliseconds: 900));
        expect(rig.calls.polls, 3, reason: '27 s after the last poll: none');
        async.elapse(const Duration(seconds: 3, milliseconds: 100));
        expect(rig.calls.polls, 4);
      });
    });
  });

  group('immediate checks while the socket is live', () {
    test('a realtime change (reconnect included) polls at once', () {
      _withRig((async, rig) {
        async.elapse(const Duration(seconds: 5));
        expect(rig.calls.polls, 1);
        rig.calls.changes.add(null);
        async.flushMicrotasks();
        expect(rig.calls.polls, 2);
        rig.bloc.add(const IncomingCallServerChanged());
        async.flushMicrotasks();
        expect(rig.calls.polls, 3);
      });
    });

    test('resume polls at once', () {
      _withRig((async, rig) {
        rig.bloc.add(const IncomingCallForegroundChanged(false));
        async.flushMicrotasks();
        async.elapse(const Duration(seconds: 40));
        expect(rig.calls.polls, 1, reason: 'nothing while in the background');
        rig.bloc.add(const IncomingCallForegroundChanged(true));
        async.flushMicrotasks();
        expect(rig.calls.polls, 2);
      });
    });

    test('the notification show and hint poll at once', () {
      _withRig((async, rig) {
        rig.ui.raise(IncomingCallSystemActionKind.hint, 5);
        async.flushMicrotasks();
        expect(rig.calls.polls, 2);
        rig.ui.raise(IncomingCallSystemActionKind.show, 5);
        async.flushMicrotasks();
        expect(rig.calls.polls, 3);
      });
    });

    test('session start polls at once', () {
      _withRig((async, rig) {
        expect(rig.calls.polls, 1);
      });
    });
  });

  group('one request at a time', () {
    test('triggers during a flight make exactly one follow-up', () {
      _withRig(autoAnswer: false, (async, rig) {
        expect(rig.calls.polls, 1);
        rig.bloc
          ..add(const IncomingCallServerChanged())
          ..add(const IncomingCallPollDue())
          ..add(const IncomingCallServerChanged());
        async.flushMicrotasks();
        expect(rig.calls.polls, 1, reason: 'still the first one in flight');

        rig.calls.requests[0].complete(null);
        async.flushMicrotasks();
        expect(rig.calls.polls, 2, reason: 'one follow-up for all three');
        expect(rig.calls.maxInFlight, 1);

        rig.calls.requests[1].complete(null);
        async.flushMicrotasks();
        expect(rig.calls.polls, 2, reason: 'nothing more queued');
      });
    });

    test('timer ticks never overlap a request nor queue one', () {
      _withRig(live: false, autoAnswer: false, (async, rig) {
        async.elapse(const Duration(seconds: 12));
        expect(rig.calls.polls, 1);
        rig.calls.requests[0].complete(null);
        async.flushMicrotasks();
        expect(rig.calls.polls, 1, reason: 'ticks are not queued');
        async.elapse(const Duration(seconds: 3));
        expect(rig.calls.polls, 2);
        expect(rig.calls.maxInFlight, 1);
        rig.calls.requests[1].complete(null);
        async.flushMicrotasks();
      });
    });

    test('the follow-up still shows a call the server just created', () {
      _withRig(autoAnswer: false, (async, rig) {
        rig.bloc.add(const IncomingCallServerChanged());
        async.flushMicrotasks();
        rig.calls.requests[0].complete(null);
        async.flushMicrotasks();
        rig.calls.requests[1].complete(_ringing());
        async.flushMicrotasks();
        expect(rig.states.last, isA<IncomingCallRinging>());
      });
    });
  });

  group('stale answers', () {
    test('a poll in flight at a restart cannot publish afterwards', () {
      _withRig(autoAnswer: false, (async, rig) {
        rig.bloc.add(const IncomingCallForegroundChanged(false));
        async.flushMicrotasks();
        rig.bloc.add(const IncomingCallForegroundChanged(true));
        async.flushMicrotasks();
        expect(rig.calls.polls, 2, reason: 'the restart polls again');

        rig.calls.requests[0].complete(_ringing());
        async.flushMicrotasks();
        expect(rig.states.whereType<IncomingCallRinging>(), isEmpty);

        rig.calls.requests[1].complete(null);
        async.flushMicrotasks();
        expect(rig.states.whereType<IncomingCallRinging>(), isEmpty);
      });
    });

    test('an answer after the bloc closed is dropped without error', () {
      fakeAsync((async) {
        final rig = _Rig();
        rig.calls.autoAnswer = false;
        async.flushMicrotasks();
        rig.signIn();
        async.flushMicrotasks();
        expect(rig.calls.polls, 1);
        unawaited(rig.bloc.close());
        async.flushMicrotasks();
        rig.calls.requests[0].complete(_ringing());
        async.flushMicrotasks();
        async.elapse(const Duration(minutes: 1));
        expect(rig.states.whereType<IncomingCallRinging>(), isEmpty);
        expect(rig.calls.polls, 1);
      });
    });

    test('a ringing call still arrives after a normal poll', () {
      _withRig((async, rig) {
        rig.calls.answer = _ringing();
        rig.bloc.add(const IncomingCallServerChanged());
        async.flushMicrotasks();
        expect(rig.states.last, isA<IncomingCallRinging>());
      });
    });
  });
}
