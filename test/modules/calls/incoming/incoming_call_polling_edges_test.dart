// Edges of the incoming-call poll cadence: a ring hint right after a safety
// poll, the socket dropping while a poll is in flight, and a bloc closing
// with a follow-up poll queued. Time is fake_async's clock.
import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_record.dart';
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

class _FakeCalls implements CallRepository {
  bool live = true;
  bool autoAnswer = true;
  CallRecord? answer;
  final requests = <Completer<CallRecord?>>[];
  final changes = StreamController<void>.broadcast();

  int get polls => requests.length;

  @override
  bool get isLive => live;

  @override
  Stream<void> watchChanges() => changes.stream;

  @override
  Future<CallRecord?> incoming() {
    final completer = Completer<CallRecord?>();
    requests.add(completer);
    if (autoAnswer) completer.complete(answer);
    return completer.future;
  }

  @override
  void reportActivity(Object? activity) {}

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

class _Rig {
  _Rig() {
    bloc = IncomingCallBloc(
      getIncomingCall: GetIncomingCall(calls),
      rejectCall: RejectCall(calls),
      watchChanges: WatchCallChanges(calls),
      reportActivity: ReportCallActivity(calls),
      getCall: GetCall(calls),
      systemUi: ui,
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

void _withRig(
  void Function(FakeAsync async, _Rig rig) body, {
  bool autoAnswer = true,
}) {
  fakeAsync((async) {
    final rig = _Rig();
    rig.calls.autoAnswer = autoAnswer;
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
  test('a ring hint right after a safety poll is polled at once and rings', () {
    _withRig((async, rig) {
      async.elapse(const Duration(seconds: 30));
      expect(rig.calls.polls, 2, reason: 'start poll + safety poll');
      rig.calls.answer = _ringing();
      rig.calls.changes.add(null);
      async.flushMicrotasks();
      expect(rig.calls.polls, 3, reason: 'no waiting for the next 30 s');
      expect(rig.states.last, isA<IncomingCallRinging>());
    });
  });

  test('IncomingCallServerChanged right after a safety poll is polled at '
      'once', () {
    _withRig((async, rig) {
      async.elapse(const Duration(seconds: 30));
      final before = rig.calls.polls;
      rig.bloc.add(const IncomingCallServerChanged());
      async.flushMicrotasks();
      expect(rig.calls.polls, before + 1);
    });
  });

  test('a ring hint during the safety poll in flight gets one follow-up', () {
    _withRig(autoAnswer: false, (async, rig) {
      rig.calls.requests[0].complete(null);
      async.flushMicrotasks();
      async.elapse(const Duration(seconds: 30));
      expect(rig.calls.polls, 2);
      rig.calls.changes.add(null);
      async.flushMicrotasks();
      expect(rig.calls.polls, 2, reason: 'one request at a time');
      rig.calls.requests[1].complete(null);
      async.flushMicrotasks();
      expect(rig.calls.polls, 3);
      rig.calls.requests[2].complete(_ringing());
      async.flushMicrotasks();
      expect(rig.states.last, isA<IncomingCallRinging>());
    });
  });

  test('the socket drops while a safety poll is in flight: the next tick '
      'after it polls again, not 30 s later', () {
    _withRig(autoAnswer: false, (async, rig) {
      rig.calls.requests[0].complete(null);
      async.flushMicrotasks();
      async.elapse(const Duration(seconds: 30));
      expect(rig.calls.polls, 2);
      rig.calls.live = false;
      async.elapse(const Duration(seconds: 9));
      expect(rig.calls.polls, 2, reason: 'ticks never overlap the flight');
      rig.calls.requests[1].complete(null);
      async.flushMicrotasks();
      async.elapse(const Duration(seconds: 3));
      expect(rig.calls.polls, 3);
      rig.calls.requests[2].complete(null);
      async.flushMicrotasks();
      async.elapse(const Duration(seconds: 3));
      expect(rig.calls.polls, 4, reason: 'fast cadence while down');
      rig.calls.requests[3].complete(null);
      async.flushMicrotasks();
    });
  });

  test('the socket drops 5 s into a quiet stretch: fast polls begin at the '
      'next tick', () {
    _withRig((async, rig) {
      async.elapse(const Duration(seconds: 5));
      expect(rig.calls.polls, 1);
      rig.calls.live = false;
      async.elapse(const Duration(seconds: 1));
      expect(rig.calls.polls, 2);
    });
  });

  // A follow-up poll queued when the bloc closes sends no further request.
  test(
    'closing with a follow-up poll queued sends no further request',
    () {
      fakeAsync((async) {
        final rig = _Rig();
        rig.calls.autoAnswer = false;
        async.flushMicrotasks();
        rig.signIn();
        async.flushMicrotasks();
        rig.bloc
          ..add(const IncomingCallServerChanged())
          ..add(const IncomingCallPollDue());
        async.flushMicrotasks();
        unawaited(rig.bloc.close());
        async.flushMicrotasks();
        rig.calls.requests[0].complete(null);
        async.flushMicrotasks();
        async.elapse(const Duration(minutes: 2));
        expect(rig.calls.polls, 1);
      });
    },
  );

  test('closing with a follow-up poll queued publishes nothing and leaves '
      'no timer', () {
    fakeAsync((async) {
      final rig = _Rig();
      rig.calls.autoAnswer = false;
      async.flushMicrotasks();
      rig.signIn();
      async.flushMicrotasks();
      rig.bloc
        ..add(const IncomingCallServerChanged())
        ..add(const IncomingCallPollDue());
      async.flushMicrotasks();
      expect(rig.calls.polls, 1);
      unawaited(rig.bloc.close());
      async.flushMicrotasks();
      rig.calls.requests[0].complete(_ringing());
      async.flushMicrotasks();
      async.elapse(const Duration(minutes: 2));
      expect(rig.states.whereType<IncomingCallRinging>(), isEmpty);
      expect(async.pendingTimers, isEmpty);
    });
  });

  test('a ring that ended is cleared by the next hint poll', () {
    _withRig((async, rig) {
      rig.calls.answer = _ringing();
      rig.calls.changes.add(null);
      async.flushMicrotasks();
      expect(rig.states.last, isA<IncomingCallRinging>());
      rig.calls.answer = null;
      rig.calls.changes.add(null);
      async.flushMicrotasks();
      expect(rig.states.last, isA<IncomingCallIdle>());
    });
  });
}
