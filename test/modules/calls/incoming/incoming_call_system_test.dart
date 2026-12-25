// The incoming-call bloc and the system notification (Android): answer,
// show, decline, hint, dismiss and call-in-progress.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/calls/data/services/method_channel_incoming_call_system_ui.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_activity.dart';
import 'package:luvzy_app/modules/calls/domain/entities/incoming_call_system_action.dart';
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
import '../../../fakes/core/fake_http_adapter.dart';

const _answer = IncomingCallSystemActionKind.answer;

void main() {
  late GatedHttpAdapter api;
  late CallHarness h;
  late IncomingCallBloc bloc;
  late List<IncomingCallState> states;
  late FakeIncomingCallSystemUi systemUi;
  var polls = 0;
  var incomingJson = <String, Object?>{'data': null};

  void start({Duration timeout = const Duration(seconds: 45)}) {
    final repository = h.repository;
    bloc = IncomingCallBloc(
      getIncomingCall: GetIncomingCall(repository),
      rejectCall: RejectCall(repository),
      watchChanges: WatchCallChanges(repository),
      reportActivity: ReportCallActivity(repository),
      getCall: GetCall(repository),
      systemUi: systemUi,
      pendingAnswerTimeout: timeout,
    );
    states = [];
    bloc.stream.listen(states.add);
    bloc.add(const IncomingCallStarted());
  }

  void signIn({bool canReceive = true}) =>
      bloc.add(IncomingCallSessionStarted(canReceive: canReceive));

  setUp(() {
    polls = 0;
    incomingJson = {'data': null};
    api = GatedHttpAdapter()
      ..on('GET', '/calls/incoming', (_) {
        polls++;
        return FakeResponse.json(200, incomingJson);
      })
      ..reply(
        'GET',
        '/calls/5',
        200,
        callBody(callJson(direction: 'incoming')),
      );
    h = CallHarness(adapter: api, role: 'girl');
    systemUi = h.systemUi;
  });

  tearDown(() async {
    await bloc.close();
    await h.dispose();
  });

  test('cold start: Answer waits for the session, then answers the ringing '
      'call', () async {
    systemUi.launch = const IncomingCallSystemAction(_answer, 5);
    start();
    await pumpEventQueue();

    expect(states, isEmpty, reason: 'no member yet');
    expect(api.sent('GET', '/calls/5'), isEmpty);

    signIn();
    await pumpEventQueue();

    expect(api.sent('GET', '/calls/5'), hasLength(1));
    expect(states.whereType<IncomingCallAnswering>().single.call.id, 5);
  });

  test('Answer while running reads the call and answers it', () async {
    start();
    signIn();
    await pumpEventQueue();
    systemUi.raise(_answer, 5);
    await pumpEventQueue();

    expect(states.last, isA<IncomingCallAnswering>());
  });

  test('Answer after the call ended is unavailable', () async {
    api.reply(
      'GET',
      '/calls/5',
      200,
      callBody(callJson(direction: 'incoming', status: 'cancelled')),
    );
    systemUi.launch = const IncomingCallSystemAction(_answer, 5);
    start();
    signIn();
    await pumpEventQueue();

    expect(states.whereType<IncomingCallAnswering>(), isEmpty);
    expect(states, [
      isA<IncomingCallAnswerUnavailable>(),
      isA<IncomingCallIdle>(),
    ]);
    expect(systemUi.dismissed, [5]);
  });

  test('Answer for a call that cannot be read is unavailable', () async {
    api.reply('GET', '/calls/5', 404, {'message': 'Not found'});
    start();
    signIn();
    await pumpEventQueue();
    systemUi.raise(_answer, 5);
    await pumpEventQueue();

    expect(states.last, isA<IncomingCallIdle>());
    expect(states.whereType<IncomingCallAnswerUnavailable>(), hasLength(1));
  });

  test('a pending Answer is dropped at the ring deadline', () async {
    systemUi.launch = const IncomingCallSystemAction(_answer, 5);
    start(timeout: const Duration(milliseconds: 20));
    await Future<void>.delayed(const Duration(milliseconds: 80));
    signIn();
    await pumpEventQueue();

    expect(api.sent('GET', '/calls/5'), isEmpty);
    expect(states.whereType<IncomingCallAnswering>(), isEmpty);
    expect(systemUi.dismissed, [5]);
  });

  test('a pending Answer is dropped when the session ends', () async {
    start();
    await pumpEventQueue();
    systemUi.raise(_answer, 5);
    await pumpEventQueue();
    bloc.add(const IncomingCallSessionEnded());
    await pumpEventQueue();
    signIn();
    await pumpEventQueue();

    expect(systemUi.dismissed, [5]);
    expect(api.sent('GET', '/calls/5'), isEmpty);
    expect(states.whereType<IncomingCallAnswering>(), isEmpty);
  });

  test('the poll does not ring over a call being answered', () async {
    incomingJson = {'data': callJson(direction: 'incoming')};
    start();
    signIn();
    await pumpEventQueue();
    // The poll has rung it in-app already; the notification answers it.
    expect(states.whereType<IncomingCallRinging>(), hasLength(1));
    systemUi.raise(_answer, 5);
    await pumpEventQueue();
    expect(states.last, isA<IncomingCallAnswering>());
    final before = states.length;

    bloc.add(const IncomingCallServerChanged());
    await pumpEventQueue();

    expect(states, hasLength(before), reason: 'still answering, no re-ring');
  });

  for (final kind in [
    IncomingCallSystemActionKind.hint,
    IncomingCallSystemActionKind.show,
  ]) {
    test('${kind.name} polls at once', () async {
      start();
      signIn();
      await pumpEventQueue();
      final before = polls;
      incomingJson = {'data': callJson(direction: 'incoming')};

      systemUi.raise(kind, 5);
      await pumpEventQueue();

      expect(polls, before + 1);
      expect(states.last, isA<IncomingCallRinging>());
    });
  }

  test('Decline marks the call handled: it does not ring again', () async {
    incomingJson = {'data': callJson(direction: 'incoming')};
    start();
    signIn();
    await pumpEventQueue();
    expect(states.last, isA<IncomingCallRinging>());

    systemUi.raise(IncomingCallSystemActionKind.decline, 5);
    await pumpEventQueue();
    expect(states.last, isA<IncomingCallIdle>());

    bloc.add(const IncomingCallServerChanged());
    await pumpEventQueue();
    expect(states.last, isA<IncomingCallIdle>());
    expect(api.sent('POST', '/calls/5/reject'), isEmpty, reason: 'native did');
  });

  test('a ring that ends in-app dismisses the system ring', () async {
    incomingJson = {'data': callJson(direction: 'incoming')};
    start();
    signIn();
    await pumpEventQueue();
    expect(states.last, isA<IncomingCallRinging>());

    incomingJson = {'data': null};
    bloc.add(const IncomingCallServerChanged());
    await pumpEventQueue();

    expect(states.last, isA<IncomingCallIdle>());
    expect(systemUi.dismissed, [5]);
  });

  test('answering or declining in-app dismisses the system ring', () async {
    api.reply('POST', '/calls/5/reject', 200, callBody(callJson()));
    start();
    bloc.add(const IncomingCallAnswered(7));
    await pumpEventQueue();
    expect(systemUi.dismissed, [7]);

    incomingJson = {'data': callJson(direction: 'incoming')};
    signIn();
    await pumpEventQueue();
    bloc.add(const IncomingCallDeclined());
    await pumpEventQueue();
    expect(systemUi.dismissed, [7, 5]);
  });

  test('declining a call answered from the notification rejects it', () async {
    api.reply('POST', '/calls/5/reject', 200, callBody(callJson()));
    start();
    signIn();
    await pumpEventQueue();
    systemUi.raise(_answer, 5);
    await pumpEventQueue();
    expect(states.last, isA<IncomingCallAnswering>());

    bloc.add(const IncomingCallDeclined());
    await pumpEventQueue();

    expect(states.last, isA<IncomingCallIdle>());
    expect(api.sent('POST', '/calls/5/reject'), hasLength(1));
    expect(systemUi.dismissed, contains(5));
    expect(h.activity, contains(const IncomingRingEnded()));
  });

  test('declining in-app reports the ring ended, even if the server '
      'could not record it', () async {
    api.reply('POST', '/calls/5/reject', 500);
    incomingJson = {'data': callJson(direction: 'incoming')};
    start();
    signIn();
    await pumpEventQueue();
    bloc.add(const IncomingCallDeclined());
    await pumpEventQueue();

    expect(h.activity, contains(const IncomingRingEnded()));
  });

  test('declining from the notification reports the ring ended', () async {
    incomingJson = {'data': callJson(direction: 'incoming')};
    start();
    signIn();
    await pumpEventQueue();
    h.activity.clear();

    systemUi.raise(IncomingCallSystemActionKind.decline, 5);
    await pumpEventQueue();

    expect(h.activity, contains(const IncomingRingEnded()));
  });

  test('the poll does not ring a call whose answer is being read', () async {
    final gate = Completer<void>();
    api.on('GET', '/calls/5', (_) async {
      await gate.future;
      return FakeResponse.json(200, callBody(callJson(direction: 'incoming')));
    });
    incomingJson = {'data': callJson(direction: 'incoming')};
    systemUi.launch = const IncomingCallSystemAction(_answer, 5);
    start();
    await pumpEventQueue();
    signIn();
    await pumpEventQueue();

    expect(states.whereType<IncomingCallRinging>(), isEmpty);

    gate.complete();
    await pumpEventQueue();

    expect(states.whereType<IncomingCallRinging>(), isEmpty);
    expect(states.last, isA<IncomingCallAnswering>());
  });

  group('audible ring', () {
    test('starts once per call id however often the poll sees it', () async {
      incomingJson = {'data': callJson(direction: 'incoming')};
      start();
      signIn();
      await pumpEventQueue();
      systemUi.raise(IncomingCallSystemActionKind.hint, 5);
      bloc.add(const IncomingCallServerChanged());
      await pumpEventQueue();

      expect(systemUi.ringStarted, [5]);
      expect(systemUi.ringStopped, isEmpty);
    });

    test('stops when the call is declined in-app', () async {
      api.reply('POST', '/calls/5/reject', 200, callBody(callJson()));
      incomingJson = {'data': callJson(direction: 'incoming')};
      start();
      signIn();
      await pumpEventQueue();
      bloc.add(const IncomingCallDeclined());
      await pumpEventQueue();

      expect(systemUi.ringStopped, [5]);
    });

    test('stops when the call is answered in-app', () async {
      incomingJson = {'data': callJson(direction: 'incoming')};
      start();
      signIn();
      await pumpEventQueue();
      bloc.add(const IncomingCallAnswered(5));
      await pumpEventQueue();

      expect(systemUi.ringStopped, [5]);
    });

    test(
      'stops when the server ends it (cancelled, missed, expired)',
      () async {
        incomingJson = {'data': callJson(direction: 'incoming')};
        start();
        signIn();
        await pumpEventQueue();
        incomingJson = {'data': null};
        bloc.add(const IncomingCallServerChanged());
        await pumpEventQueue();

        expect(systemUi.ringStopped, [5]);
      },
    );

    test('stops when the member signs out', () async {
      incomingJson = {'data': callJson(direction: 'incoming')};
      start();
      signIn();
      await pumpEventQueue();
      bloc.add(const IncomingCallSessionEnded());
      await pumpEventQueue();

      expect(systemUi.ringStarted, [5]);
      expect(systemUi.ringStopped, [5]);
    });

    test('stops when the app goes to the background', () async {
      incomingJson = {'data': callJson(direction: 'incoming')};
      start();
      signIn();
      await pumpEventQueue();
      bloc.add(const IncomingCallForegroundChanged(false));
      await pumpEventQueue();

      expect(systemUi.ringStopped, [5]);
    });

    test('a call that is already over never starts a ring', () async {
      incomingJson = {'data': null};
      start();
      signIn();
      await pumpEventQueue();

      expect(systemUi.ringStarted, isEmpty);
    });
  });

  test('the call in progress is reported to the system', () async {
    start();
    bloc
      ..add(const IncomingCallActiveCallChanged(true))
      ..add(const IncomingCallActiveCallChanged(true))
      ..add(const IncomingCallActiveCallChanged(false));
    await pumpEventQueue();

    expect(systemUi.inProgress, [true, false]);
  });

  group('MethodChannelIncomingCallSystemUi', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel = MethodChannel('luvzy/incoming_call');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    test('a missing channel is a safe no-op', () async {
      final ui = MethodChannelIncomingCallSystemUi(android: true);

      expect(await ui.takeLaunchAction(), isNull);
      await ui.dismiss(1);
      await ui.setCallInProgress(true);
    });

    test('other platforms do nothing', () async {
      final ui = MethodChannelIncomingCallSystemUi(android: false);

      expect(await ui.takeLaunchAction(), isNull);
      expect(await ui.actions.isEmpty, isTrue);
    });

    test('reads the launch action and sends dismiss and progress', () async {
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return call.method == 'takeLaunchAction'
            ? {'action': 'answer', 'callId': 12}
            : null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final ui = MethodChannelIncomingCallSystemUi(android: true);

      expect(
        await ui.takeLaunchAction(),
        const IncomingCallSystemAction(_answer, 12),
      );
      await ui.dismiss(12);
      await ui.setCallInProgress(true);
      await ui.startRing(12);
      await ui.stopRing(12);

      expect(calls.map((c) => c.method), [
        'takeLaunchAction',
        'dismiss',
        'setCallInProgress',
        'startRing',
        'stopRing',
      ]);
      expect(calls[1].arguments, {'callId': '12'});
      expect(calls[2].arguments, {'active': true});
      expect(calls[3].arguments, {'callId': '12'});
      expect(calls[4].arguments, {'callId': '12'});
    });
  });
}
