import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/network/customer_api.dart';
import 'package:luvzy_app/features/calls/data/call_background_service.dart';
import 'package:luvzy_app/features/calls/data/call_models.dart';
import 'package:luvzy_app/features/calls/data/call_permissions.dart';
import 'package:luvzy_app/features/calls/data/rtc_engine_gateway.dart';
import 'package:luvzy_app/features/calls/presentation/state/call_controller.dart';
import 'package:luvzy_app/features/session/session_controller.dart';

import 'support/fakes.dart';

Map<String, Object?> callJson({
  int id = 5,
  String status = 'ringing',
  String direction = 'outgoing',
  String type = 'video',
  String? endReason,
  Map<String, Object?>? billing,
  int duration = 0,
  bool billable = true,
}) => {
  'id': id,
  'type': type,
  'mode': 'direct',
  'status': status,
  'direction': direction,
  'peer': {'id': 9, 'name': 'Ananya', 'age': 24, 'photo': null, 'role': 'girl'},
  'rate_coins_per_minute': 40,
  'is_billable': billable,
  'billed_minutes': 0,
  'coins_charged': 0,
  'created_at': '2026-11-19T10:00:00+00:00',
  'ring_expires_at': '2026-11-19T10:00:45+00:00',
  'answered_at': status == 'ongoing' ? '2026-11-19T10:00:05+00:00' : null,
  'ended_at': null,
  'duration_seconds': duration,
  'end_reason': endReason,
  'billing': billing,
  'earnings': null,
};

Map<String, Object?> rtcJson([String token = 'tok1']) => {
  'app_id': 'agora-app',
  'channel': 'lvz_5_a1b2',
  'uid': 12,
  'token': token,
  'expires_at': '2026-11-19T11:00:00+00:00',
};

Map<String, Object?> sessionBody(Map<String, Object?> call) => {
  'data': {'call': call, 'rtc': rtcJson()},
};

Map<String, Object?> callBody(Map<String, Object?> call) => {
  'data': {'call': call},
};

class Harness {
  Harness({
    String profileType = 'boy',
    CallPermissionResult? permission,
    FakeTransport? withTransport,
  }) : transport = withTransport ?? FakeTransport() {
    transport.reply('GET', '/wallet', 200, {
      'data': {
        'balance': 600,
        'payments': {'enabled': true, 'provider': 'razorpay', 'mode': 'test'},
      },
    });
    permissions = FakePermissions(permission ?? CallPermissionResult.granted);
    container = ProviderContainer(
      overrides: [
        customerApiProvider.overrideWithValue(testApi(transport)),
        sessionControllerProvider.overrideWith(
          () => FixedSession(profileType: profileType),
        ),
        rtcEngineFactoryProvider.overrideWithValue(() => rtc),
        callPermissionsProvider.overrideWithValue(permissions),
        callBackgroundServiceProvider.overrideWithValue(background),
        callConfigProvider.overrideWith(
          (ref) async => const CallConfig(
            enabled: true,
            appId: 'agora-app',
            heartbeatIntervalSeconds: 15,
          ),
        ),
      ],
    );
    container.listen(activeCallProvider, (_, __) {});
  }

  final FakeTransport transport;
  final rtc = FakeRtc();
  final background = FakeBackgroundService();
  late final FakePermissions permissions;
  late final ProviderContainer container;

  ActiveCallController get controller =>
      container.read(activeCallProvider.notifier);
  ActiveCallState get state => container.read(activeCallProvider);

  /// Brings the controller to an ongoing call (as callee accepting).
  Future<void> acceptCall({String type = 'video'}) async {
    transport.reply(
      'POST',
      '/calls/5/accept',
      200,
      sessionBody(
        callJson(status: 'ongoing', direction: 'incoming', type: type),
      ),
    );
    await controller.acceptIncoming(
      CallPayload.fromJson(callJson(direction: 'incoming', type: type)),
    );
  }
}

class _ThrowingBackground extends FakeBackgroundService {
  @override
  Future<void> start({required bool video}) async =>
      throw StateError('foreground service refused');
  @override
  Future<void> stop() async => throw StateError('stop failed');
}

Map<String, Object?> billing(int secondsRemaining, {bool low = false}) => {
  'balance': 500,
  'funded_until': null,
  'seconds_remaining': secondsRemaining,
  'low_balance': low,
};

void main() {
  testWidgets('outgoing call: ring, answer, heartbeat warnings, server end', (
    tester,
  ) async {
    final h = Harness();
    h.transport.reply(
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
    h.transport.on('GET', '/calls/5', (_) {
      polls++;
      return jsonResponse(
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
    h.transport.on('POST', '/calls/5/heartbeat', (_) {
      beats++;
      if (beats == 1) {
        return jsonResponse(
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
      return jsonResponse(
        200,
        callBody(callJson(status: 'ended', endReason: 'insufficient_balance')),
      );
    });

    await h.controller.startOutgoing(
      type: CallType.video,
      target: const CallTarget.random(),
    );

    expect(h.state.phase, CallPhase.ringing);
    expect(h.permissions.requested, [true]);
    final create = h.transport.bodyOf(
      h.transport.sent('POST', '/calls').single,
    );
    expect(create['type'], 'video');
    expect(create['random'], true);
    expect(create['idempotency_key'], isA<String>());
    expect(h.rtc.joined, isTrue);
    expect(h.rtc.appId, 'agora-app');
    expect(h.rtc.joinedChannel, 'lvz_5_a1b2');
    expect(h.rtc.joinedToken, 'tok1');
    expect(h.rtc.joinedUid, 12);
    expect(h.rtc.joinedVideo, isTrue);
    expect(h.state.balance, 560);

    await tester.pump(const Duration(seconds: 2));
    expect(
      h.state.phase,
      CallPhase.ringing,
      reason: 'first poll still ringing',
    );
    await tester.pump(const Duration(seconds: 2));
    expect(h.state.phase, CallPhase.ongoing, reason: 'second poll: answered');
    expect(h.state.balance, 520);

    await tester.pump(const Duration(seconds: 3));
    expect(h.state.elapsedSeconds, greaterThanOrEqualTo(3));
    expect(beats, 0);

    await tester.pump(const Duration(seconds: 15));
    expect(beats, 1);
    expect(h.state.lowBalance, isTrue);
    expect(h.state.secondsRemaining, inInclusiveRange(0, 20));
    expect(h.state.phase, CallPhase.ongoing);

    await tester.pump(const Duration(seconds: 15));
    expect(beats, 2);
    expect(h.state.phase, CallPhase.ended);
    expect(h.state.endMessage, contains('balance ran out'));
    expect(h.rtc.left, isTrue);
    expect(h.rtc.released, isTrue);

    h.container.dispose();
  });

  testWidgets(
    'hanging up while ringing cancels the call and frees the engine',
    (tester) async {
      final h = Harness();
      h.transport
        ..reply('POST', '/calls', 201, sessionBody(callJson(type: 'audio')))
        ..reply('GET', '/calls/5', 200, callBody(callJson()))
        ..reply(
          'POST',
          '/calls/5/cancel',
          200,
          callBody(callJson(status: 'cancelled')),
        );
      await h.controller.startOutgoing(
        type: CallType.audio,
        target: const CallTarget.profile('abc'),
      );
      expect(h.rtc.joinedVideo, isFalse);
      expect(h.permissions.requested, [false]);
      expect(
        h.transport.bodyOf(
          h.transport.sent('POST', '/calls').single,
        )['profile_key'],
        'abc',
      );

      await h.controller.hangUp();
      expect(h.transport.sent('POST', '/calls/5/cancel'), hasLength(1));
      expect(h.transport.sent('POST', '/calls/5/end'), isEmpty);
      expect(h.state.phase, CallPhase.ended);
      expect(h.rtc.released, isTrue);
      h.controller.reset();
      expect(h.state.phase, CallPhase.idle);
      h.container.dispose();
    },
  );

  testWidgets(
    'a call the other side declined ends without notifying the server',
    (tester) async {
      final h = Harness();
      h.transport
        ..reply('POST', '/calls', 201, sessionBody(callJson()))
        ..reply(
          'GET',
          '/calls/5',
          200,
          callBody(callJson(status: 'rejected', endReason: 'rejected')),
        );
      await h.controller.startOutgoing(
        type: CallType.video,
        target: const CallTarget.callee(9),
      );
      expect(
        h.transport.bodyOf(
          h.transport.sent('POST', '/calls').single,
        )['callee_id'],
        9,
      );
      await tester.pump(const Duration(seconds: 2));
      expect(h.state.phase, CallPhase.ended);
      expect(h.state.endMessage, 'Ananya declined the call.');
      expect(h.transport.sent('POST', '/calls/5/cancel'), isEmpty);
      expect(h.rtc.released, isTrue);
      h.container.dispose();
    },
  );

  testWidgets('permission denial throws before any server call', (
    tester,
  ) async {
    final denied = Harness(permission: CallPermissionResult.denied);
    await expectLater(
      denied.controller.startOutgoing(
        type: CallType.video,
        target: const CallTarget.random(),
      ),
      throwsA(
        isA<CallStartException>().having(
          (e) => e.failure,
          'failure',
          CallStartFailure.permissionDenied,
        ),
      ),
    );
    expect(denied.transport.sent('POST', '/calls'), isEmpty);
    expect(denied.state.phase, CallPhase.idle);
    denied.container.dispose();

    final blocked = Harness(permission: CallPermissionResult.permanentlyDenied);
    await expectLater(
      blocked.controller.startOutgoing(
        type: CallType.audio,
        target: const CallTarget.random(),
      ),
      throwsA(
        isA<CallStartException>().having(
          (e) => e.failure,
          'failure',
          CallStartFailure.permissionBlocked,
        ),
      ),
    );
    blocked.container.dispose();
  });

  testWidgets('insufficient coins (422) reports required coins and balance', (
    tester,
  ) async {
    final h = Harness();
    h.transport.reply('POST', '/calls', 422, {
      'message': 'Not enough coins to start this call.',
      'errors': {
        'coins': ['Not enough coins'],
      },
      'required_coins': 40,
      'balance': 10,
    });
    try {
      await h.controller.startOutgoing(
        type: CallType.video,
        target: const CallTarget.random(),
      );
      fail('should throw');
    } on CallStartException catch (error) {
      expect(error.failure, CallStartFailure.insufficientCoins);
      expect(error.requiredCoins, 40);
      expect(error.balance, 10);
    }
    expect(h.state.phase, CallPhase.idle);
    expect(h.rtc.joined, isFalse);
    h.container.dispose();
  });

  testWidgets('409 busy, 403 blocked and 503 disabled map to start failures', (
    tester,
  ) async {
    final h = Harness();
    for (final entry in {
      409: CallStartFailure.busy,
      403: CallStartFailure.rejected,
      503: CallStartFailure.unavailable,
    }.entries) {
      h.transport.reply('POST', '/calls', entry.key, {
        'message': 'nope ${entry.key}',
      });
      await expectLater(
        h.controller.startOutgoing(
          type: CallType.video,
          target: const CallTarget.random(),
        ),
        throwsA(
          isA<CallStartException>()
              .having((e) => e.failure, 'failure', entry.value)
              .having((e) => e.message, 'message', 'nope ${entry.key}'),
        ),
      );
    }
    h.container.dispose();
  });

  testWidgets(
    'callee accepting joins the channel and hangs up with POST /end',
    (tester) async {
      final h = Harness(profileType: 'girl');
      h.transport.reply(
        'POST',
        '/calls/5/end',
        200,
        callBody(callJson(status: 'ended')),
      );
      h.transport.reply(
        'POST',
        '/calls/5/heartbeat',
        200,
        callBody(callJson(status: 'ongoing', direction: 'incoming')),
      );
      await h.acceptCall();
      expect(h.state.phase, CallPhase.ongoing);
      expect(h.rtc.joinedChannel, 'lvz_5_a1b2');
      expect(h.state.call?.isIncoming, isTrue);

      await tester.pump(const Duration(seconds: 15));
      expect(h.transport.sent('POST', '/calls/5/heartbeat'), hasLength(1));

      await h.controller.hangUp();
      final end = h.transport.sent('POST', '/calls/5/end').single;
      expect(h.transport.bodyOf(end)['reason'], 'hangup');
      expect(h.state.phase, CallPhase.ended);
      expect(h.rtc.released, isTrue);
      h.container.dispose();
    },
  );

  testWidgets(
    'RTC events: remote video, reconnecting, token renewal, peer leaves',
    (tester) async {
      final h = Harness(profileType: 'girl');
      h.transport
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
      await h.acceptCall();

      h.rtc.emit(const RtcRemoteJoined(77));
      await tester.pump();
      expect(h.state.remoteUid, 77);

      h.rtc.emit(const RtcLinkChanged(RtcLinkState.reconnecting));
      await tester.pump();
      expect(h.state.reconnecting, isTrue);
      h.rtc.emit(const RtcLinkChanged(RtcLinkState.connected));
      await tester.pump();
      expect(h.state.reconnecting, isFalse);

      h.rtc.emit(const RtcTokenWillExpire());
      await tester.pump();
      expect(h.transport.sent('POST', '/calls/5/token'), hasLength(1));
      expect(h.rtc.renewedTokens, ['tok2']);

      h.rtc.emit(const RtcRemoteOffline(77));
      await tester.pump();
      expect(h.state.phase, CallPhase.ended);
      expect(h.state.endMessage, 'The other person left the call.');
      expect(
        h.transport.bodyOf(
          h.transport.sent('POST', '/calls/5/end').single,
        )['reason'],
        'hangup',
      );
      expect(h.rtc.released, isTrue);
      h.container.dispose();
    },
  );

  testWidgets('a lost connection ends the call as connection_lost', (
    tester,
  ) async {
    final h = Harness(profileType: 'girl');
    h.transport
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
    await h.acceptCall();
    h.rtc.emit(const RtcLinkChanged(RtcLinkState.failed));
    await tester.pump();
    expect(h.transport.sent('GET', '/calls/5'), hasLength(1));
    expect(h.state.phase, CallPhase.ended);
    expect(h.state.endMessage, 'Call ended because the connection was lost.');
    expect(
      h.transport.bodyOf(
        h.transport.sent('POST', '/calls/5/end').single,
      )['reason'],
      'connection_lost',
    );
    h.container.dispose();
  });

  group('server-checked conclusion (F2)', () {
    Harness incomingHarness() {
      final h = Harness(profileType: 'girl');
      h.transport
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
      h.transport.reply(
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
      await h.acceptCall();
      h.rtc.emit(
        const RtcLinkChanged(
          RtcLinkState.failed,
          reason: RtcLinkReason.bannedByServer,
        ),
      );
      await tester.pump();
      expect(h.transport.sent('GET', '/calls/5'), hasLength(1));
      expect(h.state.phase, CallPhase.ended);
      expect(h.state.endMessage, 'The call ended.');
      expect(h.transport.sent('POST', '/calls/5/end'), isEmpty);
      expect(h.rtc.released, isTrue);
      h.container.dispose();
    });

    testWidgets('disconnected with a token or ban reason concludes; a plain '
        'leave does not', (tester) async {
      final h = incomingHarness();
      h.transport.reply(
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
      await h.acceptCall();
      h.rtc.emit(
        const RtcLinkChanged(
          RtcLinkState.disconnected,
          reason: RtcLinkReason.leftChannel,
        ),
      );
      await tester.pump();
      expect(h.state.phase, CallPhase.ongoing);
      expect(h.transport.sent('GET', '/calls/5'), isEmpty);

      h.rtc.emit(
        const RtcLinkChanged(
          RtcLinkState.disconnected,
          reason: RtcLinkReason.tokenExpired,
        ),
      );
      await tester.pump();
      expect(h.transport.sent('GET', '/calls/5'), hasLength(1));
      expect(h.state.phase, CallPhase.ended);
      expect(h.transport.sent('POST', '/calls/5/end'), isEmpty);
      h.container.dispose();
    });

    testWidgets('failed while the server still runs the call ends it as '
        'connection_lost, once', (tester) async {
      final h = incomingHarness();
      h.transport.reply(
        'GET',
        '/calls/5',
        200,
        callBody(callJson(status: 'ongoing', direction: 'incoming')),
      );
      await h.acceptCall();
      h.rtc
        ..emit(const RtcLinkChanged(RtcLinkState.failed))
        ..emit(const RtcLinkChanged(RtcLinkState.failed));
      await tester.pump();
      expect(h.state.phase, CallPhase.ended);
      expect(h.transport.sent('GET', '/calls/5'), hasLength(1));
      final end = h.transport.sent('POST', '/calls/5/end').single;
      expect(h.transport.bodyOf(end)['reason'], 'connection_lost');
      h.container.dispose();
    });

    testWidgets('an unreachable server also ends it as connection_lost', (
      tester,
    ) async {
      final h = incomingHarness();
      h.transport.reply('GET', '/calls/5', 500, {'message': 'down'});
      await h.acceptCall();
      h.rtc.emit(const RtcLinkChanged(RtcLinkState.failed));
      await tester.pump();
      expect(h.state.phase, CallPhase.ended);
      expect(
        h.transport.bodyOf(
          h.transport.sent('POST', '/calls/5/end').single,
        )['reason'],
        'connection_lost',
      );
      h.container.dispose();
    });
  });

  group('deliberate peer leave', () {
    Harness leaveHarness() {
      final h = Harness(profileType: 'girl');
      h.transport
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
      h.transport.reply(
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
      await h.acceptCall();
      h.rtc.emit(const RtcRemoteOffline(77));
      await tester.pump();
      expect(h.transport.sent('GET', '/calls/5'), hasLength(1));
      expect(h.state.phase, CallPhase.ended);
      expect(h.state.endMessage, 'The call ended.');
      expect(h.transport.sent('POST', '/calls/5/end'), isEmpty);
      h.container.dispose();
    });

    testWidgets('a call the server still runs ends as a hangup', (
      tester,
    ) async {
      final h = leaveHarness();
      h.transport.reply(
        'GET',
        '/calls/5',
        200,
        callBody(callJson(status: 'ongoing', direction: 'incoming')),
      );
      await h.acceptCall();
      h.rtc.emit(const RtcRemoteOffline(77));
      await tester.pump();
      expect(h.state.phase, CallPhase.ended);
      expect(h.state.endMessage, 'The other person left the call.');
      expect(
        h.transport.bodyOf(
          h.transport.sent('POST', '/calls/5/end').single,
        )['reason'],
        'hangup',
      );
      h.container.dispose();
    });

    testWidgets('an unreachable server falls back to the hangup too', (
      tester,
    ) async {
      final h = leaveHarness();
      h.transport.reply('GET', '/calls/5', 500, {'message': 'down'});
      await h.acceptCall();
      h.rtc.emit(const RtcRemoteOffline(77));
      await tester.pump();
      expect(h.state.phase, CallPhase.ended);
      expect(h.state.endMessage, 'The other person left the call.');
      expect(
        h.transport.bodyOf(
          h.transport.sent('POST', '/calls/5/end').single,
        )['reason'],
        'hangup',
      );
      h.container.dispose();
    });
  });

  testWidgets('a late poll result for an earlier call cannot end the next', (
    tester,
  ) async {
    final transport = GatedTransport();
    final h = Harness(withTransport: transport);
    transport
      ..reply('POST', '/calls', 201, sessionBody(callJson(type: 'audio')))
      ..reply('GET', '/calls/5', 200, callBody(callJson(status: 'cancelled')))
      ..reply(
        'POST',
        '/calls/5/cancel',
        200,
        callBody(callJson(status: 'cancelled')),
      )
      ..hold('/calls/5');
    await h.controller.startOutgoing(
      type: CallType.audio,
      target: const CallTarget.random(),
    );
    await tester.pump(const Duration(seconds: 2));
    expect(
      transport.started.where((p) => p == '/calls/5'),
      hasLength(1),
      reason: 'the poll for call A is in flight',
    );

    await h.controller.hangUp();
    expect(h.state.phase, CallPhase.ended);
    h.controller.reset();

    transport
      ..reply(
        'POST',
        '/calls',
        201,
        sessionBody(callJson(id: 6, type: 'audio')),
      )
      ..reply('GET', '/calls/6', 200, callBody(callJson(id: 6)));
    await h.controller.startOutgoing(
      type: CallType.audio,
      target: const CallTarget.random(),
    );
    expect(h.state.call?.id, 6);
    expect(h.state.phase, CallPhase.ringing);

    transport.release('/calls/5');
    await tester.pump();
    await tester.pump();
    expect(h.state.phase, CallPhase.ringing, reason: 'call B is untouched');
    expect(h.state.call?.id, 6);
    h.container.dispose();
  });

  group('peer drop grace (F3)', () {
    Harness graceHarness() {
      final h = Harness(profileType: 'girl');
      h.transport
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
      h.transport.reply(
        'GET',
        '/calls/5',
        200,
        callBody(callJson(status: 'ongoing', direction: 'incoming')),
      );
      await h.acceptCall();
      h.rtc.emit(const RtcRemoteJoined(77));
      await tester.pump();

      h.rtc.emit(const RtcRemoteOffline(77, dropped: true));
      await tester.pump();
      expect(h.state.phase, CallPhase.ongoing);
      expect(h.state.reconnecting, isTrue);
      expect(h.state.remoteUid, isNull);

      // Our own link recovering does not clear the peer's flag.
      h.rtc.emit(const RtcLinkChanged(RtcLinkState.connected));
      await tester.pump();
      expect(h.state.reconnecting, isTrue);

      await tester.pump(const Duration(seconds: 10));
      h.rtc.emit(const RtcRemoteJoined(77));
      await tester.pump();
      expect(h.state.reconnecting, isFalse);
      expect(h.state.remoteUid, 77);

      await tester.pump(const Duration(seconds: 30));
      expect(h.state.phase, CallPhase.ongoing);
      expect(h.transport.sent('GET', '/calls/5'), isEmpty);
      expect(h.transport.sent('POST', '/calls/5/end'), isEmpty);
      h.container.dispose();
    });

    testWidgets('grace expiry checks the server and shows its reason', (
      tester,
    ) async {
      final h = graceHarness();
      h.transport.reply(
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
      await h.acceptCall();
      h.rtc.emit(const RtcRemoteJoined(77));
      h.rtc.emit(const RtcRemoteOffline(77, dropped: true));
      await tester.pump(const Duration(seconds: 19));
      expect(h.state.phase, CallPhase.ongoing);
      expect(h.transport.sent('GET', '/calls/5'), isEmpty);

      await tester.pump(const Duration(seconds: 1));
      expect(h.transport.sent('GET', '/calls/5'), hasLength(1));
      expect(h.state.phase, CallPhase.ended);
      expect(h.state.endMessage, 'The call ended.');
      expect(h.transport.sent('POST', '/calls/5/end'), isEmpty);
      h.container.dispose();
    });

    testWidgets('grace expiry with the call still live ends it as '
        'connection_lost', (tester) async {
      final h = graceHarness();
      h.transport.reply(
        'GET',
        '/calls/5',
        200,
        callBody(callJson(status: 'ongoing', direction: 'incoming')),
      );
      await h.acceptCall();
      h.rtc.emit(const RtcRemoteOffline(77, dropped: true));
      await tester.pump(const Duration(seconds: 20));
      expect(h.state.phase, CallPhase.ended);
      expect(
        h.transport.bodyOf(
          h.transport.sent('POST', '/calls/5/end').single,
        )['reason'],
        'connection_lost',
      );
      h.container.dispose();
    });

    testWidgets('hanging up during the grace cancels its timer', (
      tester,
    ) async {
      final h = graceHarness();
      await h.acceptCall();
      h.rtc.emit(const RtcRemoteOffline(77, dropped: true));
      await tester.pump(const Duration(seconds: 5));
      await h.controller.hangUp();
      expect(h.state.phase, CallPhase.ended);
      await tester.pump(const Duration(seconds: 30));
      expect(h.transport.sent('GET', '/calls/5'), isEmpty);
      h.container.dispose();
    });
  });

  group('token renewal (F1, F4)', () {
    Harness renewHarness() {
      final h = Harness(profileType: 'girl');
      h.transport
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

    void tokenReplies(Harness h, List<int> statuses) {
      var n = 0;
      h.transport.on('POST', '/calls/5/token', (_) {
        final status = statuses[n < statuses.length ? n : statuses.length - 1];
        n++;
        return status == 200
            ? jsonResponse(200, {
                'data': {'rtc': rtcJson('tok2')},
              })
            : jsonResponse(status, {'message': 'nope'});
      });
    }

    testWidgets('onRequestToken fetches and applies a fresh token', (
      tester,
    ) async {
      final h = renewHarness();
      tokenReplies(h, [200]);
      await h.acceptCall();
      h.rtc.emit(const RtcTokenExpired());
      await tester.pump();
      expect(h.transport.sent('POST', '/calls/5/token'), hasLength(1));
      expect(h.rtc.renewedTokens, ['tok2']);
      expect(h.state.phase, CallPhase.ongoing);
      h.container.dispose();
    });

    testWidgets('a failing renewal is retried with a backoff, then succeeds', (
      tester,
    ) async {
      final h = renewHarness();
      tokenReplies(h, [503, 500, 200]);
      await h.acceptCall();
      h.rtc.emit(const RtcTokenWillExpire());
      await tester.pump();
      expect(h.transport.sent('POST', '/calls/5/token'), hasLength(1));
      expect(h.rtc.renewedTokens, isEmpty);

      await tester.pump(const Duration(seconds: 1));
      expect(h.transport.sent('POST', '/calls/5/token'), hasLength(1));
      await tester.pump(const Duration(seconds: 1));
      expect(h.transport.sent('POST', '/calls/5/token'), hasLength(2));

      await tester.pump(const Duration(seconds: 5));
      expect(h.transport.sent('POST', '/calls/5/token'), hasLength(3));
      expect(h.rtc.renewedTokens, ['tok2']);

      await tester.pump(const Duration(seconds: 30));
      expect(h.transport.sent('POST', '/calls/5/token'), hasLength(3));
      expect(h.state.phase, CallPhase.ongoing);
      h.container.dispose();
    });

    testWidgets('renewal gives up after three retries', (tester) async {
      final h = renewHarness();
      tokenReplies(h, [503]);
      await h.acceptCall();
      h.rtc.emit(const RtcTokenWillExpire());
      await tester.pump(const Duration(seconds: 2 + 5 + 10));
      expect(h.transport.sent('POST', '/calls/5/token'), hasLength(4));
      await tester.pump(const Duration(seconds: 60));
      expect(h.transport.sent('POST', '/calls/5/token'), hasLength(4));
      expect(h.rtc.renewedTokens, isEmpty);
      expect(h.state.phase, CallPhase.ongoing);
      h.container.dispose();
    });

    testWidgets('retries stop when the call finishes', (tester) async {
      final h = renewHarness();
      tokenReplies(h, [503]);
      await h.acceptCall();
      h.rtc.emit(const RtcTokenWillExpire());
      await tester.pump();
      await h.controller.hangUp();
      await tester.pump(const Duration(seconds: 60));
      expect(h.transport.sent('POST', '/calls/5/token'), hasLength(1));
      h.container.dispose();
    });

    testWidgets('409 on renewal runs the server check', (tester) async {
      final h = renewHarness();
      tokenReplies(h, [409]);
      h.transport.reply(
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
      await h.acceptCall();
      h.rtc.emit(const RtcTokenWillExpire());
      await tester.pump();
      expect(h.transport.sent('POST', '/calls/5/token'), hasLength(1));
      expect(h.transport.sent('GET', '/calls/5'), hasLength(1));
      expect(h.state.phase, CallPhase.ended);
      expect(h.transport.sent('POST', '/calls/5/end'), isEmpty);
      expect(h.rtc.renewedTokens, isEmpty);
      h.container.dispose();
    });
  });

  group('exhausted paid time (F5)', () {
    /// An outgoing audio call answered on the first ring poll (t = 2 s) whose
    /// funded horizon is [first]; heartbeat number n answers with `beat(n)`.
    Future<(Harness, int Function())> outgoing(
      WidgetTester tester, {
      required Map<String, Object?> first,
      required Map<String, Object?> Function(int n) beat,
    }) async {
      final h = Harness();
      h.transport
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
      h.transport.on('POST', '/calls/5/heartbeat', (_) {
        beats++;
        return jsonResponse(
          200,
          callBody(callJson(status: 'ongoing', billing: beat(beats))),
        );
      });
      await h.controller.startOutgoing(
        type: CallType.audio,
        target: const CallTarget.random(),
      );
      await tester.pump(const Duration(seconds: 2));
      expect(h.state.phase, CallPhase.ongoing);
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
      expect(h.state.secondsRemaining, 0);
      expect(beats(), 0, reason: 'plenty of coins: no extra heartbeat');
      await tester.pump(const Duration(seconds: 8));
      expect(beats(), 0);
      h.container.dispose();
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
      h.container.dispose();
    });

    testWidgets('the server ending it for coins closes the call at once', (
      tester,
    ) async {
      final h = Harness();
      h.transport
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
      await h.controller.startOutgoing(
        type: CallType.audio,
        target: const CallTarget.random(),
      );
      await tester.pump(const Duration(seconds: 2));
      expect(h.state.phase, CallPhase.ongoing);
      await tester.pump(const Duration(milliseconds: 2100));
      expect(h.state.phase, CallPhase.ended);
      expect(h.state.endMessage, contains('coin balance ran out'));
      h.container.dispose();
    });

    testWidgets('hanging up before the horizon cancels the exhaustion timer', (
      tester,
    ) async {
      final (h, beats) = await outgoing(
        tester,
        first: billing(5, low: true),
        beat: (_) => billing(0, low: true),
      );
      h.transport.reply(
        'POST',
        '/calls/5/end',
        200,
        callBody(callJson(status: 'ended', endReason: 'hangup')),
      );
      await tester.pump(const Duration(seconds: 2));
      await h.controller.hangUp();
      expect(h.state.phase, CallPhase.ended);
      await tester.pump(const Duration(seconds: 30));
      expect(beats(), 0, reason: 'no heartbeat once the call is over');
      h.container.dispose();
    });

    testWidgets('a new call is not touched by the previous call\'s timer', (
      tester,
    ) async {
      final (h, beats) = await outgoing(
        tester,
        first: billing(5, low: true),
        beat: (_) => billing(0, low: true),
      );
      h.transport.reply(
        'POST',
        '/calls/5/end',
        200,
        callBody(callJson(status: 'ended', endReason: 'hangup')),
      );
      await h.controller.hangUp();
      h.controller.reset();
      h.transport
        ..reply(
          'POST',
          '/calls',
          201,
          sessionBody(callJson(id: 6, type: 'audio')),
        )
        ..reply('GET', '/calls/6', 200, callBody(callJson(id: 6)));
      await h.controller.startOutgoing(
        type: CallType.audio,
        target: const CallTarget.random(),
      );
      expect(h.state.call?.id, 6);
      await tester.pump(const Duration(seconds: 10));
      expect(beats(), 0, reason: 'the old horizon timer must not fire');
      expect(h.state.call?.id, 6);
      expect(h.state.phase, isNot(CallPhase.ended));
      h.container.dispose();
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
      expect(h.state.lowBalance, isFalse);
      await tester.pump(const Duration(seconds: 10));
      expect(beats(), 1, reason: 'funded again: no early checks');
      expect(h.state.phase, CallPhase.ongoing);
      h.container.dispose();
    });

    testWidgets('a callee never fires it', (tester) async {
      final h = Harness(profileType: 'girl');
      var beats = 0;
      h.transport.on('POST', '/calls/5/heartbeat', (_) {
        beats++;
        return jsonResponse(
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
      await h.acceptCall();
      await tester.pump(const Duration(seconds: 14));
      expect(beats, 0);
      h.container.dispose();
    });
  });

  testWidgets('speaker starts on for video, off for audio, and toggles', (
    tester,
  ) async {
    final video = Harness(profileType: 'girl');
    video.transport.reply(
      'POST',
      '/calls/5/heartbeat',
      200,
      callBody(callJson(status: 'ongoing')),
    );
    await video.acceptCall();
    expect(video.state.speakerOn, isTrue);
    await video.controller.toggleSpeaker();
    expect(video.state.speakerOn, isFalse);
    expect(video.rtc.speakerOn, isFalse);
    await video.controller.toggleSpeaker();
    expect(video.state.speakerOn, isTrue);
    expect(video.rtc.speakerOn, isTrue);
    video.container.dispose();

    final audio = Harness(profileType: 'girl');
    audio.transport.reply(
      'POST',
      '/calls/5/heartbeat',
      200,
      callBody(callJson(status: 'ongoing', type: 'audio')),
    );
    await audio.acceptCall(type: 'audio');
    expect(audio.state.speakerOn, isFalse);
    await audio.controller.toggleSpeaker();
    expect(audio.rtc.speakerOn, isTrue);
    audio.container.dispose();
  });

  group('background service (F7)', () {
    testWidgets('starts when the join begins and stops when the call ends', (
      tester,
    ) async {
      final h = Harness();
      h.transport
        ..reply('POST', '/calls', 201, sessionBody(callJson(type: 'audio')))
        ..reply('GET', '/calls/5', 200, callBody(callJson()))
        ..reply(
          'POST',
          '/calls/5/cancel',
          200,
          callBody(callJson(status: 'cancelled')),
        );
      await h.controller.startOutgoing(
        type: CallType.audio,
        target: const CallTarget.random(),
      );
      expect(h.background.starts, [false], reason: 'caller, audio, ringing');
      expect(h.background.stops, 0);
      await h.controller.hangUp();
      expect(h.background.stops, 1);
      h.container.dispose();
    });

    testWidgets('callee video call starts with the camera and stops on a '
        'server-ended call', (tester) async {
      final h = Harness(profileType: 'girl');
      h.transport.reply(
        'POST',
        '/calls/5/heartbeat',
        200,
        callBody(callJson(status: 'ended', endReason: 'timeout')),
      );
      await h.acceptCall();
      expect(h.background.starts, [true]);
      await tester.pump(const Duration(seconds: 15));
      expect(h.state.phase, CallPhase.ended);
      expect(h.background.stops, 1);
      h.container.dispose();
      expect(h.background.stops, 1, reason: 'not stopped twice');
    });

    testWidgets('disposing the controller stops it', (tester) async {
      final h = Harness(profileType: 'girl');
      h.transport.reply(
        'POST',
        '/calls/5/heartbeat',
        200,
        callBody(callJson(status: 'ongoing')),
      );
      await h.acceptCall();
      h.container.dispose();
      await tester.pump();
      expect(h.background.stops, 1);
    });

    testWidgets('a refused service never breaks the call', (tester) async {
      final h = Harness(profileType: 'girl');
      final broken = _ThrowingBackground();
      final container = ProviderContainer(
        overrides: [
          customerApiProvider.overrideWithValue(testApi(h.transport)),
          sessionControllerProvider.overrideWith(
            () => FixedSession(profileType: 'girl'),
          ),
          rtcEngineFactoryProvider.overrideWithValue(() => h.rtc),
          callPermissionsProvider.overrideWithValue(h.permissions),
          callBackgroundServiceProvider.overrideWithValue(broken),
          callConfigProvider.overrideWith(
            (ref) async => const CallConfig(
              enabled: true,
              appId: 'agora-app',
              heartbeatIntervalSeconds: 15,
            ),
          ),
        ],
      );
      container.listen(activeCallProvider, (_, __) {});
      h.transport
        ..reply(
          'POST',
          '/calls/5/accept',
          200,
          sessionBody(callJson(status: 'ongoing', direction: 'incoming')),
        )
        ..reply(
          'POST',
          '/calls/5/end',
          200,
          callBody(callJson(status: 'ended')),
        );
      final controller = container.read(activeCallProvider.notifier);
      await controller.acceptIncoming(
        CallPayload.fromJson(callJson(direction: 'incoming')),
      );
      expect(
        container.read(activeCallProvider).phase,
        CallPhase.ongoing,
        reason: 'the call continues',
      );
      expect(h.rtc.joined, isTrue);
      await controller.hangUp();
      expect(container.read(activeCallProvider).phase, CallPhase.ended);
      container.dispose();
      h.container.dispose();
    });
  });

  testWidgets('mute, camera and flip drive the engine', (tester) async {
    final h = Harness(profileType: 'girl');
    h.transport.reply(
      'POST',
      '/calls/5/heartbeat',
      200,
      callBody(callJson(status: 'ongoing')),
    );
    await h.acceptCall();
    await h.controller.toggleMute();
    expect(h.state.muted, isTrue);
    expect(h.rtc.muted, isTrue);
    await h.controller.toggleMute();
    expect(h.rtc.muted, isFalse);
    await h.controller.toggleCamera();
    expect(h.state.cameraOff, isTrue);
    expect(h.rtc.cameraOff, isTrue);
    await h.controller.switchCamera();
    expect(h.rtc.switches, 1);
    h.container.dispose();
  });

  testWidgets('disposing the controller releases the engine', (tester) async {
    final h = Harness(profileType: 'girl');
    h.transport.reply(
      'POST',
      '/calls/5/heartbeat',
      200,
      callBody(callJson(status: 'ongoing')),
    );
    await h.acceptCall();
    h.container.dispose();
    await tester.pump();
    expect(h.rtc.released, isTrue);
  });

  group('incoming calls', () {
    testWidgets('girl accounts poll every 3 seconds and can accept', (
      tester,
    ) async {
      final h = Harness(profileType: 'girl');
      var polls = 0;
      h.transport.on('GET', '/calls/incoming', (_) {
        polls++;
        return jsonResponse(200, {'data': callJson(direction: 'incoming')});
      });
      h.container.listen(incomingCallProvider, (_, __) {});
      await tester.pump();
      expect(polls, 1);
      expect(h.container.read(incomingCallProvider)?.peer.name, 'Ananya');

      await tester.pump(const Duration(seconds: 3));
      expect(polls, 2);

      h.transport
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
      await h.container.read(incomingCallProvider.notifier).accept();
      expect(h.container.read(incomingCallProvider), isNull);
      expect(h.state.phase, CallPhase.ongoing);
      expect(h.permissions.requested, [true]);

      // No more polling while a call is live.
      final before = polls;
      await tester.pump(const Duration(seconds: 9));
      expect(polls, before);
      h.container.dispose();
    });

    testWidgets('declining rejects on the server and does not resurface', (
      tester,
    ) async {
      final h = Harness(profileType: 'girl');
      h.transport
        ..reply('GET', '/calls/incoming', 200, {
          'data': callJson(direction: 'incoming'),
        })
        ..reply(
          'POST',
          '/calls/5/reject',
          200,
          callBody(callJson(status: 'rejected')),
        );
      h.container.listen(incomingCallProvider, (_, __) {});
      await tester.pump();
      expect(h.container.read(incomingCallProvider), isNotNull);
      await h.container.read(incomingCallProvider.notifier).decline();
      expect(h.transport.sent('POST', '/calls/5/reject'), hasLength(1));
      expect(h.container.read(incomingCallProvider), isNull);
      await tester.pump(const Duration(seconds: 3));
      expect(h.container.read(incomingCallProvider), isNull);
      h.container.dispose();
    });

    testWidgets(
      'polling pauses in the background and resumes in the foreground',
      (tester) async {
        final h = Harness(profileType: 'girl');
        var polls = 0;
        h.transport.on('GET', '/calls/incoming', (_) {
          polls++;
          return jsonResponse(200, {'data': null});
        });
        h.container.listen(incomingCallProvider, (_, __) {});
        await tester.pump();
        expect(polls, 1);
        h.container.read(appForegroundProvider.notifier).state = false;
        await tester.pump(const Duration(seconds: 12));
        expect(polls, 1, reason: 'no polling while backgrounded');
        h.container.read(appForegroundProvider.notifier).state = true;
        await tester.pump();
        await tester.pump(const Duration(seconds: 3));
        expect(polls, greaterThanOrEqualTo(3));
        h.container.dispose();
      },
    );

    testWidgets('boy accounts never poll for incoming calls', (tester) async {
      final h = Harness();
      h.transport.reply('GET', '/calls/incoming', 200, {'data': null});
      h.container.listen(incomingCallProvider, (_, __) {});
      await tester.pump(const Duration(seconds: 9));
      expect(h.transport.sent('GET', '/calls/incoming'), isEmpty);
      h.container.dispose();
    });
  });
}
