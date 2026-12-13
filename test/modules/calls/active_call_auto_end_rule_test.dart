// Owner rule: a connected call may only end automatically when the boy has no
// coin balance for the next minute, or on genuine connection loss. Nothing
// else (token renewal, transient reconnecting, failed heartbeats) may end a
// funded call. These tests drive the real ActiveCallBloc over a fake server
// that models the backend's prepaid minutes: minute n+1 is funded 40 s before
// it starts (agora.billing_lookahead) and every RTC token ends at funded_until.
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/calls/domain/services/rtc_engine.dart';

import '../../fakes/calls/call_harness.dart';
import '../../fakes/core/fake_http_adapter.dart';

/// Simulated seconds since the start of the test. The bloc's clock reads it.
final _t0 = DateTime.utc(2026, 11, 19, 10, 0, 0);

/// The call is answered at the second ring poll.
const _answeredAt = 4;

String _iso(int seconds) =>
    _t0.add(Duration(seconds: seconds)).toIso8601String();

/// Server model of `funded_until` (seconds after t0) for a boy who can pay for
/// every minute: the next minute is prepaid once it is within 40 s.
int _funded(int sim) {
  final elapsed = sim - _answeredAt;
  final minutes = ((elapsed + 40) / 60).ceil();
  return _answeredAt + 60 * (minutes < 1 ? 1 : minutes);
}

Map<String, Object?> _billing(int sim, {int? fundedUntil, int balance = 5000}) {
  final until = fundedUntil ?? _funded(sim);
  return {
    'balance': balance,
    'funded_until': _iso(until),
    'seconds_remaining': until - sim,
    'low_balance': false,
  };
}

class _Sim {
  _Sim(this.tester) {
    h = CallHarness(now: () => _t0.add(Duration(seconds: sim)));
  }

  final WidgetTester tester;
  late final CallHarness h;
  int sim = 0;

  /// Expiry (seconds after t0) of the newest token the server handed out.
  int tokenExpiry = 0;
  int beats = 0;
  int tokenRequests = 0;

  /// Heartbeat answer; override to model an outage or a server-side end.
  FakeResponse Function(int sim)? beatOverride;

  Future<void> start() async {
    h.api
      ..reply('POST', '/calls', 201, {
        'data': {'call': callJson(), 'rtc': null},
      })
      ..reply(
        'POST',
        '/calls/5/end',
        200,
        callBody(callJson(status: 'ended', endReason: 'hangup')),
      );
    var polls = 0;
    h.api.on('GET', '/calls/5', (_) {
      polls++;
      return FakeResponse.json(
        200,
        callBody(
          callJson(
            status: polls < 2 ? 'ringing' : 'ongoing',
            billing: _billing(sim),
          ),
        ),
      );
    });
    h.api.on('POST', '/calls/5/heartbeat', (_) {
      beats++;
      final override = beatOverride;
      if (override != null) return override(sim);
      return FakeResponse.json(
        200,
        callBody(callJson(status: 'ongoing', billing: _billing(sim))),
      );
    });
    h.api.on('POST', '/calls/5/token', (_) {
      tokenRequests++;
      tokenExpiry = _funded(sim);
      return FakeResponse.json(200, {
        'data': {
          'call': callJson(status: 'ongoing', billing: _billing(sim)),
          'rtc': {
            ...rtcJson('tok$tokenRequests'),
            'expires_at': _iso(tokenExpiry),
          },
        },
      });
    });
    await h.placeCall(tester);
    await advance(4);
    expect(h.phase, CallPhase.ongoing);
    expect(tokenRequests, 1, reason: 'credentials fetched once answered');
  }

  /// Advances one fake second at a time so every timer fires in order.
  Future<void> advance(int seconds, {void Function()? each}) async {
    for (var i = 0; i < seconds; i++) {
      sim++;
      await tester.pump(const Duration(seconds: 1));
      each?.call();
    }
  }

  void expectAlive(String when) {
    expect(h.phase, CallPhase.ongoing, reason: 'call must still run $when');
    expect(h.api.sent('POST', '/calls/5/end'), isEmpty, reason: when);
    expect(h.rtc.left, isFalse, reason: when);
  }
}

void main() {
  testWidgets('a funded call with heartbeats and a server that extends '
      'funded_until runs ten minutes and renews the token before every '
      'expiry', (tester) async {
    final s = _Sim(tester);
    await s.start();
    var minTokenLead = 1 << 30;

    await s.advance(
      600,
      each: () {
        s.expectAlive('at +${s.sim}s');
        final lead = s.tokenExpiry - s.sim;
        expect(
          lead,
          greaterThan(0),
          reason: 'the media token expired at +${s.sim}s (Agora would kick)',
        );
        if (lead < minTokenLead) minTokenLead = lead;
      },
    );

    expect(s.beats, greaterThanOrEqualTo(39), reason: 'one beat per 15 s');
    expect(s.tokenRequests, greaterThanOrEqualTo(10));
    expect(
      minTokenLead,
      greaterThanOrEqualTo(10),
      reason: 'renewal must leave a safety margin before the expiry',
    );
    expect(s.h.rtc.renewedTokens, isNotEmpty);
    expect(s.h.api.sent('GET', '/calls/5'), hasLength(2), reason: 'ring polls');
    await s.h.close(tester);
  });

  testWidgets('the same ten minutes also hold when Agora reports '
      'token-will-expire 30 s before every expiry', (tester) async {
    final s = _Sim(tester);
    await s.start();

    await s.advance(
      600,
      each: () {
        if (s.tokenExpiry - s.sim == 30) {
          s.h.rtc.emit(const RtcTokenWillExpire());
        }
        s.expectAlive('at +${s.sim}s');
        expect(s.tokenExpiry - s.sim, greaterThan(0), reason: '+${s.sim}s');
      },
    );

    await s.h.close(tester);
  });

  testWidgets('heartbeat outages shorter than the server limit never end the '
      'call from the app', (tester) async {
    final s = _Sim(tester);
    await s.start();
    // Five failed heartbeats in a row (75 s of 503 and timeouts): the app
    // only retries, the server decides with its own 60 s rule.
    s.beatOverride = (sim) => sim < 90
        ? FakeResponse.json(503, {'message': 'down'})
        : FakeResponse.json(
            200,
            callBody(callJson(status: 'ongoing', billing: _billing(sim))),
          );

    await s.advance(150, each: () => s.expectAlive('at +${s.sim}s'));
    await s.h.close(tester);
  });

  testWidgets('a transient link loss and a peer drop that recovers inside the '
      'grace never end the call, across minute boundaries', (tester) async {
    final s = _Sim(tester);
    await s.start();
    s.h.rtc.emit(const RtcRemoteJoined(9));
    await tester.pump(tick);

    // Own link reconnecting for 25 s, then connected again.
    s.h.rtc.emit(const RtcLinkChanged(RtcLinkState.reconnecting));
    await s.advance(25, each: () => s.expectAlive('own reconnecting'));
    expect(s.h.live.reconnecting, isTrue);
    s.h.rtc.emit(const RtcLinkChanged(RtcLinkState.connected));
    await tester.pump(tick);
    expect(s.h.live.reconnecting, isFalse);

    // Peer dropped (Agora timeout) and back within the 20 s grace, twice:
    // once before and once right after a minute boundary.
    for (final waitBefore in [10, 28]) {
      await s.advance(waitBefore, each: () => s.expectAlive('quiet period'));
      s.h.rtc.emit(const RtcRemoteOffline(9, dropped: true));
      await s.advance(15, each: () => s.expectAlive('peer dropped < grace'));
      expect(s.h.live.reconnecting, isTrue);
      s.h.rtc.emit(const RtcRemoteJoined(9));
      await tester.pump(tick);
      expect(s.h.live.reconnecting, isFalse);
    }

    await s.advance(
      90,
      each: () {
        s.expectAlive('after the recoveries');
        expect(s.tokenExpiry - s.sim, greaterThan(0));
      },
    );
    expect(
      s.h.api.sent('GET', '/calls/5'),
      hasLength(2),
      reason: 'ring polls only',
    );
    await s.h.close(tester);
  });

  testWidgets('the app ends the call with the balance reason the server '
      'reports, shows it and sends nothing to the server', (tester) async {
    final s = _Sim(tester);
    await s.start();
    s.beatOverride = (sim) => sim < 80
        ? FakeResponse.json(
            200,
            callBody(
              callJson(
                status: 'ongoing',
                billing: _billing(sim, fundedUntil: _answeredAt + 60),
              ),
            ),
          )
        : FakeResponse.json(
            200,
            callBody(
              callJson(status: 'ended', endReason: 'insufficient_balance'),
            ),
          );

    await s.advance(75, each: () => s.expectAlive('before the server ends it'));
    await s.advance(20);

    expect(s.h.phase, CallPhase.ended);
    expect(endMessageOf(s.h.state), contains('balance ran out'));
    expect(s.h.api.sent('POST', '/calls/5/end'), isEmpty);
    expect(s.h.rtc.left, isTrue);
    await s.h.close(tester);
  });

  testWidgets('the host sees a neutral ended message, not the boy\'s balance '
      'wording, when the server ends for balance', (tester) async {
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
        callBody(
          callJson(
            status: 'ended',
            direction: 'incoming',
            endReason: 'insufficient_balance',
          ),
        ),
      );
    await h.acceptCall(tester);
    await tester.pump(const Duration(seconds: 16));

    expect(h.phase, CallPhase.ended);
    expect(endMessageOf(h.state), isNot(contains('balance ran out')));
    expect(h.api.sent('POST', '/calls/5/end'), isEmpty);
    await h.close(tester);
  });

  testWidgets('a 401 on a heartbeat (signed out or suspended member) is an '
      'explicit session end, shown as such', (tester) async {
    final s = _Sim(tester);
    await s.start();
    s.beatOverride = (_) =>
        FakeResponse.json(401, {'message': 'Unauthenticated.'});

    await s.advance(16);

    expect(s.h.phase, CallPhase.ended);
    await s.h.close(tester);
  });
}
