// Port of test/call_controller_test.dart (44 scenarios) to ActiveCallBloc and
// IncomingCallBloc. Same fake media engine, same API answers, same timings.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_activity.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_outcomes.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_record.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_target.dart';
import 'package:luvzy_app/modules/calls/domain/services/rtc_engine.dart';
import 'package:luvzy_app/modules/calls/incoming/presentation/bloc/incoming_call_event.dart';
import 'package:luvzy_app/modules/calls/incoming/presentation/bloc/incoming_call_state.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_event.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_state.dart';

import '../../fakes/calls/call_fakes.dart';
import '../../fakes/calls/call_harness.dart';
import '../../fakes/core/fake_http_adapter.dart';

Future<void> _hangUp(WidgetTester tester, CallHarness h) async {
  h.bloc.add(const ActiveCallHangUpRequested());
  await tester.pump(tick);
}

void main() {
  testWidgets('outgoing call: ring, answer, heartbeat warnings, server end', (
    tester,
  ) async {
    final h = CallHarness();
    h.api.reply(
      'POST',
      '/calls',
      201,
      sessionBody(
        callJson(
          billing: {
            'balance': 560,
            'funded_until': null,
            'seconds_remaining': null,
            'low_balance': false,
          },
        ),
      ),
    );
    var polls = 0;
    h.api.on('GET', '/calls/5', (_) {
      polls++;
      return FakeResponse.json(
        200,
        callBody(
          callJson(
            status: polls < 2 ? 'ringing' : 'ongoing',
            billing: {
              'balance': 520,
              'funded_until': null,
              'seconds_remaining': null,
              'low_balance': false,
            },
          ),
        ),
      );
    });
    var beats = 0;
    h.api.on('POST', '/calls/5/heartbeat', (_) {
      beats++;
      if (beats == 1) {
        return FakeResponse.json(
          200,
          callBody(
            callJson(
              status: 'ongoing',
              billing: {
                'balance': 10,
                'funded_until': null,
                'seconds_remaining': 20,
                'low_balance': true,
              },
            ),
          ),
        );
      }
      return FakeResponse.json(
        200,
        callBody(callJson(status: 'ended', endReason: 'insufficient_balance')),
      );
    });

    await h.placeCall(tester);

    expect(h.phase, CallPhase.ringing);
    expect(h.permissions.requested, [true]);
    final create = h.api.sent('POST', '/calls').single.json;
    expect(create['type'], 'video');
    expect(create['random'], true);
    expect(create['idempotency_key'], isA<String>());
    expect(h.rtc.joined, isTrue);
    expect(h.rtc.appId, 'agora-app');
    expect(h.rtc.joinedChannel, 'lvz_5_a1b2');
    expect(h.rtc.joinedToken, 'tok1');
    expect(h.rtc.joinedUid, 12);
    expect(h.rtc.joinedVideo, isTrue);
    expect(h.live.balance, 560);
    expect(h.activity, contains(const CallBalanceReported(560)));

    await tester.pump(const Duration(seconds: 2));
    expect(h.phase, CallPhase.ringing, reason: 'first poll still ringing');
    await tester.pump(const Duration(seconds: 2));
    expect(h.phase, CallPhase.ongoing, reason: 'second poll: answered');
    expect(h.live.balance, 520);

    await tester.pump(const Duration(seconds: 3));
    expect(h.live.elapsedSeconds, greaterThanOrEqualTo(3));
    expect(beats, 0);

    await tester.pump(const Duration(seconds: 15));
    expect(beats, 1);
    expect(h.live.lowBalance, isTrue);
    expect(h.live.secondsRemaining, inInclusiveRange(0, 20));
    expect(h.phase, CallPhase.ongoing);

    await tester.pump(const Duration(seconds: 15));
    expect(beats, 2);
    expect(h.phase, CallPhase.ended);
    expect(endMessageOf(h.state), contains('balance ran out'));
    expect(h.rtc.left, isTrue);
    expect(h.rtc.released, isTrue);
    expect(h.activity.last, const CallFinished());

    await h.close(tester);
  });

  testWidgets('paid outgoing call: no credentials while ringing, joins with '
      'a fetched token once answered', (tester) async {
    final h = CallHarness();
    h.api
      ..reply('POST', '/calls', 201, {
        // The server withholds media credentials from a paid ringing call.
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
    expect(h.phase, CallPhase.ringing);
    expect(h.rtc.joined, isFalse, reason: 'no join without credentials');
    expect(h.api.sent('POST', '/calls/5/end'), isEmpty);

    await tester.pump(const Duration(seconds: 2));
    expect(h.phase, CallPhase.ringing);
    expect(h.rtc.joined, isFalse);

    await tester.pump(const Duration(seconds: 2));
    expect(h.phase, CallPhase.ongoing);
    expect(h.api.sent('POST', '/calls/5/token'), hasLength(1));
    expect(h.rtc.joined, isTrue);
    expect(h.rtc.joinedToken, 'tok-after-answer');
    expect(h.rtc.joinedChannel, 'lvz_5_a1b2');
    expect(h.api.sent('POST', '/calls/5/end'), isEmpty);

    await h.close(tester);
  });

  testWidgets('paid outgoing call whose credentials cannot be fetched after '
      'the answer ends as not connected', (tester) async {
    final h = CallHarness();
    h.api
      ..reply('POST', '/calls', 201, {
        'data': {'call': callJson(), 'rtc': null},
      })
      ..reply('POST', '/calls/5/token', 500, {'message': 'down'})
      ..reply(
        'POST',
        '/calls/5/end',
        200,
        callBody(callJson(status: 'ended', endReason: 'hangup')),
      );
    h.api.reply('GET', '/calls/5', 200, callBody(callJson(status: 'ongoing')));

    await h.placeCall(tester);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 2));
    expect(
      h.api.sent('POST', '/calls/5/token').length,
      greaterThanOrEqualTo(2),
    );
    expect(h.rtc.joined, isFalse);
    expect(h.phase, CallPhase.ended);
    expect(h.api.sent('POST', '/calls/5/end'), hasLength(1));

    await h.close(tester);
  });

  testWidgets('a free call whose link fails while ringing still reads as a '
      'lost connection, not as cancelled by me', (tester) async {
    final h = CallHarness();
    h.api
      ..reply('POST', '/calls', 201, sessionBody(callJson(type: 'audio')))
      ..reply('GET', '/calls/5', 200, callBody(callJson()))
      ..reply(
        'POST',
        '/calls/5/end',
        200,
        callBody(callJson(status: 'cancelled', endReason: 'cancelled')),
      );
    await h.placeCall(tester, type: CallType.audio);
    expect(h.phase, CallPhase.ringing);
    expect(h.rtc.joined, isTrue);
    h.rtc.emit(const RtcLinkChanged(RtcLinkState.failed));
    await tester.pump(tick);
    expect(h.phase, CallPhase.ended);
    expect(
      endMessageOf(h.state),
      'Call ended because the connection was lost.',
    );
    await h.close(tester);
  });

  testWidgets(
    'hanging up while ringing cancels the call and frees the engine',
    (tester) async {
      final h = CallHarness();
      h.api
        ..reply('POST', '/calls', 201, sessionBody(callJson(type: 'audio')))
        ..reply('GET', '/calls/5', 200, callBody(callJson()))
        ..reply(
          'POST',
          '/calls/5/end',
          200,
          callBody(callJson(status: 'cancelled')),
        );
      await h.placeCall(
        tester,
        type: CallType.audio,
        target: const CallTarget.profile('abc'),
      );
      expect(h.rtc.joinedVideo, isFalse);
      expect(h.permissions.requested, [false]);
      expect(h.api.sent('POST', '/calls').single.json['profile_key'], 'abc');

      await _hangUp(tester, h);
      // `end` cancels a ringing call and, unlike `cancel`, is also right
      // when the callee answered at that very moment.
      expect(h.api.sent('POST', '/calls/5/end'), hasLength(1));
      expect(h.api.sent('POST', '/calls/5/cancel'), isEmpty);
      expect(h.phase, CallPhase.ended);
      expect(h.rtc.released, isTrue);
      h.bloc.add(const ActiveCallReset());
      await tester.pump(tick);
      expect(h.state, const ActiveCallIdle());
      await h.close(tester);
    },
  );

  testWidgets(
    'a call the other side declined ends without notifying the server',
    (tester) async {
      final h = CallHarness();
      h.api
        ..reply('POST', '/calls', 201, sessionBody(callJson()))
        ..reply(
          'GET',
          '/calls/5',
          200,
          callBody(callJson(status: 'rejected', endReason: 'rejected')),
        );
      await h.placeCall(tester, target: const CallTarget.callee(9));
      expect(h.api.sent('POST', '/calls').single.json['callee_id'], 9);
      await tester.pump(const Duration(seconds: 2));
      expect(h.phase, CallPhase.ended);
      expect(endMessageOf(h.state), 'Ananya declined the call.');
      expect(h.api.sent('POST', '/calls/5/cancel'), isEmpty);
      expect(h.rtc.released, isTrue);
      await h.close(tester);
    },
  );

  testWidgets('permission denial throws before any server call', (
    tester,
  ) async {
    final denied = CallHarness(permission: CallPermissionResult.denied);
    await denied.placeCall(tester);
    expect(
      denied.state,
      isA<ActiveCallStartFailed>().having(
        (s) => s.reason,
        'reason',
        CallStartFailureReason.permissionDenied,
      ),
    );
    expect(denied.api.sent('POST', '/calls'), isEmpty);
    expect(denied.phase, CallPhase.idle);
    await denied.close(tester);

    final blocked = CallHarness(
      permission: CallPermissionResult.permanentlyDenied,
    );
    await blocked.placeCall(tester, type: CallType.audio);
    expect(
      blocked.state,
      isA<ActiveCallStartFailed>()
          .having(
            (s) => s.reason,
            'reason',
            CallStartFailureReason.permissionBlocked,
          )
          .having((s) => s.video, 'video', isFalse),
    );
    await blocked.close(tester);
  });

  testWidgets('insufficient coins (422) reports required coins and balance', (
    tester,
  ) async {
    final h = CallHarness();
    h.api.reply('POST', '/calls', 422, {
      'message': 'Not enough coins to start this call.',
      'errors': {
        'coins': ['Not enough coins'],
      },
      'required_coins': 40,
      'balance': 10,
    });
    await h.placeCall(tester);
    final failed = h.state as ActiveCallStartFailed;
    expect(failed.reason, CallStartFailureReason.insufficientCoins);
    expect(failed.requiredCoins, 40);
    expect(failed.balance, 10);
    expect(h.phase, CallPhase.idle);
    expect(h.rtc.joined, isFalse);
    await h.close(tester);
  });

  testWidgets('409 busy, 403 blocked and 503 disabled map to start failures', (
    tester,
  ) async {
    final h = CallHarness();
    for (final entry in {
      409: CallStartFailureReason.busy,
      403: CallStartFailureReason.rejected,
      503: CallStartFailureReason.unavailable,
    }.entries) {
      h.api.reply('POST', '/calls', entry.key, {
        'message': 'nope ${entry.key}',
      });
      await h.placeCall(tester);
      expect(
        h.state,
        isA<ActiveCallStartFailed>()
            .having((s) => s.reason, 'reason', entry.value)
            .having(
              (s) => s.failure?.serverMessage,
              'message',
              'nope ${entry.key}',
            ),
      );
    }
    await h.close(tester);
  });

  testWidgets(
    'callee accepting joins the channel and hangs up with POST /end',
    (tester) async {
      final h = CallHarness(role: 'girl');
      h.api
        ..reply(
          'POST',
          '/calls/5/end',
          200,
          callBody(callJson(status: 'ended')),
        )
        ..reply(
          'POST',
          '/calls/5/heartbeat',
          200,
          callBody(callJson(status: 'ongoing', direction: 'incoming')),
        );
      await h.acceptCall(tester);
      expect(h.phase, CallPhase.ongoing);
      expect(h.rtc.joinedChannel, 'lvz_5_a1b2');
      expect(h.live.call?.isIncoming, isTrue);

      await tester.pump(const Duration(seconds: 15));
      expect(h.api.sent('POST', '/calls/5/heartbeat'), hasLength(1));

      await _hangUp(tester, h);
      final end = h.api.sent('POST', '/calls/5/end').single;
      expect(end.json['reason'], 'hangup');
      expect(h.phase, CallPhase.ended);
      expect(h.rtc.released, isTrue);
      await h.close(tester);
    },
  );

  testWidgets(
    'RTC events: remote video, reconnecting, token renewal, peer leaves',
    (tester) async {
      final h = CallHarness(role: 'girl');
      h.api
        ..reply('POST', '/calls/5/token', 200, {
          'data': {'rtc': rtcJson('tok2')},
        })
        ..reply(
          'POST',
          '/calls/5/end',
          200,
          callBody(callJson(status: 'ended')),
        )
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
        );
      await h.acceptCall(tester);

      h.rtc.emit(const RtcRemoteJoined(77));
      await tester.pump(tick);
      expect(h.live.remoteUid, 77);

      h.rtc.emit(const RtcLinkChanged(RtcLinkState.reconnecting));
      await tester.pump(tick);
      expect(h.live.reconnecting, isTrue);
      h.rtc.emit(const RtcLinkChanged(RtcLinkState.connected));
      await tester.pump(tick);
      expect(h.live.reconnecting, isFalse);

      h.rtc.emit(const RtcTokenWillExpire());
      await tester.pump(tick);
      expect(h.api.sent('POST', '/calls/5/token'), hasLength(1));
      expect(h.rtc.renewedTokens, ['tok2']);

      h.rtc.emit(const RtcRemoteOffline(77));
      await tester.pump(tick);
      expect(h.phase, CallPhase.ended);
      expect(endMessageOf(h.state), 'The other person left the call.');
      expect(
        h.api.sent('POST', '/calls/5/end').single.json['reason'],
        'hangup',
      );
      expect(h.rtc.released, isTrue);
      await h.close(tester);
    },
  );

  testWidgets('a lost connection ends the call as connection_lost', (
    tester,
  ) async {
    final h = CallHarness(role: 'girl');
    h.api
      ..reply('POST', '/calls/5/end', 200, callBody(callJson(status: 'ended')))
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
        callBody(callJson(status: 'ongoing')),
      );
    await h.acceptCall(tester);
    h.rtc.emit(const RtcLinkChanged(RtcLinkState.failed));
    await tester.pump(tick);
    expect(h.api.sent('GET', '/calls/5'), hasLength(1));
    expect(h.phase, CallPhase.ended);
    expect(
      endMessageOf(h.state),
      'Call ended because the connection was lost.',
    );
    expect(
      h.api.sent('POST', '/calls/5/end').single.json['reason'],
      'connection_lost',
    );
    await h.close(tester);
  });

  group('server-checked conclusion (F2)', () {
    CallHarness incomingHarness() {
      final h = CallHarness(role: 'girl');
      h.api
        ..reply(
          'POST',
          '/calls/5/end',
          200,
          callBody(callJson(status: 'ended')),
        )
        ..reply(
          'POST',
          '/calls/5/heartbeat',
          200,
          callBody(callJson(status: 'ongoing', direction: 'incoming')),
        );
      return h;
    }

    testWidgets('banned by the server with a terminal call: no end request', (
      tester,
    ) async {
      final h = incomingHarness();
      h.api.reply(
        'GET',
        '/calls/5',
        200,
        callBody(
          callJson(
            status: 'ended',
            direction: 'incoming',
            endReason: 'insufficient_balance',
          ),
        ),
      );
      await h.acceptCall(tester);
      h.rtc.emit(
        const RtcLinkChanged(
          RtcLinkState.failed,
          reason: RtcLinkReason.bannedByServer,
        ),
      );
      await tester.pump(tick);
      expect(h.api.sent('GET', '/calls/5'), hasLength(1));
      expect(h.phase, CallPhase.ended);
      expect(endMessageOf(h.state), 'The call ended.');
      expect(h.api.sent('POST', '/calls/5/end'), isEmpty);
      expect(h.rtc.released, isTrue);
      await h.close(tester);
    });

    testWidgets('disconnected with a token or ban reason concludes; a plain '
        'leave does not', (tester) async {
      final h = incomingHarness();
      h.api.reply(
        'GET',
        '/calls/5',
        200,
        callBody(
          callJson(
            status: 'ended',
            direction: 'incoming',
            endReason: 'timeout',
          ),
        ),
      );
      await h.acceptCall(tester);
      h.rtc.emit(
        const RtcLinkChanged(
          RtcLinkState.disconnected,
          reason: RtcLinkReason.leftChannel,
        ),
      );
      await tester.pump(tick);
      expect(h.phase, CallPhase.ongoing);
      expect(h.api.sent('GET', '/calls/5'), isEmpty);

      h.rtc.emit(
        const RtcLinkChanged(
          RtcLinkState.disconnected,
          reason: RtcLinkReason.tokenExpired,
        ),
      );
      await tester.pump(tick);
      expect(h.api.sent('GET', '/calls/5'), hasLength(1));
      expect(h.phase, CallPhase.ended);
      expect(h.api.sent('POST', '/calls/5/end'), isEmpty);
      await h.close(tester);
    });

    testWidgets('failed while the server still runs the call ends it as '
        'connection_lost, once', (tester) async {
      final h = incomingHarness();
      h.api.reply(
        'GET',
        '/calls/5',
        200,
        callBody(callJson(status: 'ongoing', direction: 'incoming')),
      );
      await h.acceptCall(tester);
      h.rtc
        ..emit(const RtcLinkChanged(RtcLinkState.failed))
        ..emit(const RtcLinkChanged(RtcLinkState.failed));
      await tester.pump(tick);
      expect(h.phase, CallPhase.ended);
      expect(h.api.sent('GET', '/calls/5'), hasLength(1));
      final end = h.api.sent('POST', '/calls/5/end').single;
      expect(end.json['reason'], 'connection_lost');
      await h.close(tester);
    });

    testWidgets('a server that settled the call just after the check keeps '
        'its own reason (coins ran out at the funded horizon)', (tester) async {
      final h = incomingHarness();
      h.api
        ..reply(
          'GET',
          '/calls/5',
          200,
          callBody(callJson(status: 'ongoing', direction: 'incoming')),
        )
        ..reply(
          'POST',
          '/calls/5/end',
          200,
          callBody(
            callJson(
              status: 'ended',
              direction: 'incoming',
              endReason: 'insufficient_balance',
            ),
          ),
        );
      await h.acceptCall(tester);
      h.rtc.emit(
        const RtcLinkChanged(
          RtcLinkState.disconnected,
          reason: RtcLinkReason.bannedByServer,
        ),
      );
      await tester.pump(tick);
      expect(h.phase, CallPhase.ended);
      expect(
        h.api.sent('POST', '/calls/5/end').single.json['reason'],
        'connection_lost',
      );
      // Not "Call ended because the connection was lost.": the callee sees
      // the neutral line, the caller would see that his balance ran out.
      expect(endMessageOf(h.state), 'The call ended.');
      await h.close(tester);
    });

    testWidgets('an unreachable server also ends it as connection_lost', (
      tester,
    ) async {
      final h = incomingHarness();
      h.api.reply('GET', '/calls/5', 500, {'message': 'down'});
      await h.acceptCall(tester);
      h.rtc.emit(const RtcLinkChanged(RtcLinkState.failed));
      await tester.pump(tick);
      expect(h.phase, CallPhase.ended);
      expect(
        h.api.sent('POST', '/calls/5/end').single.json['reason'],
        'connection_lost',
      );
      await h.close(tester);
    });
  });

  group('media token expiry recovery', () {
    const expired = RtcLinkChanged(
      RtcLinkState.disconnected,
      reason: RtcLinkReason.tokenExpired,
    );

    CallHarness recoveryHarness({
      String callStatus = 'ongoing',
      int tokenStatus = 200,
    }) {
      final h = CallHarness(role: 'girl');
      h.api
        ..reply(
          'POST',
          '/calls/5/token',
          tokenStatus,
          tokenStatus == 200
              ? {
                  'data': {'rtc': rtcJson('tok2')},
                }
              : {'message': 'refused'},
        )
        ..reply(
          'POST',
          '/calls/5/end',
          200,
          callBody(callJson(status: 'ended')),
        )
        ..reply(
          'GET',
          '/calls/5',
          200,
          callBody(
            callJson(
              status: callStatus,
              direction: 'incoming',
              endReason: callStatus == 'ongoing' ? null : 'hangup',
            ),
          ),
        )
        ..reply(
          'POST',
          '/calls/5/heartbeat',
          200,
          callBody(callJson(status: 'ongoing', direction: 'incoming')),
        );
      return h;
    }

    testWidgets('disconnected(tokenExpired) renews the token, no end', (
      tester,
    ) async {
      final h = recoveryHarness();
      await h.acceptCall(tester);
      h.rtc.emit(expired);
      await tester.pump(tick);
      await tester.pump(tick);
      expect(h.live.reconnecting, isTrue);
      expect(h.api.sent('POST', '/calls/5/token'), hasLength(1));
      expect(h.rtc.renewedTokens, ['tok2']);
      expect(h.api.sent('POST', '/calls/5/end'), isEmpty);
      expect(h.phase, CallPhase.ongoing);

      h.rtc.emit(const RtcLinkChanged(RtcLinkState.connected));
      await tester.pump(tick);
      expect(h.live.reconnecting, isFalse);
      expect(h.phase, CallPhase.ongoing);
      // The recovery is over: nothing fires when its window ends.
      await tester.pump(const Duration(seconds: 40));
      expect(h.phase, CallPhase.ongoing);
      expect(h.api.sent('POST', '/calls/5/end'), isEmpty);
      expect(h.rtc.rejoinedTokens, isEmpty);
      await h.close(tester);
    });

    testWidgets('no link after the renewal: rejoins with a fresh token', (
      tester,
    ) async {
      final h = recoveryHarness();
      await h.acceptCall(tester);
      h.rtc.emit(expired);
      await tester.pump(const Duration(seconds: 7));
      expect(h.rtc.renewedTokens, ['tok2']);
      expect(h.rtc.rejoinedTokens, ['tok2']);
      expect(h.api.sent('POST', '/calls/5/end'), isEmpty);
      h.rtc.emit(const RtcLinkChanged(RtcLinkState.connected));
      await tester.pump(tick);
      expect(h.live.reconnecting, isFalse);
      expect(h.phase, CallPhase.ongoing);
      await h.close(tester);
    });

    testWidgets('server call already terminal: its reason, no end', (
      tester,
    ) async {
      final h = recoveryHarness(callStatus: 'ended');
      await h.acceptCall(tester);
      h.rtc.emit(expired);
      await tester.pump(tick);
      await tester.pump(tick);
      expect(h.phase, CallPhase.ended);
      expect(h.api.sent('POST', '/calls/5/end'), isEmpty);
      expect(h.api.sent('POST', '/calls/5/token'), isEmpty);
      await h.close(tester);
    });

    testWidgets('token refused with 409 concludes through the server', (
      tester,
    ) async {
      final h = recoveryHarness(tokenStatus: 409);
      await h.acceptCall(tester);
      h.rtc.emit(expired);
      await tester.pump(tick);
      await tester.pump(tick);
      await tester.pump(tick);
      expect(h.phase, CallPhase.ended);
      expect(h.rtc.renewedTokens, isEmpty);
      expect(h.rtc.rejoinedTokens, isEmpty);
      await h.close(tester);
    });

    testWidgets('no link within the window falls back to connection_lost', (
      tester,
    ) async {
      final h = recoveryHarness();
      await h.acceptCall(tester);
      h.rtc.emit(expired);
      await tester.pump(const Duration(seconds: 20));
      expect(h.phase, CallPhase.ongoing);
      expect(h.api.sent('POST', '/calls/5/end'), isEmpty);
      await tester.pump(const Duration(seconds: 11));
      expect(h.phase, CallPhase.ended);
      expect(
        h.api.sent('POST', '/calls/5/end').single.json['reason'],
        'connection_lost',
      );
      await h.close(tester);
    });

    testWidgets('failed(tokenExpired) recovers by rejoining', (tester) async {
      final h = recoveryHarness();
      await h.acceptCall(tester);
      h.rtc.emit(
        const RtcLinkChanged(
          RtcLinkState.failed,
          reason: RtcLinkReason.tokenExpired,
        ),
      );
      await tester.pump(tick);
      await tester.pump(tick);
      expect(h.rtc.rejoinedTokens, ['tok2']);
      expect(h.rtc.renewedTokens, isEmpty);
      expect(h.api.sent('POST', '/calls/5/end'), isEmpty);
      expect(h.live.reconnecting, isTrue);
      h.rtc.emit(const RtcLinkChanged(RtcLinkState.connected));
      await tester.pump(tick);
      expect(h.live.reconnecting, isFalse);
      expect(h.phase, CallPhase.ongoing);
      await h.close(tester);
    });

    testWidgets('banned and failed(other) still conclude at once', (
      tester,
    ) async {
      final h = recoveryHarness();
      await h.acceptCall(tester);
      h.rtc.emit(
        const RtcLinkChanged(
          RtcLinkState.disconnected,
          reason: RtcLinkReason.bannedByServer,
        ),
      );
      await tester.pump(tick);
      expect(h.phase, CallPhase.ended);
      expect(h.api.sent('POST', '/calls/5/end'), hasLength(1));
      expect(h.api.sent('POST', '/calls/5/token'), isEmpty);
      await h.close(tester);
    });

    testWidgets('hang-up during the recovery ends once', (tester) async {
      final h = recoveryHarness();
      await h.acceptCall(tester);
      h.rtc.emit(expired);
      await tester.pump(tick);
      await _hangUp(tester, h);
      expect(h.phase, CallPhase.ended);
      await tester.pump(const Duration(seconds: 40));
      final ends = h.api.sent('POST', '/calls/5/end');
      expect(ends, hasLength(1));
      expect(ends.single.json['reason'], 'hangup');
      await h.close(tester);
    });
    Future<CallHarness> callerOngoing(
      WidgetTester tester, {
      int tokenStatus = 200,
      String endStatus = 'ended',
      String? endReason,
    }) async {
      final h = CallHarness();
      h.api
        ..reply('POST', '/calls', 201, sessionBody(callJson()))
        ..reply('GET', '/calls/5', 200, callBody(callJson(status: 'ongoing')))
        ..reply(
          'POST',
          '/calls/5/token',
          tokenStatus,
          tokenStatus == 200
              ? {
                  'data': {'rtc': rtcJson('tok2')},
                }
              : {'message': 'refused'},
        )
        ..reply(
          'POST',
          '/calls/5/end',
          200,
          callBody(callJson(status: endStatus, endReason: endReason)),
        )
        ..reply(
          'POST',
          '/calls/5/heartbeat',
          200,
          callBody(callJson(status: 'ongoing')),
        );
      await h.placeCall(tester);
      await tester.pump(const Duration(seconds: 4));
      expect(h.phase, CallPhase.ongoing);
      return h;
    }

    testWidgets('caller: renews, reconnects and keeps the call', (
      tester,
    ) async {
      final h = await callerOngoing(tester);
      h.rtc.emit(expired);
      await tester.pump(tick);
      await tester.pump(tick);
      expect(h.rtc.renewedTokens, ['tok2']);
      expect(h.api.sent('POST', '/calls/5/end'), isEmpty);
      h.rtc.emit(const RtcLinkChanged(RtcLinkState.connected));
      await tester.pump(tick);
      expect(h.live.reconnecting, isFalse);
      expect(h.phase, CallPhase.ongoing);
      await h.close(tester);
    });

    testWidgets('caller at the funded horizon: token 409 shows the server '
        'reason', (tester) async {
      final h = await callerOngoing(
        tester,
        tokenStatus: 409,
        endReason: 'insufficient_balance',
      );
      h.rtc.emit(expired);
      await tester.pump(tick);
      await tester.pump(tick);
      await tester.pump(tick);
      expect(h.phase, CallPhase.ended);
      expect(h.rtc.rejoinedTokens, isEmpty);
      expect(
        endMessageOf(h.state),
        isNot('Call ended because the connection was lost.'),
      );
      await h.close(tester);
    });

    testWidgets('no rejoin while the engine is connecting or reconnecting', (
      tester,
    ) async {
      final h = recoveryHarness();
      await h.acceptCall(tester);
      h.rtc.emit(expired);
      await tester.pump(tick);
      await tester.pump(tick);
      h.rtc.emit(const RtcLinkChanged(RtcLinkState.connecting));
      await tester.pump(const Duration(seconds: 13));
      expect(h.rtc.rejoinedTokens, isEmpty);
      h.rtc.emit(const RtcLinkChanged(RtcLinkState.reconnecting));
      await tester.pump(const Duration(seconds: 7));
      expect(h.rtc.rejoinedTokens, isEmpty);
      expect(h.api.sent('POST', '/calls/5/end'), isEmpty);
      // The attempt fails: now it rejoins.
      h.rtc.emit(const RtcLinkChanged(RtcLinkState.failed));
      await tester.pump(const Duration(seconds: 7));
      expect(h.rtc.rejoinedTokens, isNotEmpty);
      await h.close(tester);
    });

    testWidgets('a token still valid is reused across rounds', (tester) async {
      final h = recoveryHarness();
      await h.acceptCall(tester);
      h.rtc.emit(expired);
      await tester.pump(const Duration(seconds: 20));
      expect(h.rtc.rejoinedTokens.length, greaterThanOrEqualTo(2));
      expect(h.api.sent('POST', '/calls/5/token'), hasLength(1));
      await h.close(tester);
    });

    testWidgets('failed(bannedByServer) during recovery concludes at once', (
      tester,
    ) async {
      final h = recoveryHarness();
      await h.acceptCall(tester);
      h.rtc.emit(expired);
      await tester.pump(tick);
      await tester.pump(tick);
      h.rtc.emit(
        const RtcLinkChanged(
          RtcLinkState.failed,
          reason: RtcLinkReason.bannedByServer,
        ),
      );
      await tester.pump(tick);
      expect(h.phase, CallPhase.ended);
      expect(h.api.sent('POST', '/calls/5/end'), hasLength(1));
      await h.close(tester);
    });

    testWidgets('failed(other) outside recovery concludes at once', (
      tester,
    ) async {
      final h = recoveryHarness();
      await h.acceptCall(tester);
      h.rtc.emit(const RtcLinkChanged(RtcLinkState.failed));
      await tester.pump(tick);
      expect(h.phase, CallPhase.ended);
      expect(h.api.sent('POST', '/calls/5/token'), isEmpty);
      expect(
        h.api.sent('POST', '/calls/5/end').single.json['reason'],
        'connection_lost',
      );
      await h.close(tester);
    });

    testWidgets('a peer-grace server check overlapping the window end still '
        'ends the call', (tester) async {
      final h = recoveryHarness();
      await h.acceptCall(tester);
      h.rtc.emit(const RtcRemoteJoined(77));
      await tester.pump(tick);
      h.rtc.emit(expired);
      await tester.pump(tick);
      await tester.pump(tick);
      h.api.hold('/calls/5');
      h.rtc.emit(const RtcRemoteOffline(77, dropped: true));
      await tester.pump(const Duration(seconds: 31));
      expect(h.phase, CallPhase.ongoing);
      h.api.release('/calls/5');
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      expect(h.phase, CallPhase.ended);
      expect(h.api.sent('POST', '/calls/5/end'), hasLength(1));
      await h.close(tester);
    });

    testWidgets('failed(tokenExpired) during a slow peer-grace server check '
        'still recovers the link', (tester) async {
      final h = recoveryHarness();
      await h.acceptCall(tester);
      h.rtc.emit(const RtcRemoteJoined(77));
      await tester.pump(tick);
      h.api.hold('/calls/5');
      h.rtc.emit(const RtcRemoteOffline(77, dropped: true));
      // The peer grace ends and its server check hangs.
      await tester.pump(const Duration(seconds: 21));
      // A failed link sends no later event: this one must not be dropped.
      h.rtc.emit(
        const RtcLinkChanged(
          RtcLinkState.failed,
          reason: RtcLinkReason.tokenExpired,
        ),
      );
      await tester.pump(tick);
      expect(h.live.reconnecting, isTrue);
      h.api.release('/calls/5');
      await tester.pump(tick);
      await tester.pump(tick);
      expect(h.api.sent('POST', '/calls/5/token'), hasLength(1));
      expect(h.rtc.rejoinedTokens, ['tok2']);
      expect(h.api.sent('POST', '/calls/5/end'), isEmpty);
      expect(h.phase, CallPhase.ongoing);
      h.rtc.emit(const RtcLinkChanged(RtcLinkState.connected));
      await tester.pump(tick);
      expect(h.phase, CallPhase.ongoing);
      await h.close(tester);
    });
  });

  group('deliberate peer leave', () {
    CallHarness leaveHarness() {
      final h = CallHarness(role: 'girl');
      h.api
        ..reply(
          'POST',
          '/calls/5/end',
          200,
          callBody(callJson(status: 'ended')),
        )
        ..reply(
          'POST',
          '/calls/5/heartbeat',
          200,
          callBody(callJson(status: 'ongoing', direction: 'incoming')),
        );
      return h;
    }

    testWidgets('a server-ended call shows the server reason, sends no end', (
      tester,
    ) async {
      final h = leaveHarness();
      h.api.reply(
        'GET',
        '/calls/5',
        200,
        callBody(
          callJson(
            status: 'ended',
            direction: 'incoming',
            endReason: 'insufficient_balance',
          ),
        ),
      );
      await h.acceptCall(tester);
      h.rtc.emit(const RtcRemoteOffline(77));
      await tester.pump(tick);
      expect(h.api.sent('GET', '/calls/5'), hasLength(1));
      expect(h.phase, CallPhase.ended);
      expect(endMessageOf(h.state), 'The call ended.');
      expect(h.api.sent('POST', '/calls/5/end'), isEmpty);
      await h.close(tester);
    });

    testWidgets('a call the server still runs ends as a hangup', (
      tester,
    ) async {
      final h = leaveHarness();
      h.api.reply(
        'GET',
        '/calls/5',
        200,
        callBody(callJson(status: 'ongoing', direction: 'incoming')),
      );
      await h.acceptCall(tester);
      h.rtc.emit(const RtcRemoteOffline(77));
      await tester.pump(tick);
      expect(h.phase, CallPhase.ended);
      expect(endMessageOf(h.state), 'The other person left the call.');
      expect(
        h.api.sent('POST', '/calls/5/end').single.json['reason'],
        'hangup',
      );
      await h.close(tester);
    });

    testWidgets('an unreachable server falls back to the hangup too', (
      tester,
    ) async {
      final h = leaveHarness();
      h.api.reply('GET', '/calls/5', 500, {'message': 'down'});
      await h.acceptCall(tester);
      h.rtc.emit(const RtcRemoteOffline(77));
      await tester.pump(tick);
      expect(h.phase, CallPhase.ended);
      expect(endMessageOf(h.state), 'The other person left the call.');
      expect(
        h.api.sent('POST', '/calls/5/end').single.json['reason'],
        'hangup',
      );
      await h.close(tester);
    });
  });

  testWidgets('a late poll result for an earlier call cannot end the next', (
    tester,
  ) async {
    final h = CallHarness();
    h.api
      ..reply('POST', '/calls', 201, sessionBody(callJson(type: 'audio')))
      ..reply('GET', '/calls/5', 200, callBody(callJson(status: 'cancelled')))
      ..reply(
        'POST',
        '/calls/5/cancel',
        200,
        callBody(callJson(status: 'cancelled')),
      )
      ..hold('/calls/5');
    await h.placeCall(tester, type: CallType.audio);
    await tester.pump(const Duration(seconds: 2));
    expect(
      h.api.started.where((p) => p == '/calls/5'),
      hasLength(1),
      reason: 'the poll for call A is in flight',
    );

    await _hangUp(tester, h);
    expect(h.phase, CallPhase.ended);
    h.bloc.add(const ActiveCallReset());
    await tester.pump(tick);

    h.api
      ..reply(
        'POST',
        '/calls',
        201,
        sessionBody(callJson(id: 6, type: 'audio')),
      )
      ..reply('GET', '/calls/6', 200, callBody(callJson(id: 6)));
    await h.placeCall(tester, type: CallType.audio);
    expect(h.live.call?.id, 6);
    expect(h.phase, CallPhase.ringing);

    h.api.release('/calls/5');
    await tester.pump(tick);
    await tester.pump(tick);
    expect(h.phase, CallPhase.ringing, reason: 'call B is untouched');
    expect(h.live.call?.id, 6);
    await h.close(tester);
  });

  group('peer drop grace (F3)', () {
    CallHarness graceHarness() {
      final h = CallHarness(role: 'girl');
      h.api
        ..reply(
          'POST',
          '/calls/5/end',
          200,
          callBody(callJson(status: 'ended')),
        )
        ..reply(
          'POST',
          '/calls/5/heartbeat',
          200,
          callBody(callJson(status: 'ongoing', direction: 'incoming')),
        );
      return h;
    }

    testWidgets('a peer that rejoins within the grace keeps the call going', (
      tester,
    ) async {
      final h = graceHarness();
      h.api.reply(
        'GET',
        '/calls/5',
        200,
        callBody(callJson(status: 'ongoing', direction: 'incoming')),
      );
      await h.acceptCall(tester);
      h.rtc.emit(const RtcRemoteJoined(77));
      await tester.pump(tick);

      h.rtc.emit(const RtcRemoteOffline(77, dropped: true));
      await tester.pump(tick);
      expect(h.phase, CallPhase.ongoing);
      expect(h.live.reconnecting, isTrue);
      expect(h.live.remoteUid, isNull);

      // Our own link recovering does not clear the peer's flag.
      h.rtc.emit(const RtcLinkChanged(RtcLinkState.connected));
      await tester.pump(tick);
      expect(h.live.reconnecting, isTrue);

      await tester.pump(const Duration(seconds: 10));
      h.rtc.emit(const RtcRemoteJoined(77));
      await tester.pump(tick);
      expect(h.live.reconnecting, isFalse);
      expect(h.live.remoteUid, 77);

      await tester.pump(const Duration(seconds: 30));
      expect(h.phase, CallPhase.ongoing);
      expect(h.api.sent('GET', '/calls/5'), isEmpty);
      expect(h.api.sent('POST', '/calls/5/end'), isEmpty);
      await h.close(tester);
    });

    testWidgets('grace expiry checks the server and shows its reason', (
      tester,
    ) async {
      final h = graceHarness();
      h.api.reply(
        'GET',
        '/calls/5',
        200,
        callBody(
          callJson(
            status: 'ended',
            direction: 'incoming',
            endReason: 'insufficient_balance',
          ),
        ),
      );
      await h.acceptCall(tester);
      h.rtc.emit(const RtcRemoteJoined(77));
      h.rtc.emit(const RtcRemoteOffline(77, dropped: true));
      await tester.pump(const Duration(seconds: 19));
      expect(h.phase, CallPhase.ongoing);
      expect(h.api.sent('GET', '/calls/5'), isEmpty);

      await tester.pump(const Duration(seconds: 1));
      expect(h.api.sent('GET', '/calls/5'), hasLength(1));
      expect(h.phase, CallPhase.ended);
      expect(endMessageOf(h.state), 'The call ended.');
      expect(h.api.sent('POST', '/calls/5/end'), isEmpty);
      await h.close(tester);
    });

    testWidgets('grace expiry with the call still live does not end it', (
      tester,
    ) async {
      final h = graceHarness();
      h.api.reply(
        'GET',
        '/calls/5',
        200,
        callBody(callJson(status: 'ongoing', direction: 'incoming')),
      );
      await h.acceptCall(tester);
      h.rtc.emit(const RtcRemoteOffline(77, dropped: true));
      await tester.pump(const Duration(seconds: 20));
      expect(h.api.sent('GET', '/calls/5'), hasLength(1));
      expect(h.phase, CallPhase.ongoing);
      expect(h.live.reconnecting, isTrue);
      expect(h.api.sent('POST', '/calls/5/end'), isEmpty);
      await h.close(tester);
    });

    testWidgets('peer offline for 90 s while the server says ongoing: the '
        'app never ends the call; the server then ends it and its reason '
        'is shown', (tester) async {
      final h = graceHarness();
      h.api.reply(
        'GET',
        '/calls/5',
        200,
        callBody(callJson(status: 'ongoing', direction: 'incoming')),
      );
      await h.acceptCall(tester);
      h.rtc.emit(const RtcRemoteJoined(77));
      h.rtc.emit(const RtcRemoteOffline(77, dropped: true));
      for (var i = 0; i < 9; i++) {
        await tester.pump(const Duration(seconds: 10));
      }
      expect(h.phase, CallPhase.ongoing);
      expect(h.live.reconnecting, isTrue);
      expect(h.api.sent('POST', '/calls/5/end'), isEmpty);
      expect(h.api.sent('GET', '/calls/5'), isNotEmpty);

      h.api.reply(
        'GET',
        '/calls/5',
        200,
        callBody(
          callJson(
            status: 'ended',
            direction: 'incoming',
            endReason: 'connection_lost',
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 20));
      expect(h.phase, CallPhase.ended);
      expect(
        endMessageOf(h.state),
        'Call ended because the connection was lost.',
      );
      expect(h.api.sent('POST', '/calls/5/end'), isEmpty);
      await h.close(tester);
    });

    testWidgets('peer back after a long drop: call carries on, no more '
        'checks', (tester) async {
      final h = graceHarness();
      h.api.reply(
        'GET',
        '/calls/5',
        200,
        callBody(callJson(status: 'ongoing', direction: 'incoming')),
      );
      await h.acceptCall(tester);
      h.rtc.emit(const RtcRemoteJoined(77));
      h.rtc.emit(const RtcRemoteOffline(77, dropped: true));
      await tester.pump(const Duration(seconds: 50));
      expect(h.phase, CallPhase.ongoing);
      final checks = h.api.sent('GET', '/calls/5').length;

      h.rtc.emit(const RtcRemoteJoined(77));
      await tester.pump(tick);
      expect(h.live.reconnecting, isFalse);
      await tester.pump(const Duration(seconds: 60));
      expect(h.phase, CallPhase.ongoing);
      expect(h.api.sent('GET', '/calls/5'), hasLength(checks));
      expect(h.api.sent('POST', '/calls/5/end'), isEmpty);
      await h.close(tester);
    });

    testWidgets('hanging up during the grace cancels its timer', (
      tester,
    ) async {
      final h = graceHarness();
      await h.acceptCall(tester);
      h.rtc.emit(const RtcRemoteOffline(77, dropped: true));
      await tester.pump(const Duration(seconds: 5));
      await _hangUp(tester, h);
      expect(h.phase, CallPhase.ended);
      await tester.pump(const Duration(seconds: 30));
      expect(h.api.sent('GET', '/calls/5'), isEmpty);
      await h.close(tester);
    });
  });

  group('server unreachable during the call', () {
    late bool down;
    late int status;

    CallHarness unreachableHarness({String serverStatus = 'ongoing'}) {
      down = false;
      status = 200;
      final h = CallHarness(role: 'girl');
      h.api
        ..reply(
          'POST',
          '/calls/5/end',
          200,
          callBody(callJson(status: 'ended')),
        )
        ..on('POST', '/calls/5/heartbeat', (_) {
          if (down) throw const SocketException('offline');
          if (status != 200) {
            return FakeResponse.json(status, {'message': 'refused'});
          }
          return FakeResponse.json(
            200,
            callBody(
              callJson(
                status: serverStatus,
                direction: 'incoming',
                endReason: serverStatus == 'ongoing' ? null : 'connection_lost',
              ),
            ),
          );
        });
      return h;
    }

    Future<void> beat(WidgetTester tester) =>
        tester.pump(const Duration(seconds: 15));

    testWidgets('two network failures show Reconnecting, a success hides it', (
      tester,
    ) async {
      final h = unreachableHarness();
      await h.acceptCall(tester);
      down = true;
      await beat(tester);
      expect(h.live.reconnecting, isFalse);
      await beat(tester);
      expect(h.live.reconnecting, isTrue);
      expect(h.phase, CallPhase.ongoing);

      down = false;
      await beat(tester);
      expect(h.live.reconnecting, isFalse);
      expect(h.phase, CallPhase.ongoing);
      await h.close(tester);
    });

    testWidgets('a success between failures resets the count', (tester) async {
      final h = unreachableHarness();
      await h.acceptCall(tester);
      down = true;
      await beat(tester);
      down = false;
      await beat(tester);
      down = true;
      await beat(tester);
      expect(h.live.reconnecting, isFalse);
      await h.close(tester);
    });

    testWidgets('Agora connected does not hide an unreachable server', (
      tester,
    ) async {
      final h = unreachableHarness();
      await h.acceptCall(tester);
      down = true;
      await beat(tester);
      await beat(tester);
      expect(h.live.reconnecting, isTrue);

      h.rtc.emit(const RtcLinkChanged(RtcLinkState.connected));
      await tester.pump(tick);
      expect(h.live.reconnecting, isTrue);
      await h.close(tester);
    });

    testWidgets('a heartbeat success does not hide Agora reconnecting', (
      tester,
    ) async {
      final h = unreachableHarness();
      await h.acceptCall(tester);
      down = true;
      await beat(tester);
      await beat(tester);
      h.rtc.emit(const RtcLinkChanged(RtcLinkState.reconnecting));
      await tester.pump(tick);
      expect(h.live.reconnecting, isTrue);

      down = false;
      await beat(tester);
      expect(h.live.reconnecting, isTrue);

      h.rtc.emit(const RtcLinkChanged(RtcLinkState.connected));
      await tester.pump(tick);
      expect(h.live.reconnecting, isFalse);
      await h.close(tester);
    });

    testWidgets('no end request is sent while unreachable', (tester) async {
      final h = unreachableHarness();
      await h.acceptCall(tester);
      down = true;
      for (var i = 0; i < 8; i++) {
        await beat(tester);
      }
      expect(h.live.reconnecting, isTrue);
      expect(h.phase, CallPhase.ongoing);
      expect(h.api.sent('POST', '/calls/5/end'), isEmpty);
      await h.close(tester);
    });

    testWidgets('timeout failures count too', (tester) async {
      final h = unreachableHarness();
      h.api.on('POST', '/calls/5/heartbeat', (_) {
        throw TimeoutException('slow');
      });
      await h.acceptCall(tester);
      await beat(tester);
      await beat(tester);
      expect(h.live.reconnecting, isTrue);
      await h.close(tester);
    });

    testWidgets('a 409 heartbeat answer does not count as unreachable', (
      tester,
    ) async {
      final h = unreachableHarness();
      await h.acceptCall(tester);
      status = 409;
      for (var i = 0; i < 4; i++) {
        await beat(tester);
      }
      expect(h.api.sent('POST', '/calls/5/heartbeat'), hasLength(4));
      expect(h.live.reconnecting, isFalse);

      // A server answer between two network failures resets the count.
      status = 200;
      down = true;
      await beat(tester);
      status = 409;
      down = false;
      await beat(tester);
      down = true;
      await beat(tester);
      expect(h.live.reconnecting, isFalse);
      await h.close(tester);
    });

    testWidgets('a terminal answer after reconnecting ends with its reason', (
      tester,
    ) async {
      final h = unreachableHarness(serverStatus: 'ended');
      await h.acceptCall(tester);
      down = true;
      await beat(tester);
      await beat(tester);
      expect(h.live.reconnecting, isTrue);

      down = false;
      await beat(tester);
      expect(h.phase, CallPhase.ended);
      expect(
        endMessageOf(h.state),
        'Call ended because the connection was lost.',
      );
      expect(h.api.sent('POST', '/calls/5/end'), isEmpty);
      await h.close(tester);
    });
  });

  group('token renewal (F1, F4)', () {
    CallHarness renewHarness() {
      final h = CallHarness(role: 'girl');
      h.api
        ..reply(
          'POST',
          '/calls/5/end',
          200,
          callBody(callJson(status: 'ended')),
        )
        ..reply(
          'POST',
          '/calls/5/heartbeat',
          200,
          callBody(callJson(status: 'ongoing', direction: 'incoming')),
        );
      return h;
    }

    void tokenReplies(CallHarness h, List<int> statuses) {
      var n = 0;
      h.api.on('POST', '/calls/5/token', (_) {
        final status = statuses[n < statuses.length ? n : statuses.length - 1];
        n++;
        return status == 200
            ? FakeResponse.json(200, {
                'data': {'rtc': rtcJson('tok2')},
              })
            : FakeResponse.json(status, {'message': 'nope'});
      });
    }

    testWidgets('onRequestToken fetches and applies a fresh token', (
      tester,
    ) async {
      final h = renewHarness();
      tokenReplies(h, [200]);
      await h.acceptCall(tester);
      h.rtc.emit(const RtcTokenExpired());
      await tester.pump(tick);
      expect(h.api.sent('POST', '/calls/5/token'), hasLength(1));
      expect(h.rtc.renewedTokens, ['tok2']);
      expect(h.phase, CallPhase.ongoing);
      await h.close(tester);
    });

    testWidgets('a failing renewal is retried with a backoff, then succeeds', (
      tester,
    ) async {
      final h = renewHarness();
      tokenReplies(h, [503, 500, 200]);
      await h.acceptCall(tester);
      h.rtc.emit(const RtcTokenWillExpire());
      await tester.pump(tick);
      expect(h.api.sent('POST', '/calls/5/token'), hasLength(1));
      expect(h.rtc.renewedTokens, isEmpty);

      await tester.pump(const Duration(seconds: 1));
      expect(h.api.sent('POST', '/calls/5/token'), hasLength(1));
      await tester.pump(const Duration(seconds: 1));
      expect(h.api.sent('POST', '/calls/5/token'), hasLength(2));

      await tester.pump(const Duration(seconds: 5));
      expect(h.api.sent('POST', '/calls/5/token'), hasLength(3));
      expect(h.rtc.renewedTokens, ['tok2']);

      await tester.pump(const Duration(seconds: 30));
      expect(h.api.sent('POST', '/calls/5/token'), hasLength(3));
      expect(h.phase, CallPhase.ongoing);
      await h.close(tester);
    });

    testWidgets('renewal gives up after three retries', (tester) async {
      final h = renewHarness();
      tokenReplies(h, [503]);
      await h.acceptCall(tester);
      h.rtc.emit(const RtcTokenWillExpire());
      await tester.pump(const Duration(seconds: 2 + 5 + 10));
      expect(h.api.sent('POST', '/calls/5/token'), hasLength(4));
      await tester.pump(const Duration(seconds: 60));
      expect(h.api.sent('POST', '/calls/5/token'), hasLength(4));
      expect(h.rtc.renewedTokens, isEmpty);
      expect(h.phase, CallPhase.ongoing);
      await h.close(tester);
    });

    testWidgets('retries stop when the call finishes', (tester) async {
      final h = renewHarness();
      tokenReplies(h, [503]);
      await h.acceptCall(tester);
      h.rtc.emit(const RtcTokenWillExpire());
      await tester.pump(tick);
      await _hangUp(tester, h);
      await tester.pump(const Duration(seconds: 60));
      expect(h.api.sent('POST', '/calls/5/token'), hasLength(1));
      await h.close(tester);
    });

    testWidgets('409 on renewal runs the server check', (tester) async {
      final h = renewHarness();
      tokenReplies(h, [409]);
      h.api.reply(
        'GET',
        '/calls/5',
        200,
        callBody(
          callJson(
            status: 'ended',
            direction: 'incoming',
            endReason: 'timeout',
          ),
        ),
      );
      await h.acceptCall(tester);
      h.rtc.emit(const RtcTokenWillExpire());
      await tester.pump(tick);
      expect(h.api.sent('POST', '/calls/5/token'), hasLength(1));
      expect(h.api.sent('GET', '/calls/5'), hasLength(1));
      expect(h.phase, CallPhase.ended);
      expect(h.api.sent('POST', '/calls/5/end'), isEmpty);
      expect(h.rtc.renewedTokens, isEmpty);
      await h.close(tester);
    });
  });

  group('token renewal follows the funded horizon', () {
    final t0 = DateTime.utc(2026, 11, 19, 10, 0, 10);
    String at(int seconds) =>
        t0.add(Duration(seconds: seconds)).toIso8601String();

    Map<String, Object?> funded(int untilSeconds) => {
      ...billing(60),
      'funded_until': at(untilSeconds),
    };

    Map<String, Object?> session(Map<String, Object?> call, int expiresIn) => {
      'data': {
        'call': call,
        'rtc': {...rtcJson(), 'expires_at': at(expiresIn)},
      },
    };

    /// An outgoing audio call answered at the first ring poll (t = 2 s) whose
    /// token ends 60 s after t0; heartbeat n answers with `beat(n)`.
    Future<(CallHarness, int Function())> outgoing(
      WidgetTester tester, {
      required Map<String, Object?> Function(int n) beat,
      String beatStatus = 'ongoing',
    }) async {
      final h = CallHarness(now: () => t0);
      h.api
        ..reply(
          'POST',
          '/calls',
          201,
          session(callJson(billing: funded(60)), 60),
        )
        ..reply(
          'GET',
          '/calls/5',
          200,
          callBody(callJson(status: 'ongoing', billing: funded(60))),
        )
        ..reply(
          'POST',
          '/calls/5/end',
          200,
          callBody(callJson(status: 'ended')),
        );
      var beats = 0;
      h.api.on('POST', '/calls/5/heartbeat', (_) {
        beats++;
        return FakeResponse.json(
          200,
          callBody(callJson(status: beatStatus, billing: beat(beats))),
        );
      });
      await h.placeCall(tester, type: CallType.audio);
      await tester.pump(const Duration(seconds: 2));
      expect(h.phase, CallPhase.ongoing);
      return (h, () => beats);
    }

    void tokenReplies(CallHarness h, bool Function() ok) {
      h.api.on(
        'POST',
        '/calls/5/token',
        (_) => ok()
            ? FakeResponse.json(200, {
                'data': {'rtc': rtcJson('tok2')},
              })
            : FakeResponse.json(503, {'message': 'nope'}),
      );
    }

    CallHarness callee(int expiresIn) {
      final h = CallHarness(role: 'girl', now: () => t0);
      h.api
        ..reply(
          'POST',
          '/calls/5/accept',
          200,
          session(
            callJson(status: 'ongoing', direction: 'incoming'),
            expiresIn,
          ),
        )
        ..reply(
          'POST',
          '/calls/5/heartbeat',
          200,
          callBody(callJson(status: 'ongoing', direction: 'incoming')),
        );
      tokenReplies(h, () => true);
      return h;
    }

    /// Like `acceptCall`, but keeps the accept answer set up by [callee].
    Future<void> acceptAsCallee(WidgetTester tester, CallHarness h) async {
      h.bloc.add(
        IncomingCallAcceptRequested(
          callRecord(callJson(direction: 'incoming', type: 'video')),
        ),
      );
      await tester.pump(tick);
    }

    testWidgets('funded_until moving past the token end renews once', (
      tester,
    ) async {
      final (h, beats) = await outgoing(tester, beat: (_) => funded(120));
      tokenReplies(h, () => true);
      expect(h.api.sent('POST', '/calls/5/token'), isEmpty);
      await tester.pump(const Duration(seconds: 16));
      expect(beats(), 1);
      expect(h.api.sent('POST', '/calls/5/token'), hasLength(1));
      expect(h.rtc.renewedTokens, ['tok2']);

      // The same horizon again: nothing more, however many heartbeats.
      await tester.pump(const Duration(seconds: 50));
      expect(beats(), greaterThan(2));
      expect(h.api.sent('POST', '/calls/5/token'), hasLength(1));
      expect(h.phase, CallPhase.ongoing);
      await h.close(tester);
    });

    testWidgets('an unchanged funded_until renews nothing', (tester) async {
      final (h, beats) = await outgoing(tester, beat: (_) => funded(60));
      tokenReplies(h, () => true);
      await tester.pump(const Duration(seconds: 50));
      expect(beats(), greaterThan(2));
      expect(h.api.sent('POST', '/calls/5/token'), isEmpty);
      expect(h.rtc.renewedTokens, isEmpty);
      await h.close(tester);
    });

    testWidgets('a callee close to the end of her token renews', (
      tester,
    ) async {
      final h = callee(20);
      await acceptAsCallee(tester, h);
      expect(h.api.sent('POST', '/calls/5/token'), isEmpty);
      await tester.pump(const Duration(seconds: 16));
      expect(h.api.sent('POST', '/calls/5/token'), hasLength(1));
      expect(h.rtc.renewedTokens, ['tok2']);
      // The new token is far away: no more renewals.
      await tester.pump(const Duration(seconds: 60));
      expect(h.api.sent('POST', '/calls/5/token'), hasLength(1));
      await h.close(tester);
    });

    testWidgets('a callee with a distant token never renews', (tester) async {
      final h = callee(600);
      await acceptAsCallee(tester, h);
      await tester.pump(const Duration(seconds: 60));
      expect(h.api.sent('POST', '/calls/5/token'), isEmpty);
      await h.close(tester);
    });

    testWidgets('no renewal once the call has ended', (tester) async {
      final (h, _) = await outgoing(
        tester,
        beat: (_) => funded(120),
        beatStatus: 'ended',
      );
      tokenReplies(h, () => true);
      await tester.pump(const Duration(seconds: 16));
      expect(h.phase, CallPhase.ended);
      await tester.pump(const Duration(seconds: 60));
      expect(h.api.sent('POST', '/calls/5/token'), isEmpty);
      expect(h.rtc.renewedTokens, isEmpty);
      await h.close(tester);
    });

    testWidgets('a failing funded renewal keeps the backoff and is tried '
        'again on a later heartbeat', (tester) async {
      final (h, _) = await outgoing(tester, beat: (_) => funded(120));
      var ok = false;
      tokenReplies(h, () => ok);
      await tester.pump(const Duration(seconds: 16));
      expect(h.api.sent('POST', '/calls/5/token'), hasLength(1));
      await tester.pump(const Duration(seconds: 2));
      expect(h.api.sent('POST', '/calls/5/token'), hasLength(2));
      await tester.pump(const Duration(seconds: 5));
      expect(h.api.sent('POST', '/calls/5/token'), hasLength(3));
      await tester.pump(const Duration(seconds: 10));
      expect(h.api.sent('POST', '/calls/5/token'), hasLength(4));
      expect(h.rtc.renewedTokens, isEmpty);
      expect(h.phase, CallPhase.ongoing);

      // The service is back: the next heartbeat starts a fresh chain.
      ok = true;
      await tester.pump(const Duration(seconds: 16));
      expect(h.rtc.renewedTokens, ['tok2']);
      expect(h.api.sent('POST', '/calls/5/token'), hasLength(5));
      await tester.pump(const Duration(seconds: 60));
      expect(h.api.sent('POST', '/calls/5/token'), hasLength(5));
      await h.close(tester);
    });
  });

  group('exhausted paid time (F5)', () {
    /// An outgoing audio call answered on the first ring poll (t = 2 s) whose
    /// funded horizon is [first]; heartbeat number n answers with `beat(n)`.
    Future<(CallHarness, int Function())> outgoing(
      WidgetTester tester, {
      required Map<String, Object?> first,
      required Map<String, Object?> Function(int n) beat,
    }) async {
      final h = CallHarness();
      h.api
        ..reply(
          'POST',
          '/calls',
          201,
          sessionBody(callJson(billing: billing(60))),
        )
        ..reply(
          'GET',
          '/calls/5',
          200,
          callBody(callJson(status: 'ongoing', billing: first)),
        );
      var beats = 0;
      h.api.on('POST', '/calls/5/heartbeat', (_) {
        beats++;
        return FakeResponse.json(
          200,
          callBody(callJson(status: 'ongoing', billing: beat(beats))),
        );
      });
      await h.placeCall(tester, type: CallType.audio);
      await tester.pump(const Duration(seconds: 2));
      expect(h.phase, CallPhase.ongoing);
      return (h, () => beats);
    }

    testWidgets('a well-funded call does not heartbeat at a minute boundary', (
      tester,
    ) async {
      final (h, beats) = await outgoing(
        tester,
        first: billing(3),
        beat: (_) => billing(3),
      );
      await tester.pump(const Duration(seconds: 3));
      expect(h.live.secondsRemaining, 0);
      expect(beats(), 0, reason: 'plenty of coins: no extra heartbeat');
      await tester.pump(const Duration(seconds: 8));
      expect(beats(), 0);
      await h.close(tester);
    });

    testWidgets('a low balance asks the server exactly at zero, then at most '
        'once a second', (tester) async {
      final (h, beats) = await outgoing(
        tester,
        first: billing(3, low: true),
        beat: (_) => billing(0, low: true),
      );
      await tester.pump(const Duration(milliseconds: 2900));
      expect(beats(), 0, reason: 'still funded');
      await tester.pump(const Duration(milliseconds: 150));
      expect(beats(), 1, reason: 'hit zero: ask the server now');

      await tester.pump(const Duration(milliseconds: 500));
      expect(beats(), 1, reason: 'within 1 s of the last one');
      await tester.pump(const Duration(milliseconds: 600));
      expect(beats(), 2, reason: 'a second later and still unfunded');
      await tester.pump(const Duration(seconds: 5));
      expect(beats(), lessThanOrEqualTo(8), reason: 'never a burst');
      await h.close(tester);
    });

    testWidgets('the server ending it for coins closes the call at once', (
      tester,
    ) async {
      final h = CallHarness();
      h.api
        ..reply(
          'POST',
          '/calls',
          201,
          sessionBody(callJson(billing: billing(60))),
        )
        ..reply(
          'GET',
          '/calls/5',
          200,
          callBody(callJson(status: 'ongoing', billing: billing(2, low: true))),
        )
        ..reply(
          'POST',
          '/calls/5/heartbeat',
          200,
          callBody(
            callJson(status: 'ended', endReason: 'insufficient_balance'),
          ),
        );
      await h.placeCall(tester, type: CallType.audio);
      await tester.pump(const Duration(seconds: 2));
      expect(h.phase, CallPhase.ongoing);
      await tester.pump(const Duration(milliseconds: 2100));
      expect(h.phase, CallPhase.ended);
      expect(endMessageOf(h.state), contains('coin balance ran out'));
      await h.close(tester);
    });

    testWidgets('hanging up before the horizon cancels the exhaustion timer', (
      tester,
    ) async {
      final (h, beats) = await outgoing(
        tester,
        first: billing(5, low: true),
        beat: (_) => billing(0, low: true),
      );
      h.api.reply(
        'POST',
        '/calls/5/end',
        200,
        callBody(callJson(status: 'ended', endReason: 'hangup')),
      );
      await tester.pump(const Duration(seconds: 2));
      await _hangUp(tester, h);
      expect(h.phase, CallPhase.ended);
      await tester.pump(const Duration(seconds: 30));
      expect(beats(), 0, reason: 'no heartbeat once the call is over');
      await h.close(tester);
    });

    testWidgets("a new call is not touched by the previous call's timer", (
      tester,
    ) async {
      final (h, beats) = await outgoing(
        tester,
        first: billing(5, low: true),
        beat: (_) => billing(0, low: true),
      );
      h.api.reply(
        'POST',
        '/calls/5/end',
        200,
        callBody(callJson(status: 'ended', endReason: 'hangup')),
      );
      await _hangUp(tester, h);
      h.bloc.add(const ActiveCallReset());
      await tester.pump(tick);
      h.api
        ..reply(
          'POST',
          '/calls',
          201,
          sessionBody(callJson(id: 6, type: 'audio')),
        )
        ..reply('GET', '/calls/6', 200, callBody(callJson(id: 6)));
      await h.placeCall(tester, type: CallType.audio);
      expect(h.live.call?.id, 6);
      await tester.pump(const Duration(seconds: 10));
      expect(beats(), 0, reason: 'the old horizon timer must not fire');
      expect(h.live.call?.id, 6);
      expect(h.phase, isNot(CallPhase.ended));
      await h.close(tester);
    });

    testWidgets('a top-up seen by the horizon heartbeat keeps the call going '
        'and stops further early checks', (tester) async {
      final (h, beats) = await outgoing(
        tester,
        first: billing(2, low: true),
        beat: (_) => billing(60),
      );
      await tester.pump(const Duration(milliseconds: 2100));
      expect(beats(), 1);
      expect(h.live.lowBalance, isFalse);
      await tester.pump(const Duration(seconds: 10));
      expect(beats(), 1, reason: 'funded again: no early checks');
      expect(h.phase, CallPhase.ongoing);
      await h.close(tester);
    });

    testWidgets('a callee never fires it', (tester) async {
      final h = CallHarness(role: 'girl');
      var beats = 0;
      h.api.on('POST', '/calls/5/heartbeat', (_) {
        beats++;
        return FakeResponse.json(
          200,
          callBody(
            callJson(
              status: 'ongoing',
              direction: 'incoming',
              billing: billing(0, low: true),
            ),
          ),
        );
      });
      await h.acceptCall(tester);
      await tester.pump(const Duration(seconds: 14));
      expect(beats, 0);
      await h.close(tester);
    });
  });

  group('time warnings and talk-time exhaustion', () {
    /// An answered outgoing audio call (t = 2 s). Both the ring poll and every
    /// heartbeat report `talk()` as the server's current view.
    Future<(CallHarness, int Function())> answered(
      WidgetTester tester, {
      required int? Function() talk,
      bool billable = true,
      int seconds = 60,
      bool low = false,
    }) async {
      final h = CallHarness();
      Map<String, Object?> body() => callBody(
        callJson(
          status: 'ongoing',
          billable: billable,
          billing: billing(seconds, low: low, talk: talk()),
        ),
      );
      h.api
        ..reply(
          'POST',
          '/calls',
          201,
          sessionBody(callJson(billing: billing(60))),
        )
        ..on('GET', '/calls/5', (_) => FakeResponse.json(200, body()));
      var beats = 0;
      h.api.on('POST', '/calls/5/heartbeat', (_) {
        beats++;
        return FakeResponse.json(200, body());
      });
      await h.placeCall(tester, type: CallType.audio);
      await tester.pump(const Duration(seconds: 2));
      expect(h.phase, CallPhase.ongoing);
      return (h, () => beats);
    }

    testWidgets('alerts fire once at 2 min, 1 min and 30 s', (tester) async {
      var talk = 123;
      final (h, _) = await answered(tester, talk: () => talk);
      expect(h.live.timeWarning, CallTimeWarning.none);
      expect(h.live.timeWarningAlert, 0);

      await tester.pump(const Duration(seconds: 2));
      expect(h.live.talkSecondsRemaining, 121);
      expect(h.live.timeWarning, CallTimeWarning.none);
      await tester.pump(const Duration(seconds: 1));
      expect(h.live.talkSecondsRemaining, 120);
      expect(h.live.timeWarning, CallTimeWarning.twoMinutes);
      expect(h.live.timeWarningAlert, 1);

      // A rebuild from a heartbeat inside the same stage does not re-alert.
      talk = 100;
      h.bloc.add(const ActiveCallBalanceRefreshRequested());
      await tester.pump(const Duration(milliseconds: 50));
      expect(h.live.talkSecondsRemaining, 100);
      expect(h.live.timeWarningAlert, 1);

      talk = 61;
      await tester.pump(const Duration(seconds: 1));
      h.bloc.add(const ActiveCallBalanceRefreshRequested());
      await tester.pump(const Duration(milliseconds: 50));
      expect(h.live.timeWarning, CallTimeWarning.twoMinutes);
      expect(h.live.timeWarningAlert, 1);
      await tester.pump(const Duration(seconds: 1));
      expect(h.live.talkSecondsRemaining, 60);
      expect(h.live.timeWarning, CallTimeWarning.oneMinute);
      expect(h.live.timeWarningAlert, 2);

      talk = 31;
      await tester.pump(const Duration(seconds: 1));
      h.bloc.add(const ActiveCallBalanceRefreshRequested());
      await tester.pump(const Duration(milliseconds: 50));
      expect(h.live.timeWarningAlert, 2);
      await tester.pump(const Duration(seconds: 1));
      expect(h.live.talkSecondsRemaining, 30);
      expect(h.live.timeWarning, CallTimeWarning.thirtySeconds);
      expect(h.live.timeWarningAlert, 3);
      await tester.pump(const Duration(seconds: 3));
      expect(h.live.timeWarningAlert, 3, reason: 'one alert per stage');
      await h.close(tester);
    });

    testWidgets('starting at 50 s gives one 1-minute alert, not two', (
      tester,
    ) async {
      final (h, _) = await answered(tester, talk: () => 50);
      expect(h.live.timeWarning, CallTimeWarning.oneMinute);
      expect(h.live.timeWarningAlert, 1);
      await tester.pump(const Duration(seconds: 5));
      expect(h.live.timeWarningAlert, 1);
      await h.close(tester);
    });

    testWidgets('a top-up clears the warning and dropping again re-alerts', (
      tester,
    ) async {
      var talk = 25;
      final (h, _) = await answered(tester, talk: () => talk);
      expect(h.live.timeWarning, CallTimeWarning.thirtySeconds);
      expect(h.live.timeWarningAlert, 1);

      talk = 300;
      h.bloc.add(const ActiveCallBalanceRefreshRequested());
      await tester.pump(const Duration(milliseconds: 50));
      expect(h.live.timeWarning, CallTimeWarning.none);
      expect(h.live.timeWarningAlert, 1, reason: 'a top-up is silent');

      talk = 121;
      await tester.pump(const Duration(seconds: 1));
      h.bloc.add(const ActiveCallBalanceRefreshRequested());
      await tester.pump(const Duration(milliseconds: 50));
      expect(h.live.timeWarning, CallTimeWarning.none);
      await tester.pump(const Duration(seconds: 1));
      expect(h.live.talkSecondsRemaining, 120);
      expect(h.live.timeWarning, CallTimeWarning.twoMinutes);
      expect(h.live.timeWarningAlert, 2);
      await h.close(tester);
    });

    testWidgets('talk time 0 asks the server within a second and an '
        'insufficient_balance end closes the call', (tester) async {
      final h = CallHarness();
      h.api
        ..reply(
          'POST',
          '/calls',
          201,
          sessionBody(callJson(billing: billing(60))),
        )
        ..reply(
          'GET',
          '/calls/5',
          200,
          callBody(callJson(status: 'ongoing', billing: billing(40, talk: 2))),
        )
        ..reply(
          'POST',
          '/calls/5/heartbeat',
          200,
          callBody(
            callJson(status: 'ended', endReason: 'insufficient_balance'),
          ),
        );
      await h.placeCall(tester, type: CallType.audio);
      await tester.pump(const Duration(seconds: 2));
      expect(h.phase, CallPhase.ongoing);
      await tester.pump(const Duration(milliseconds: 1900));
      expect(h.phase, CallPhase.ongoing, reason: 'still 1 s of talk time');
      await tester.pump(const Duration(milliseconds: 250));
      expect(h.phase, CallPhase.ended);
      expect(endMessageOf(h.state), contains('coin balance ran out'));
      await h.close(tester);
    });

    testWidgets('talk time 0 ends the call and leaves the media engine even '
        'with no live screen watching (wallet on top)', (tester) async {
      final h = CallHarness();
      h.api
        ..reply(
          'POST',
          '/calls',
          201,
          sessionBody(callJson(billing: billing(60))),
        )
        ..reply(
          'GET',
          '/calls/5',
          200,
          callBody(callJson(status: 'ongoing', billing: billing(40, talk: 1))),
        )
        ..reply(
          'POST',
          '/calls/5/heartbeat',
          200,
          callBody(
            callJson(status: 'ended', endReason: 'insufficient_balance'),
          ),
        );
      await h.placeCall(tester, type: CallType.audio);
      await tester.pump(const Duration(seconds: 2));
      expect(h.phase, CallPhase.ongoing);
      expect(h.rtc.joined, isTrue);
      expect(h.rtc.left, isFalse);
      await tester.pump(const Duration(milliseconds: 1500));
      expect(h.phase, CallPhase.ended);
      expect(h.rtc.left, isTrue, reason: 'engine must be left on server end');
      await h.close(tester);
    });

    testWidgets('paused spending (talk 0, low balance off) still beats, at '
        'most once a second', (tester) async {
      final (h, beats) = await answered(tester, talk: () => 0);
      await tester.pump(const Duration(milliseconds: 1100));
      expect(beats(), greaterThanOrEqualTo(1));
      final first = beats();
      await tester.pump(const Duration(milliseconds: 500));
      expect(beats(), first, reason: 'within 1 s of the last one');
      await tester.pump(const Duration(seconds: 5));
      expect(beats(), lessThanOrEqualTo(first + 6), reason: 'never a burst');
      await h.close(tester);
    });

    testWidgets('a well-funded minute boundary sends no extra beat with talk '
        'time reported', (tester) async {
      final (h, beats) = await answered(tester, talk: () => 500);
      await tester.pump(const Duration(seconds: 10));
      expect(beats(), 0);
      expect(h.live.timeWarning, CallTimeWarning.none);
      await h.close(tester);
    });

    testWidgets('heartbeat jitter around a threshold alerts only once', (
      tester,
    ) async {
      var talk = 62;
      final (h, _) = await answered(tester, talk: () => talk);
      expect(h.live.timeWarningAlert, 1, reason: 'two-minute stage');
      await tester.pump(const Duration(seconds: 2));
      expect(h.live.talkSecondsRemaining, 60);
      expect(h.live.timeWarning, CallTimeWarning.oneMinute);
      expect(h.live.timeWarningAlert, 2);

      talk = 61;
      h.bloc.add(const ActiveCallBalanceRefreshRequested());
      await tester.pump(const Duration(milliseconds: 50));
      expect(h.live.talkSecondsRemaining, 61);
      await tester.pump(const Duration(seconds: 1));
      expect(h.live.talkSecondsRemaining, 60);
      expect(h.live.timeWarningAlert, 2, reason: 'same alert, not twice');
      await h.close(tester);
    });

    testWidgets('a refresh inside the cooldown is deferred, not dropped', (
      tester,
    ) async {
      final (h, beats) = await answered(tester, talk: () => 500);
      h.bloc.add(const ActiveCallBalanceRefreshRequested());
      await tester.pump(const Duration(milliseconds: 300));
      expect(beats(), 1);
      h.bloc.add(const ActiveCallBalanceRefreshRequested());
      await tester.pump(const Duration(milliseconds: 300));
      expect(beats(), 1, reason: 'cooldown still running');
      await tester.pump(const Duration(milliseconds: 900));
      expect(beats(), 2, reason: 'sent once the cooldown ended');
      await tester.pump(const Duration(seconds: 3));
      expect(beats(), 2);
      await h.close(tester);
    });

    testWidgets('a low balance at the paid-minute boundary beats even when '
        'stale talk time is still positive', (tester) async {
      final (h, beats) = await answered(
        tester,
        talk: () => 500,
        seconds: 3,
        low: true,
      );
      await tester.pump(const Duration(milliseconds: 2800));
      expect(beats(), 0);
      await tester.pump(const Duration(milliseconds: 400));
      expect(beats(), 1, reason: 'seconds_remaining hit 0 with low balance');
      await h.close(tester);
    });

    testWidgets('a callee never gets a warning', (tester) async {
      final h = CallHarness(role: 'girl');
      h.api.on(
        'POST',
        '/calls/5/heartbeat',
        (_) => FakeResponse.json(
          200,
          callBody(
            callJson(
              status: 'ongoing',
              direction: 'incoming',
              billing: billing(60, talk: 20),
            ),
          ),
        ),
      );
      await h.acceptCall(tester);
      await tester.pump(const Duration(seconds: 16));
      expect(h.live.timeWarning, CallTimeWarning.none);
      expect(h.live.talkSecondsRemaining, isNull);
      await h.close(tester);
    });

    testWidgets('a non-billable call never gets a warning', (tester) async {
      final (h, _) = await answered(tester, talk: () => 20, billable: false);
      expect(h.live.timeWarning, CallTimeWarning.none);
      expect(h.live.timeWarningAlert, 0);
      await h.close(tester);
    });

    testWidgets('a refresh request sends one heartbeat', (tester) async {
      final (h, beats) = await answered(tester, talk: () => 500);
      expect(beats(), 0);
      h.bloc
        ..add(const ActiveCallBalanceRefreshRequested())
        ..add(const ActiveCallBalanceRefreshRequested());
      await tester.pump(const Duration(milliseconds: 50));
      expect(beats(), 1, reason: 'the cooldown absorbs the second request');
      await h.close(tester);
    });

    testWidgets('a refresh request on a callee sends nothing', (tester) async {
      final h = CallHarness(role: 'girl');
      var beats = 0;
      h.api.on('POST', '/calls/5/heartbeat', (_) {
        beats++;
        return FakeResponse.json(
          200,
          callBody(callJson(status: 'ongoing', direction: 'incoming')),
        );
      });
      await h.acceptCall(tester);
      h.bloc.add(const ActiveCallBalanceRefreshRequested());
      await tester.pump(const Duration(milliseconds: 50));
      expect(beats, 0);
      await h.close(tester);
    });
  });

  testWidgets('speaker starts on for video, off for audio, and toggles', (
    tester,
  ) async {
    final video = CallHarness(role: 'girl');
    video.api.reply(
      'POST',
      '/calls/5/heartbeat',
      200,
      callBody(callJson(status: 'ongoing')),
    );
    await video.acceptCall(tester);
    expect(video.live.speakerOn, isTrue);
    video.bloc.add(const ActiveCallSpeakerToggled());
    await tester.pump(tick);
    expect(video.live.speakerOn, isFalse);
    expect(video.rtc.speakerOn, isFalse);
    video.bloc.add(const ActiveCallSpeakerToggled());
    await tester.pump(tick);
    expect(video.live.speakerOn, isTrue);
    expect(video.rtc.speakerOn, isTrue);
    await video.close(tester);

    final audio = CallHarness(role: 'girl');
    audio.api.reply(
      'POST',
      '/calls/5/heartbeat',
      200,
      callBody(callJson(status: 'ongoing', type: 'audio')),
    );
    await audio.acceptCall(tester, type: 'audio');
    expect(audio.live.speakerOn, isFalse);
    audio.bloc.add(const ActiveCallSpeakerToggled());
    await tester.pump(tick);
    expect(audio.rtc.speakerOn, isTrue);
    await audio.close(tester);
  });

  group('background service (F7)', () {
    testWidgets('starts when the join begins and stops when the call ends', (
      tester,
    ) async {
      final h = CallHarness();
      h.api
        ..reply('POST', '/calls', 201, sessionBody(callJson(type: 'audio')))
        ..reply('GET', '/calls/5', 200, callBody(callJson()))
        ..reply(
          'POST',
          '/calls/5/cancel',
          200,
          callBody(callJson(status: 'cancelled')),
        );
      await h.placeCall(tester, type: CallType.audio);
      expect(h.background.starts, [false], reason: 'caller, audio, ringing');
      expect(h.background.stops, 0);
      await _hangUp(tester, h);
      expect(h.background.stops, 1);
      await h.close(tester);
    });

    testWidgets('callee video call starts with the camera and stops on a '
        'server-ended call', (tester) async {
      final h = CallHarness(role: 'girl');
      h.api.reply(
        'POST',
        '/calls/5/heartbeat',
        200,
        callBody(callJson(status: 'ended', endReason: 'timeout')),
      );
      await h.acceptCall(tester);
      expect(h.background.starts, [true]);
      await tester.pump(const Duration(seconds: 15));
      expect(h.phase, CallPhase.ended);
      expect(h.background.stops, 1);
      await h.close(tester);
      expect(h.background.stops, 1, reason: 'not stopped twice');
    });

    testWidgets('disposing the controller stops it', (tester) async {
      final h = CallHarness(role: 'girl');
      h.api.reply(
        'POST',
        '/calls/5/heartbeat',
        200,
        callBody(callJson(status: 'ongoing')),
      );
      await h.acceptCall(tester);
      await h.close(tester);
      await tester.pump(tick);
      expect(h.background.stops, 1);
    });

    testWidgets('a refused service never breaks the call', (tester) async {
      final h = CallHarness(
        role: 'girl',
        backgroundService: ThrowingBackgroundService(),
      );
      h.api.reply(
        'POST',
        '/calls/5/end',
        200,
        callBody(callJson(status: 'ended')),
      );
      await h.acceptCall(tester);
      expect(h.phase, CallPhase.ongoing, reason: 'the call continues');
      expect(h.rtc.joined, isTrue);
      await _hangUp(tester, h);
      expect(h.phase, CallPhase.ended);
      await h.close(tester);
    });
  });

  testWidgets('mute, camera and flip drive the engine', (tester) async {
    final h = CallHarness(role: 'girl');
    h.api.reply(
      'POST',
      '/calls/5/heartbeat',
      200,
      callBody(callJson(status: 'ongoing')),
    );
    await h.acceptCall(tester);
    h.bloc.add(const ActiveCallMuteToggled());
    await tester.pump(tick);
    expect(h.live.muted, isTrue);
    expect(h.rtc.muted, isTrue);
    h.bloc.add(const ActiveCallMuteToggled());
    await tester.pump(tick);
    expect(h.rtc.muted, isFalse);
    h.bloc.add(const ActiveCallCameraSwitched());
    await tester.pump(tick);
    expect(h.rtc.switches, 1);
    h.bloc.add(const ActiveCallCameraToggled());
    await tester.pump(tick);
    expect(h.live.cameraOff, isTrue);
    expect(h.rtc.cameraOff, isTrue);
    await h.close(tester);
  });

  testWidgets('disposing the controller releases the engine', (tester) async {
    final h = CallHarness(role: 'girl');
    h.api.reply(
      'POST',
      '/calls/5/heartbeat',
      200,
      callBody(callJson(status: 'ongoing')),
    );
    await h.acceptCall(tester);
    await h.close(tester);
    await tester.pump(tick);
    expect(h.rtc.released, isTrue);
  });

  group('incoming calls', () {
    testWidgets('girl accounts poll every 3 seconds and can accept', (
      tester,
    ) async {
      final h = CallHarness(role: 'girl')..coordinate();
      var polls = 0;
      h.api.on('GET', '/calls/incoming', (_) {
        polls++;
        return FakeResponse.json(200, {
          'data': callJson(direction: 'incoming'),
        });
      });
      h.incoming.add(const IncomingCallSessionStarted(canReceive: true));
      await tester.pump(tick);
      expect(polls, 1);
      final ringing = h.incoming.state as IncomingCallRinging;
      expect(ringing.call.peer.name, 'Ananya');

      await tester.pump(const Duration(seconds: 3));
      expect(polls, 2);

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
          callBody(callJson(status: 'ongoing')),
        );
      // What the ring screen's Accept does.
      h.incoming.add(IncomingCallAnswered(ringing.call.id));
      h.bloc.add(IncomingCallAcceptRequested(ringing.call));
      await tester.pump(tick);
      expect(h.incoming.state, const IncomingCallIdle());
      expect(h.phase, CallPhase.ongoing);
      expect(h.permissions.requested, [true]);

      // No more polling while a call is live.
      final before = polls;
      await tester.pump(const Duration(seconds: 9));
      expect(polls, before);
      await h.close(tester);
    });

    testWidgets('an accept whose reply failed with a 500 is retried once and '
        'reaches the ongoing call', (tester) async {
      final h = CallHarness(role: 'girl');
      var accepts = 0;
      h.api
        ..on('POST', '/calls/5/accept', (_) {
          accepts++;
          return accepts == 1
              ? const FakeResponse(500)
              : FakeResponse.json(
                  200,
                  sessionBody(
                    callJson(status: 'ongoing', direction: 'incoming'),
                  ),
                );
        })
        ..reply(
          'POST',
          '/calls/5/heartbeat',
          200,
          callBody(callJson(status: 'ongoing')),
        );
      h.bloc.add(
        IncomingCallAcceptRequested(
          callRecord(callJson(direction: 'incoming', type: 'video')),
        ),
      );
      await tester.pump(tick);
      await tester.pump(const Duration(seconds: 1));
      expect(accepts, 2);
      expect(h.phase, CallPhase.ongoing);
      await h.close(tester);
    });

    testWidgets('a rejected accept (409) is not retried', (tester) async {
      final h = CallHarness(role: 'girl');
      h.api.reply('POST', '/calls/5/accept', 409, {'message': 'expired'});
      h.bloc.add(
        IncomingCallAcceptRequested(
          callRecord(callJson(direction: 'incoming', type: 'video')),
        ),
      );
      await tester.pump(tick);
      await tester.pump(const Duration(seconds: 1));
      expect(h.api.sent('POST', '/calls/5/accept'), hasLength(1));
      expect(h.state, isA<ActiveCallStartFailed>());
      await h.close(tester);
    });

    testWidgets('declining rejects on the server and does not resurface', (
      tester,
    ) async {
      final h = CallHarness(role: 'girl');
      h.api
        ..reply('GET', '/calls/incoming', 200, {
          'data': callJson(direction: 'incoming'),
        })
        ..reply(
          'POST',
          '/calls/5/reject',
          200,
          callBody(callJson(status: 'rejected')),
        );
      h.incoming.add(const IncomingCallSessionStarted(canReceive: true));
      await tester.pump(tick);
      expect(h.incoming.state, isA<IncomingCallRinging>());
      h.incoming.add(const IncomingCallDeclined());
      await tester.pump(tick);
      expect(h.api.sent('POST', '/calls/5/reject'), hasLength(1));
      expect(h.incoming.state, const IncomingCallIdle());
      await tester.pump(const Duration(seconds: 3));
      expect(h.incoming.state, const IncomingCallIdle());
      await h.close(tester);
    });

    testWidgets(
      'polling pauses in the background and resumes in the foreground',
      (tester) async {
        final h = CallHarness(role: 'girl');
        var polls = 0;
        h.api.on('GET', '/calls/incoming', (_) {
          polls++;
          return FakeResponse.json(200, {'data': null});
        });
        h.incoming.add(const IncomingCallSessionStarted(canReceive: true));
        await tester.pump(tick);
        expect(polls, 1);
        h.incoming.add(const IncomingCallForegroundChanged(false));
        await tester.pump(const Duration(seconds: 12));
        expect(polls, 1, reason: 'no polling while backgrounded');
        h.incoming.add(const IncomingCallForegroundChanged(true));
        await tester.pump(tick);
        await tester.pump(const Duration(seconds: 3));
        expect(polls, greaterThanOrEqualTo(3));
        await h.close(tester);
      },
    );

    testWidgets('boy accounts never poll for incoming calls', (tester) async {
      final h = CallHarness();
      h.api.reply('GET', '/calls/incoming', 200, {'data': null});
      // The module lets only active girl accounts receive calls.
      h.incoming.add(const IncomingCallSessionStarted(canReceive: false));
      await tester.pump(const Duration(seconds: 9));
      expect(h.api.sent('GET', '/calls/incoming'), isEmpty);
      await h.close(tester);
    });
  });

  group('ringback tone (caller)', () {
    Future<CallHarness> ringing(
      WidgetTester tester, {
      CallType type = CallType.audio,
      Map<String, Object?>? pollAnswer,
    }) async {
      final h = CallHarness();
      h.api
        ..reply('POST', '/calls', 201, sessionBody(callJson(type: type.name)))
        ..reply(
          'POST',
          '/calls/5/end',
          200,
          callBody(callJson(status: 'cancelled')),
        );
      var polls = 0;
      h.api.on('GET', '/calls/5', (_) {
        polls++;
        return FakeResponse.json(
          200,
          callBody(
            pollAnswer == null || polls < 2
                ? callJson(type: type.name)
                : pollAnswer,
          ),
        );
      });
      await h.placeCall(tester, type: type);
      return h;
    }

    testWidgets('starts once while the outgoing call rings', (tester) async {
      final h = await ringing(tester, type: CallType.video);
      expect(h.phase, CallPhase.ringing);
      expect(h.ringback.starts, [true], reason: 'video call, loudspeaker');
      expect(h.ringback.playing, isTrue);
      await tester.pump(const Duration(seconds: 4));
      expect(h.ringback.starts, hasLength(1), reason: 'polls never restart it');
      await h.close(tester);
    });

    testWidgets('an audio call starts it for the earpiece', (tester) async {
      final h = await ringing(tester);
      expect(h.ringback.starts, [false]);
      await h.close(tester);
    });

    testWidgets('toggling the speaker while it rings replays the tone', (
      tester,
    ) async {
      final h = await ringing(tester);
      expect(h.ringback.starts, [false]);
      h.bloc.add(const ActiveCallSpeakerToggled());
      await tester.pump(tick);
      expect(h.ringback.restarts, [true]);
      h.bloc.add(const ActiveCallSpeakerToggled());
      await tester.pump(tick);
      expect(h.ringback.restarts, [true, false]);
      expect(h.ringback.starts, hasLength(1));
      expect(h.ringback.playing, isTrue);
      await h.close(tester);
    });

    testWidgets('toggling the speaker after the answer never plays it', (
      tester,
    ) async {
      final h = await ringing(
        tester,
        pollAnswer: callJson(status: 'ongoing', type: 'audio'),
      );
      await tester.pump(const Duration(seconds: 6));
      expect(h.phase, CallPhase.ongoing);
      expect(h.ringback.playing, isFalse);
      h.bloc.add(const ActiveCallSpeakerToggled());
      await tester.pump(tick);
      expect(h.ringback.restarts, isEmpty);
      expect(h.ringback.starts, hasLength(1));
      expect(h.ringback.playing, isFalse);
      await h.close(tester);
    });

    testWidgets('stops as soon as the callee joins the channel', (
      tester,
    ) async {
      final h = await ringing(tester);
      expect(h.phase, CallPhase.ringing);
      expect(h.ringback.playing, isTrue);
      h.rtc.emit(const RtcRemoteJoined(77));
      await tester.pump(tick);
      expect(h.ringback.playing, isFalse);
      expect(h.ringback.stops, 1);
      await h.close(tester);
    });

    testWidgets('stops when the callee answers', (tester) async {
      final h = await ringing(
        tester,
        pollAnswer: callJson(status: 'ongoing', type: 'audio'),
      );
      expect(h.ringback.playing, isTrue);
      await tester.pump(const Duration(seconds: 6));
      expect(h.phase, CallPhase.ongoing);
      expect(h.ringback.playing, isFalse);
      expect(h.ringback.stops, 1);
      expect(h.ringback.starts, hasLength(1));
      await h.close(tester);
    });

    testWidgets('stops when the callee declines', (tester) async {
      final h = await ringing(
        tester,
        pollAnswer: callJson(
          status: 'rejected',
          endReason: 'rejected',
          type: 'audio',
        ),
      );
      await tester.pump(const Duration(seconds: 6));
      expect(h.phase, CallPhase.ended);
      expect(h.ringback.playing, isFalse);
      expect(h.ringback.stops, 1);
      await h.close(tester);
    });

    testWidgets('stops when the ring times out', (tester) async {
      final h = await ringing(
        tester,
        pollAnswer: callJson(
          status: 'missed',
          endReason: 'timeout',
          type: 'audio',
        ),
      );
      await tester.pump(const Duration(seconds: 6));
      expect(h.phase, CallPhase.ended);
      expect(h.ringback.playing, isFalse);
      expect(h.ringback.stops, 1);
      await h.close(tester);
    });

    testWidgets('stops when the caller cancels', (tester) async {
      final h = await ringing(tester);
      expect(h.ringback.playing, isTrue);
      await _hangUp(tester, h);
      expect(h.phase, CallPhase.ended);
      expect(h.ringback.playing, isFalse);
      expect(h.ringback.stops, 1);
      await h.close(tester);
    });

    testWidgets('stops when the link fails while ringing', (tester) async {
      final h = await ringing(tester);
      h.rtc.emit(const RtcLinkChanged(RtcLinkState.failed));
      await tester.pump(tick);
      expect(h.phase, CallPhase.ended);
      expect(h.ringback.playing, isFalse);
      await h.close(tester);
    });

    testWidgets('stops when the bloc is closed mid-ring', (tester) async {
      final h = await ringing(tester);
      expect(h.ringback.playing, isTrue);
      await h.close(tester);
      expect(h.ringback.playing, isFalse);
      expect(h.ringback.stops, 1);
    });

    testWidgets('a call that fails to start never rings back', (tester) async {
      final h = CallHarness();
      h.api.reply('POST', '/calls', 409, {'message': 'busy'});
      await h.placeCall(tester);
      expect(h.ringback.starts, isEmpty);
      expect(h.ringback.stops, 0);
      await h.close(tester);
    });

    testWidgets('an incoming call answered here never rings back', (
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
      expect(h.ringback.starts, isEmpty);
      await _hangUp(tester, h);
      expect(h.ringback.stops, 0);
      await h.close(tester);
    });
  });

  group('call timer anchored to the server clock', () {
    // Server time (ms). Each harness reads it through its own wall clock
    // (device time, may be changed) and its own monotonic clock (arbitrary
    // base, never jumps).
    const answeredAt = 990300;
    var server = 0;
    var lag = 0;
    var wall = 0;
    // An older backend: whole-second answered_at, no millisecond fields.
    var legacy = false;

    /// Moves server time and the fake async clock together, in small steps
    /// so timers and requests see the right time.
    Future<void> advance(
      WidgetTester tester,
      int ms, {
      void Function()? each,
    }) async {
      for (var left = ms; left > 0; left -= 50) {
        final step = left < 50 ? left : 50;
        server += step;
        await tester.pump(Duration(milliseconds: step));
        each?.call();
      }
    }

    int expected() => (server - answeredAt) ~/ 1000;

    Map<String, Object?> json({
      required int stamp,
      String status = 'ongoing',
      String direction = 'incoming',
    }) => legacy
        ? {
            ...callJson(
              status: status,
              direction: direction,
              duration: status == 'ongoing' ? stamp ~/ 1000 - 990 : 0,
            ),
            'answered_at': status == 'ongoing'
                ? '1970-01-01T00:16:30+00:00'
                : null,
          }
        : callJson(
            status: status,
            direction: direction,
            answeredAtMs: status == 'ongoing' ? answeredAt : null,
            serverTimeMs: stamp,
          );

    CallHarness harness({
      String role = 'girl',
      int skew = 0,
      required int monoBase,
    }) => CallHarness(
      role: role,
      now: () => DateTime.fromMillisecondsSinceEpoch(server + skew + wall),
      monotonicMs: () => server - monoBase,
    );

    void heartbeats(CallHarness h, String direction) => h.api.on(
      'POST',
      '/calls/5/heartbeat',
      (_) => FakeResponse.json(
        200,
        callBody(json(stamp: server - lag, direction: direction)),
      ),
    );

    Future<CallHarness> callee(
      WidgetTester tester, {
      int skew = 0,
      int monoBase = 500000,
    }) async {
      final h = harness(skew: skew, monoBase: monoBase);
      h.api.on(
        'POST',
        '/calls/5/accept',
        (_) => FakeResponse.json(200, sessionBody(json(stamp: server))),
      );
      h.api.on(
        'GET',
        '/calls/5',
        (_) => FakeResponse.json(
          200,
          callBody(json(stamp: server - lag, direction: 'incoming')),
        ),
      );
      heartbeats(h, 'incoming');
      h.bloc.add(
        IncomingCallAcceptRequested(
          callRecord(callJson(direction: 'incoming', type: 'video')),
        ),
      );
      await tester.pump(tick);
      expect(h.phase, CallPhase.ongoing);
      return h;
    }

    Future<CallHarness> caller(
      WidgetTester tester, {
      int skew = 0,
      int monoBase = 70000,
    }) async {
      final h = harness(role: 'boy', skew: skew, monoBase: monoBase);
      h.api
        ..on(
          'POST',
          '/calls',
          (_) => FakeResponse.json(
            201,
            sessionBody(
              json(stamp: server, status: 'ringing', direction: 'outgoing'),
            ),
          ),
        )
        ..on(
          'GET',
          '/calls/5',
          (_) => FakeResponse.json(
            200,
            callBody(json(stamp: server, direction: 'outgoing')),
          ),
        );
      heartbeats(h, 'outgoing');
      await h.placeCall(tester, type: CallType.audio);
      expect(h.phase, CallPhase.ringing);
      return h;
    }

    setUp(() {
      server = answeredAt + 2100;
      lag = 0;
      wall = 0;
      legacy = false;
    });

    testWidgets('two callee phones with different clocks agree', (
      tester,
    ) async {
      final a = await callee(tester, skew: 0);
      await advance(tester, 1400);
      final b = await callee(tester, skew: -7300, monoBase: 12345);
      for (var i = 0; i < 40; i++) {
        await advance(tester, 250);
        expect(a.live.elapsedSeconds, b.live.elapsedSeconds, reason: '$i');
      }
      expect(a.live.elapsedSeconds, expected());
      await a.close(tester);
      await b.close(tester);
    });

    testWidgets('caller and callee show the same second', (tester) async {
      final c = await caller(tester, skew: 4100);
      await advance(tester, 2100); // The ring poll sees the call answered.
      expect(c.phase, CallPhase.ongoing);
      await advance(tester, 700);
      final b = await callee(tester, skew: -7300, monoBase: 12345);
      for (var i = 0; i < 80; i++) {
        await advance(tester, 250);
        expect(c.live.elapsedSeconds, b.live.elapsedSeconds, reason: '$i');
      }
      expect(c.live.elapsedSeconds, expected());
      await c.close(tester);
      await b.close(tester);
    });

    testWidgets('missed ticks catch up to the anchored value', (tester) async {
      final h = await callee(tester);
      expect(h.live.elapsedSeconds, 2);
      server += 10000; // Background freeze: the clock moves, no ticks run.
      await tester.pump(const Duration(milliseconds: 1100));
      expect(h.live.elapsedSeconds, expected());
      expect(h.live.elapsedSeconds, greaterThanOrEqualTo(12));
      await h.close(tester);
    });

    testWidgets('a reply delayed over 3 s never moves the timer back', (
      tester,
    ) async {
      final h = await callee(tester);
      var last = h.live.elapsedSeconds;
      void check() {
        expect(h.live.elapsedSeconds, greaterThanOrEqualTo(last));
        last = h.live.elapsedSeconds;
      }

      await advance(tester, 15000, each: check);
      lag = 5000; // Every heartbeat reply is stamped 5 s before it arrives.
      await advance(tester, 45000, each: check);
      expect(h.live.elapsedSeconds, expected());
      lag = 0;
      await advance(tester, 16000, each: check);
      expect(h.live.elapsedSeconds, expected());
      await h.close(tester);
    });

    testWidgets('changing the device time mid-call does not move the timer', (
      tester,
    ) async {
      final h = await callee(tester);
      var last = h.live.elapsedSeconds;
      void check() {
        // At most one tick behind the server second, never backwards.
        expect(
          h.live.elapsedSeconds,
          inInclusiveRange(expected() - 1, expected()),
        );
        expect(h.live.elapsedSeconds, greaterThanOrEqualTo(last));
        last = h.live.elapsedSeconds;
      }

      await advance(tester, 3000, each: check);
      wall = 3600000; // +1 h
      await advance(tester, 20000, each: check);
      wall = -3600000; // -1 h
      await advance(tester, 20000, each: check);
      wall = 0;
      await advance(tester, 20000, each: check);
      expect(h.live.elapsedSeconds, expected());
      await h.close(tester);
    });

    // Asks both phones to reload the call so the reply is built just after a
    // whole server second (the legacy sample is exact then). A change hint
    // reaches the call fetch 300 ms later.
    Future<void> reloadAtBoundary(
      WidgetTester tester,
      List<CallHarness> phones,
    ) async {
      await advance(tester, (710 - server % 1000 + 1000) % 1000);
      for (final h in phones) {
        h.serverChanged();
      }
      await advance(tester, 300);
    }

    testWidgets('legacy payloads: two phones converge on the same second', (
      tester,
    ) async {
      legacy = true;
      final a = await callee(tester);
      await advance(tester, 1700);
      final b = await callee(tester, skew: -7300, monoBase: 12345);
      await advance(tester, 33000); // A couple of heartbeats each.
      lag = 400;
      await reloadAtBoundary(tester, [a, b]); // Delayed sample: no help.
      lag = 0;
      await advance(tester, 4000);
      await reloadAtBoundary(tester, [a, b]);
      for (var i = 0; i < 60; i++) {
        await advance(tester, 250);
        final into = server % 1000;
        if (into < 150 || into > 850) continue; // Next to a tick.
        expect(a.live.elapsedSeconds, b.live.elapsedSeconds, reason: '$i');
        expect(a.live.elapsedSeconds, (server - 990000) ~/ 1000);
      }
      await a.close(tester);
      await b.close(tester);
    });

    testWidgets('legacy samples never move the timer back', (tester) async {
      legacy = true;
      final h = await callee(tester);
      var last = h.live.elapsedSeconds;
      void check() {
        expect(h.live.elapsedSeconds, greaterThanOrEqualTo(last));
        last = h.live.elapsedSeconds;
      }

      for (var i = 0; i < 12; i++) {
        lag = (i * 370) % 1000; // Replies stamped earlier and earlier.
        await advance(tester, 5300, each: check);
        h.serverChanged();
        await advance(tester, 100, each: check);
      }
      await h.close(tester);
    });

    testWidgets('switching from legacy to precise fields takes the precise '
        'anchor', (tester) async {
      legacy = true;
      final h = await callee(tester);
      await advance(tester, 20000);
      legacy = false; // The backend is deployed mid-call.
      h.serverChanged();
      await tester.pump(tick);
      await advance(tester, 2500);
      expect(h.live.elapsedSeconds, expected());
      legacy = true; // A stale legacy reply no longer moves it.
      lag = 900;
      h.serverChanged();
      await advance(tester, 2000);
      expect(h.live.elapsedSeconds, expected());
      await h.close(tester);
    });

    // Leak check: after the call ends, the bloc must stop every timer. Any
    // leftover tick would emit states or send heartbeats while time passes.
    Future<void> expectQuiet(WidgetTester tester, CallHarness h) async {
      final states = <ActiveCallState>[];
      final sub = h.bloc.stream.listen(states.add);
      final sent = h.api.sent('POST', '/calls/5/heartbeat').length;
      final polls = h.api.sent('GET', '/calls/5').length;
      for (var i = 0; i < 200; i++) {
        server += 50;
        await tester.pump(const Duration(milliseconds: 50));
      }
      unawaited(sub.cancel()); // Does not complete in the widget-test zone.
      expect(h.phase, CallPhase.ended);
      expect(states, isEmpty, reason: 'state changed after the call ended');
      expect(h.api.sent('POST', '/calls/5/heartbeat'), hasLength(sent));
      expect(h.api.sent('GET', '/calls/5'), hasLength(polls));
    }

    testWidgets('no ticks or requests after a hang up of an anchored call', (
      tester,
    ) async {
      final h = await callee(tester);
      h.api.on(
        'POST',
        '/calls/5/end',
        (_) => FakeResponse.json(
          200,
          callBody(json(stamp: server, status: 'ended')),
        ),
      );
      await advance(tester, 3300);
      h.bloc.add(const ActiveCallHangUpRequested());
      await tester.pump(tick);
      expect(h.phase, CallPhase.ended);
      await expectQuiet(tester, h);
      await h.close(tester);
    });

    testWidgets('no ticks or requests after the server ends an anchored call', (
      tester,
    ) async {
      final h = await callee(tester);
      await advance(tester, 3300);
      h.api.on(
        'POST',
        '/calls/5/heartbeat',
        (_) => FakeResponse.json(
          200,
          callBody(json(stamp: server, status: 'ended')),
        ),
      );
      h.api.on(
        'GET',
        '/calls/5',
        (_) => FakeResponse.json(
          200,
          callBody(json(stamp: server, status: 'ended')),
        ),
      );
      await advance(tester, 20000); // The next heartbeat sees the end.
      expect(h.phase, CallPhase.ended);
      await expectQuiet(tester, h);
      await h.close(tester);
    });

    testWidgets('a long local-count call keeps one step per tick', (
      tester,
    ) async {
      final h = CallHarness(role: 'girl');
      // No answer time at all: only then the timer counts locally.
      h.api.reply(
        'POST',
        '/calls/5/accept',
        200,
        sessionBody({
          ...callJson(status: 'ongoing', direction: 'incoming'),
          'answered_at': null,
        }),
      );
      h.bloc.add(
        IncomingCallAcceptRequested(
          callRecord(callJson(direction: 'incoming', type: 'video')),
        ),
      );
      await tester.pump(tick);
      final start = h.live.elapsedSeconds;
      for (var i = 1; i <= 5; i++) {
        await tester.pump(const Duration(seconds: 1));
        expect(h.live.elapsedSeconds, start + i);
      }
      await h.close(tester);
    });

    testWidgets('without the new fields the timer counts locally', (
      tester,
    ) async {
      final h = CallHarness(role: 'girl');
      // No answer time at all: only then the timer counts locally.
      h.api.reply(
        'POST',
        '/calls/5/accept',
        200,
        sessionBody({
          ...callJson(status: 'ongoing', direction: 'incoming'),
          'answered_at': null,
        }),
      );
      h.bloc.add(
        IncomingCallAcceptRequested(
          callRecord(callJson(direction: 'incoming', type: 'video')),
        ),
      );
      await tester.pump(tick);
      final start = h.live.elapsedSeconds;
      await tester.pump(const Duration(seconds: 3));
      expect(h.live.elapsedSeconds, start + 3);
      await h.close(tester);
    });
  });

  group('preconfirmed random match', () {
    const request = StartCallRequest(
      type: CallType.video,
      target: CallTarget.randomMatch('key-abc'),
      peerName: 'Ananya',
      rate: 40,
      balance: 100,
      preconfirmed: true,
    );

    testWidgets('places exactly one call with no confirmation step', (
      tester,
    ) async {
      final h = CallHarness();
      h.api.reply('POST', '/calls', 201, sessionBody(callJson()));
      h.bloc.add(const OutgoingCallRequested(request));
      await tester.pump(tick);
      await tester.pump(tick);
      expect(h.state, isNot(isA<ActiveCallAwaitingConfirmation>()));
      expect(h.state.isActive, isTrue);
      final sent = h.api.sent('POST', '/calls').toList();
      expect(sent, hasLength(1));
      expect(sent.single.json['random'], isTrue);
      expect(sent.single.json['profile_key'], 'key-abc');
      expect(sent.single.json.containsKey('callee_id'), isFalse);
      await h.close(tester);
    });

    testWidgets('refuses a balance below the rate without calling the server', (
      tester,
    ) async {
      final h = CallHarness();
      h.bloc.add(
        const OutgoingCallRequested(
          StartCallRequest(
            type: CallType.video,
            target: CallTarget.randomMatch('key-abc'),
            rate: 40,
            balance: 10,
            preconfirmed: true,
          ),
        ),
      );
      await tester.pump(tick);
      await tester.pump(tick);
      final failed = h.state as ActiveCallStartFailed;
      expect(failed.reason, CallStartFailureReason.insufficientCoins);
      expect(failed.requiredCoins, 40);
      expect(failed.balance, 10);
      expect(h.api.sent('POST', '/calls'), isEmpty);
      await h.close(tester);
    });

    testWidgets('a request that is not preconfirmed still asks to confirm', (
      tester,
    ) async {
      final h = CallHarness();
      h.bloc.add(
        const OutgoingCallRequested(
          StartCallRequest(
            type: CallType.video,
            target: CallTarget.randomMatch('key-abc'),
            rate: 40,
            balance: 100,
          ),
        ),
      );
      await tester.pump(tick);
      await tester.pump(tick);
      expect(h.state, isA<ActiveCallAwaitingConfirmation>());
      expect(h.api.sent('POST', '/calls'), isEmpty);
      await h.close(tester);
    });
  });
}
