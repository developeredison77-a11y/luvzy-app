// In-call gifts on ActiveCallBloc: events, guards, failures, notices from
// server changes, the request expiry timer and idempotency keys.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_gift.dart';
import 'package:luvzy_app/modules/calls/domain/entities/gift_catalog_item.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_event.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_state.dart';

import '../../fakes/calls/call_harness.dart';
import '../../fakes/core/fake_http_adapter.dart';

const _callerOptions = {
  'can_send': true,
  'max_sendable': 400,
  'reserve_coins': 100,
};
const _calleeOptions = {'can_request': true, 'cooldown_until': null};

// Catalog gifts as the default fake catalog lists them.
const _ring = GiftCatalogItem(
  id: 3,
  code: 'ring',
  name: 'Ring',
  coinPrice: 100,
);
const _bouquet = GiftCatalogItem(
  id: 2,
  code: 'bouquet',
  name: 'Bouquet',
  coinPrice: 10,
);
const _crown = GiftCatalogItem(
  id: 4,
  code: 'crown',
  name: 'Crown',
  coinPrice: 500,
);

/// A pending request for the Ring (100 coins) unless told otherwise.
Map<String, Object?> _request({
  int id = 7,
  int coins = 100,
  bool mine = false,
  int expiresIn = 60,
}) => giftRequestJson(
  id: id,
  coins: coins,
  mine: mine,
  expiresInSeconds: expiresIn,
);

/// An ongoing call from the member's side.
Map<String, Object?> _json({
  required bool callee,
  int sent = 0,
  int received = 0,
  Map<String, Object?>? request,
  Map<String, Object?>? latest,
  int talk = 600,
}) => callJson(
  status: 'ongoing',
  direction: callee ? 'incoming' : 'outgoing',
  billing: callee ? null : billing(120, talk: talk),
  gifts: callee
      ? {'coins_received': received, if (latest != null) 'latest': latest}
      : {'coins_sent': sent, if (latest != null) 'latest': latest},
  giftOptions: callee ? _calleeOptions : _callerOptions,
  giftRequest: request,
);

/// A running call whose server view is [current].
class _Rig {
  _Rig(this.h, this.current);

  final CallHarness h;
  Map<String, Object?> current;

  /// What heartbeats answer, when it should differ from [current].
  Map<String, Object?>? heartbeatCall;
  int gets = 0;

  ActiveCallLive get live => h.live;
  CallGiftPanel get gift => h.live.gift;

  /// The server changes [current]; the realtime nudge reaches the bloc.
  Future<void> serverChanges(
    WidgetTester tester,
    Map<String, Object?> next,
  ) async {
    current = next;
    h.serverChanged();
    await tester.pump(const Duration(seconds: 2));
  }
}

void _serve(_Rig rig) {
  rig.h.api
    ..on('GET', '/calls/5', (_) {
      rig.gets++;
      return FakeResponse.json(200, callBody(rig.current));
    })
    ..on(
      'POST',
      '/calls/5/heartbeat',
      (_) => FakeResponse.json(200, callBody(rig.heartbeatCall ?? rig.current)),
    );
}

Future<_Rig> _caller(
  WidgetTester tester, {
  Map<String, Object?>? first,
  DateTime Function()? now,
}) async {
  final h = CallHarness(now: now);
  final rig = _Rig(h, first ?? _json(callee: false));
  h.api.reply('POST', '/calls', 201, sessionBody(callJson()));
  _serve(rig);
  await h.placeCall(tester);
  await tester.pump(const Duration(seconds: 2));
  expect(h.phase, CallPhase.ongoing);
  return rig;
}

Future<_Rig> _callee(
  WidgetTester tester, {
  Map<String, Object?>? first,
  DateTime Function()? now,
}) async {
  final h = CallHarness(role: 'girl', now: now);
  final rig = _Rig(h, first ?? _json(callee: true));
  _serve(rig);
  h.api.reply('POST', '/calls/5/accept', 200, sessionBody(rig.current));
  h.bloc.add(IncomingCallAcceptRequested(callRecord(rig.current)));
  await tester.pump(tick);
  expect(h.phase, CallPhase.ongoing);
  return rig;
}

Future<void> _settle(WidgetTester tester) => tester.pump(tick);

void main() {
  group('caller', () {
    testWidgets('send: posts gift_id, price and a key, notices "sent", billing '
        'follows the response', (tester) async {
      final rig = await _caller(tester);
      expect(rig.live.talkSecondsRemaining, 600);
      rig.h.api.reply(
        'POST',
        '/calls/5/gifts',
        201,
        callBody(_json(callee: false, sent: 100, talk: 480)),
      );

      rig.h.bloc.add(const CallGiftSendRequested(_ring));
      await _settle(tester);

      expect(rig.h.api.sent('POST', '/calls/5/gifts').single.json, {
        'gift_id': 3,
        'expected_coins': 100,
        'idempotency_key': 'key-1',
      });
      expect(rig.gift.busy, CallGiftBusy.none);
      expect(rig.gift.notice, CallGiftNotice.sent);
      expect(rig.gift.noticeCoins, 100);
      expect(
        rig.gift.noticeGift,
        const CallGiftInfo(giftId: 3, name: 'Ring', coins: 100),
      );
      expect(rig.gift.noticeSeq, 1);
      expect(rig.gift.summary?.coinsSent, 100);
      expect(rig.gift.options?.maxSendable, 400);
      expect(rig.live.talkSecondsRemaining, 480);
      await rig.h.close(tester);
    });

    testWidgets('accept: posts only the key, the request clears and the asked '
        'gift is noticed', (tester) async {
      final rig = await _caller(
        tester,
        first: _json(callee: false, request: _request()),
      );
      rig.h.api.reply(
        'POST',
        '/calls/5/gift-requests/7/accept',
        200,
        callBody(_json(callee: false, sent: 100)),
      );

      rig.h.bloc.add(const CallGiftRequestAccepted(7));
      await _settle(tester);

      expect(
        rig.h.api.sent('POST', '/calls/5/gift-requests/7/accept').single.json,
        {'idempotency_key': 'key-1'},
      );
      expect(rig.gift.request, isNull);
      expect(rig.gift.notice, CallGiftNotice.sent);
      expect(rig.gift.noticeCoins, 100);
      expect(rig.gift.noticeGift?.name, 'Ring');
      await rig.h.close(tester);
    });

    testWidgets('decline: posts, clears the request, confirms it once', (
      tester,
    ) async {
      final rig = await _caller(
        tester,
        first: _json(callee: false, request: _request()),
      );
      rig.h.api.reply(
        'POST',
        '/calls/5/gift-requests/7/decline',
        200,
        callBody(_json(callee: false)),
      );

      final seq = rig.gift.noticeSeq;
      rig.h.bloc.add(const CallGiftRequestDeclined(7));
      await _settle(tester);

      expect(
        rig.h.api.sent('POST', '/calls/5/gift-requests/7/decline'),
        hasLength(1),
      );
      expect(rig.gift.request, isNull);
      expect(rig.gift.busy, CallGiftBusy.none);
      expect(rig.gift.notice, CallGiftNotice.youDeclined);
      expect(rig.gift.noticeSeq, seq + 1);
      await rig.h.close(tester);
    });

    testWidgets('roles: the caller cannot request or cancel', (tester) async {
      final rig = await _caller(tester);
      rig.h.bloc
        ..add(const CallGiftRequestSubmitted(_ring))
        ..add(const CallGiftRequestCancelled(7));
      await _settle(tester);
      expect(rig.h.api.sent('POST', '/calls/5/gift-requests'), isEmpty);
      expect(
        rig.h.api.sent('POST', '/calls/5/gift-requests/7/cancel'),
        isEmpty,
      );
      await rig.h.close(tester);
    });

    testWidgets('a gift while the call is only ringing is ignored', (
      tester,
    ) async {
      final h = CallHarness();
      h.api.reply('POST', '/calls', 201, sessionBody(callJson()));
      h.api.reply('GET', '/calls/5', 200, callBody(callJson()));
      await h.placeCall(tester);
      expect(h.phase, CallPhase.ringing);
      h.bloc.add(const CallGiftSendRequested(_ring));
      await _settle(tester);
      expect(h.api.sent('POST', '/calls/5/gifts'), isEmpty);
      await h.close(tester);
    });

    testWidgets('busy: a second gift event is ignored while one runs', (
      tester,
    ) async {
      final rig = await _caller(tester);
      rig.h.api
        ..reply(
          'POST',
          '/calls/5/gifts',
          201,
          callBody(_json(callee: false, sent: 100)),
        )
        ..hold('/calls/5/gifts');

      rig.h.bloc.add(const CallGiftSendRequested(_ring));
      await _settle(tester);
      expect(rig.gift.busy, CallGiftBusy.sending);
      rig.h.bloc
        ..add(const CallGiftSendRequested(_ring))
        ..add(const CallGiftRequestDeclined(7));
      await _settle(tester);
      rig.h.api.release('/calls/5/gifts');
      await _settle(tester);

      expect(rig.h.api.sent('POST', '/calls/5/gifts'), hasLength(1));
      expect(
        rig.h.api.sent('POST', '/calls/5/gift-requests/7/decline'),
        isEmpty,
      );
      expect(rig.gift.busy, CallGiftBusy.none);
      await rig.h.close(tester);
    });
  });

  group('callee', () {
    testWidgets('submit: her request shows; cancel clears it quietly', (
      tester,
    ) async {
      final rig = await _callee(tester);
      rig.h.api.reply(
        'POST',
        '/calls/5/gift-requests',
        201,
        callBody(_json(callee: true, request: _request(mine: true))),
      );

      rig.h.bloc.add(const CallGiftRequestSubmitted(_ring));
      await _settle(tester);

      expect(rig.h.api.sent('POST', '/calls/5/gift-requests').single.json, {
        'gift_id': 3,
      });
      expect(rig.gift.request?.mine, isTrue);
      expect(rig.gift.busy, CallGiftBusy.none);
      // The accepted request is confirmed once.
      expect(rig.gift.notice, CallGiftNotice.requested);
      expect(rig.gift.noticeSeq, 1);

      rig.h.api.reply(
        'POST',
        '/calls/5/gift-requests/7/cancel',
        200,
        callBody(_json(callee: true)),
      );
      rig.h.bloc.add(const CallGiftRequestCancelled(7));
      await _settle(tester);

      expect(rig.gift.request, isNull);
      // Her own cancel is confirmed, never reported as declined or expired.
      expect(rig.gift.notice, CallGiftNotice.cancelled);
      expect(rig.gift.noticeSeq, 2);
      await rig.h.close(tester);
    });

    testWidgets('roles: the callee cannot send, accept or decline', (
      tester,
    ) async {
      final rig = await _callee(tester);
      rig.h.bloc
        ..add(const CallGiftSendRequested(_ring))
        ..add(const CallGiftRequestAccepted(7))
        ..add(const CallGiftRequestDeclined(7));
      await _settle(tester);
      expect(rig.h.api.sent('POST', '/calls/5/gifts'), isEmpty);
      expect(
        rig.h.api.requests.where(
          (r) => r.method == 'POST' && r.path.contains('/gift'),
        ),
        isEmpty,
      );
      await rig.h.close(tester);
    });

    testWidgets('a gift received arrives with a server change', (tester) async {
      final rig = await _callee(tester);
      await rig.serverChanges(tester, _json(callee: true, received: 300));
      expect(rig.gift.notice, CallGiftNotice.received);
      expect(rig.gift.noticeCoins, 300);
      expect(rig.gift.summary?.coinsReceived, 300);

      await rig.serverChanges(tester, _json(callee: true, received: 400));
      expect(rig.gift.noticeCoins, 100);
      expect(rig.gift.noticeSeq, 2);
      await rig.h.close(tester);
    });

    testWidgets('the action notice wins over one raised by the same update', (
      tester,
    ) async {
      final rig = await _callee(tester);
      // The answer to her request also carries a gift she received.
      rig.h.api.reply(
        'POST',
        '/calls/5/gift-requests',
        201,
        callBody(
          _json(callee: true, request: _request(mine: true), received: 300),
        ),
      );
      rig.h.bloc.add(const CallGiftRequestSubmitted(_ring));
      await _settle(tester);

      expect(rig.gift.notice, CallGiftNotice.requested);
      // The gift itself still shows in the summary.
      expect(rig.gift.summary?.coinsReceived, 300);
      await rig.h.close(tester);
    });

    testWidgets('her request vanishing early is a decline', (tester) async {
      final rig = await _callee(tester);
      rig.h.api.reply(
        'POST',
        '/calls/5/gift-requests',
        201,
        callBody(_json(callee: true, request: _request(mine: true))),
      );
      rig.h.bloc.add(const CallGiftRequestSubmitted(_ring));
      await _settle(tester);

      await rig.serverChanges(tester, _json(callee: true));

      expect(rig.gift.request, isNull);
      expect(rig.gift.notice, CallGiftNotice.declined);
      expect(rig.gift.noticeCoins, 100);
      await rig.h.close(tester);
    });

    testWidgets('her request vanishing at its deadline is an expiry', (
      tester,
    ) async {
      final rig = await _callee(tester);
      rig.h.api.reply(
        'POST',
        '/calls/5/gift-requests',
        201,
        callBody(
          _json(callee: true, request: _request(mine: true, expiresIn: 10)),
        ),
      );
      rig.h.bloc.add(const CallGiftRequestSubmitted(_ring));
      await _settle(tester);
      await tester.pump(const Duration(seconds: 9));

      await rig.serverChanges(tester, _json(callee: true));

      expect(rig.gift.notice, CallGiftNotice.expired);
      await rig.h.close(tester);
    });

    testWidgets('her request accepted is a receipt, not a decline', (
      tester,
    ) async {
      final rig = await _callee(
        tester,
        first: _json(callee: true, request: _request(mine: true)),
      );
      await rig.serverChanges(tester, rig.current);
      await rig.serverChanges(tester, _json(callee: true, received: 300));
      expect(rig.gift.notice, CallGiftNotice.received);
      await rig.h.close(tester);
    });

    testWidgets('expiry timer: hides her request, notices, refetches', (
      tester,
    ) async {
      final rig = await _callee(
        tester,
        first: _json(callee: true, request: _request(mine: true, expiresIn: 5)),
      );
      await rig.serverChanges(tester, rig.current);
      expect(rig.gift.request?.id, 7);
      final before = rig.gets;
      // The server drops it at the same moment.
      rig.current = _json(callee: true);

      await tester.pump(const Duration(seconds: 5));

      expect(rig.gift.request, isNull);
      expect(rig.gift.notice, CallGiftNotice.expired);
      expect(rig.gift.noticeCoins, 100);
      expect(rig.gift.noticeSeq, 1);
      expect(rig.gets, greaterThan(before));
      await rig.h.close(tester);
    });
  });

  group('incoming request', () {
    testWidgets('a new request from her is announced once', (tester) async {
      final rig = await _caller(tester);
      final withRequest = _json(callee: false, request: _request());

      await rig.serverChanges(tester, withRequest);
      expect(rig.gift.request?.id, 7);
      expect(rig.gift.notice, CallGiftNotice.incomingRequest);
      expect(rig.gift.noticeCoins, 100);
      expect(rig.gift.noticeGift?.name, 'Ring');
      expect(rig.gift.noticeSeq, 1);

      await rig.serverChanges(tester, withRequest);
      expect(rig.gift.noticeSeq, 1, reason: 'same request, no new notice');

      await rig.serverChanges(tester, _json(callee: false));
      expect(rig.gift.request, isNull);
      expect(rig.gift.noticeSeq, 1, reason: 'the caller gets no vanish notice');
      await rig.h.close(tester);
    });

    testWidgets('the expiry timer hides the request for the caller quietly', (
      tester,
    ) async {
      final rig = await _caller(tester);
      await rig.serverChanges(
        tester,
        _json(callee: false, request: _request(expiresIn: 5)),
      );
      expect(rig.gift.noticeSeq, 1);
      rig.current = _json(callee: false);

      await tester.pump(const Duration(seconds: 5));

      expect(rig.gift.request, isNull);
      expect(rig.gift.noticeSeq, 1);
      await rig.h.close(tester);
    });

    testWidgets('billing from a server change updates the talk time', (
      tester,
    ) async {
      final rig = await _caller(tester);
      await rig.serverChanges(tester, _json(callee: false, talk: 900));
      expect(rig.live.talkSecondsRemaining, inInclusiveRange(895, 900));
      expect(rig.h.phase, CallPhase.ongoing);
      await rig.h.close(tester);
    });

    testWidgets('a server change that ended the call still ends it', (
      tester,
    ) async {
      final rig = await _caller(tester);
      await rig.serverChanges(
        tester,
        callJson(status: 'ended', endReason: 'hangup'),
      );
      expect(rig.h.phase, CallPhase.ended);
      await rig.h.close(tester);
    });
  });

  group('failures', () {
    for (final (status, kind) in [
      (422, FailureKind.validation),
      (409, FailureKind.conflict),
      (429, FailureKind.rateLimited),
    ]) {
      testWidgets('$status: message and seq are set and the call is '
          'refetched', (tester) async {
        final rig = await _caller(tester);
        rig.h.api.reply('POST', '/calls/5/gifts', status, {
          'message': 'Not now.',
          'errors': {
            'gift_id': ['Not now.'],
          },
        });
        final before = rig.gets;
        rig.current = _json(callee: false, talk: 300);

        rig.h.bloc.add(const CallGiftSendRequested(_crown));
        await _settle(tester);

        expect(rig.gift.failureSeq, 1);
        expect(rig.gift.failureMessage, 'Not now.');
        expect(rig.gift.failureKind, kind);
        expect(rig.gift.busy, CallGiftBusy.none);
        expect(rig.gets, before + 1);
        expect(rig.live.talkSecondsRemaining, 300);
        await rig.h.close(tester);
      });
    }

    testWidgets('a 422 cap refusal shows the server message and refetches '
        'the cap numbers', (tester) async {
      final rig = await _caller(tester);
      const message = 'Daily gift limit reached. Resets at midnight (IST).';
      rig.h.api.reply('POST', '/calls/5/gifts', 422, {
        'message': message,
        'errors': {
          'gift_id': [message],
        },
      });
      final before = rig.gets;
      rig.current = callJson(
        status: 'ongoing',
        direction: 'outgoing',
        billing: billing(120),
        gifts: {'coins_sent': 0},
        giftOptions: {
          ..._callerOptions,
          'can_send': false,
          'max_sendable': 0,
          'limit': 'call_cap',
          'call_gifts_remaining': 0,
        },
      );

      rig.h.bloc.add(const CallGiftSendRequested(_crown));
      await _settle(tester);

      expect(rig.gift.failureSeq, 1);
      expect(rig.gift.failureMessage, message);
      expect(rig.gift.failureKind, FailureKind.validation);
      expect(rig.gift.busy, CallGiftBusy.none);
      expect(rig.gets, before + 1);
      expect(rig.gift.options?.limit, CallGiftLimit.callCap);
      expect(rig.gift.options?.canSend, isFalse);
      expect(rig.gift.options?.callGiftsRemaining, 0);
      await rig.h.close(tester);
    });

    testWidgets('a lost connection fails without a refetch', (tester) async {
      final rig = await _caller(tester);
      rig.h.api.on(
        'POST',
        '/calls/5/gifts',
        (_) => throw const SocketException('down'),
      );
      final before = rig.gets;

      rig.h.bloc.add(const CallGiftSendRequested(_ring));
      await _settle(tester);

      expect(rig.gift.failureSeq, 1);
      expect(rig.gift.failureKind, FailureKind.network);
      expect(rig.gets, before);
      await rig.h.close(tester);
    });
  });

  group('idempotency keys', () {
    testWidgets('reused after a network failure, new after a success or a '
        'refusal', (tester) async {
      final rig = await _caller(tester);
      final api = rig.h.api;
      api.on(
        'POST',
        '/calls/5/gifts',
        (_) => throw const SocketException('down'),
      );

      rig.h.bloc.add(const CallGiftSendRequested(_ring));
      await _settle(tester);
      rig.h.bloc.add(const CallGiftSendRequested(_ring));
      await _settle(tester);
      expect(
        api
            .sent('POST', '/calls/5/gifts')
            .map((r) => r.json['idempotency_key']),
        ['key-1', 'key-1'],
      );

      api.reply(
        'POST',
        '/calls/5/gifts',
        201,
        callBody(_json(callee: false, sent: 100)),
      );
      rig.h.bloc.add(const CallGiftSendRequested(_ring));
      await _settle(tester);
      expect(
        api.sent('POST', '/calls/5/gifts').last.json['idempotency_key'],
        'key-1',
      );

      api.reply('POST', '/calls/5/gifts', 422, {'message': 'Too much.'});
      rig.h.bloc.add(const CallGiftSendRequested(_ring));
      await _settle(tester);
      expect(
        api.sent('POST', '/calls/5/gifts').last.json['idempotency_key'],
        'key-2',
      );

      rig.h.bloc.add(const CallGiftSendRequested(_ring));
      await _settle(tester);
      expect(
        api.sent('POST', '/calls/5/gifts').last.json['idempotency_key'],
        'key-3',
      );
      expect(rig.h.giftKeyLog, ['key-1', 'key-2', 'key-3']);
      await rig.h.close(tester);
    });

    testWidgets('a different gift after a network failure gets a new key', (
      tester,
    ) async {
      final rig = await _caller(tester);
      rig.h.api.on(
        'POST',
        '/calls/5/gifts',
        (_) => throw const SocketException('down'),
      );
      rig.h.bloc.add(const CallGiftSendRequested(_ring));
      await _settle(tester);
      rig.h.bloc.add(const CallGiftSendRequested(_bouquet));
      await _settle(tester);
      expect(rig.h.giftKeyLog, ['key-1', 'key-2']);
      await rig.h.close(tester);
    });
  });

  group('gaps: lifecycle and races', () {
    testWidgets('double tap on Send in one frame posts once', (tester) async {
      final rig = await _caller(tester);
      rig.h.api
        ..reply(
          'POST',
          '/calls/5/gifts',
          201,
          callBody(_json(callee: false, sent: 100)),
        )
        ..hold('/calls/5/gifts');

      // No pump between the two taps.
      rig.h.bloc
        ..add(const CallGiftSendRequested(_ring))
        ..add(const CallGiftSendRequested(_ring));
      await _settle(tester);
      rig.h.api.release('/calls/5/gifts');
      await _settle(tester);

      expect(rig.h.api.sent('POST', '/calls/5/gifts'), hasLength(1));
      expect(rig.h.giftKeyLog, ['key-1']);
      expect(rig.gift.notice, CallGiftNotice.sent);
      expect(rig.gift.noticeSeq, 1);
      await rig.h.close(tester);
    });

    testWidgets('double Accept in one frame posts once', (tester) async {
      final rig = await _caller(
        tester,
        first: _json(callee: false, request: _request()),
      );
      rig.h.api
        ..reply(
          'POST',
          '/calls/5/gift-requests/7/accept',
          200,
          callBody(_json(callee: false, sent: 300)),
        )
        ..hold('/calls/5/gift-requests/7/accept');
      rig.h.bloc
        ..add(const CallGiftRequestAccepted(7))
        ..add(const CallGiftRequestAccepted(7));
      await _settle(tester);
      rig.h.api.release('/calls/5/gift-requests/7/accept');
      await _settle(tester);
      expect(
        rig.h.api.sent('POST', '/calls/5/gift-requests/7/accept'),
        hasLength(1),
      );
      await rig.h.close(tester);
    });

    testWidgets('after hang-up the expiry timer is cancelled: no refetch and '
        'no pending timer', (tester) async {
      final rig = await _callee(
        tester,
        first: _json(callee: true, request: _request(mine: true, expiresIn: 5)),
      );
      await rig.serverChanges(tester, rig.current);
      expect(rig.gift.request?.id, 7);
      rig.h.api.reply(
        'POST',
        '/calls/5/end',
        200,
        callBody(callJson(status: 'ended', endReason: 'hangup')),
      );

      rig.h.bloc.add(const ActiveCallHangUpRequested());
      await tester.pump(tick);
      expect(rig.h.phase, CallPhase.ended);
      final getsAtEnd = rig.gets;

      await tester.pump(const Duration(seconds: 70));

      expect(rig.gets, getsAtEnd, reason: 'the expiry timer must not fire');
      expect(rig.h.phase, CallPhase.ended);
      await rig.h.close(tester);
    });

    testWidgets('gift events after the call ended are ignored', (tester) async {
      final rig = await _caller(tester);
      rig.h.api.reply(
        'POST',
        '/calls/5/end',
        200,
        callBody(callJson(status: 'ended', endReason: 'hangup')),
      );
      rig.h.bloc.add(const ActiveCallHangUpRequested());
      await tester.pump(tick);
      expect(rig.h.phase, CallPhase.ended);

      rig.h.bloc
        ..add(const CallGiftSendRequested(_ring))
        ..add(const CallGiftRequestAccepted(7))
        ..add(const CallGiftRequestDeclined(7));
      await _settle(tester);
      expect(
        rig.h.api.requests.where(
          (r) => r.method == 'POST' && r.path.contains('/gift'),
        ),
        isEmpty,
      );
      await rig.h.close(tester);
    });

    testWidgets('a server end during a send does not resurrect the call', (
      tester,
    ) async {
      final rig = await _caller(tester);
      rig.h.api
        ..reply(
          'POST',
          '/calls/5/gifts',
          201,
          callBody(_json(callee: false, sent: 100)),
        )
        ..hold('/calls/5/gifts');
      rig.h.bloc.add(const CallGiftSendRequested(_ring));
      await _settle(tester);
      expect(rig.gift.busy, CallGiftBusy.sending);

      await rig.serverChanges(
        tester,
        callJson(status: 'ended', endReason: 'hangup'),
      );
      expect(rig.h.phase, CallPhase.ended);
      rig.h.api.release('/calls/5/gifts');
      await _settle(tester);
      expect(rig.h.phase, CallPhase.ended);
      await rig.h.close(tester);
    });

    testWidgets('gift_options turning null mid-call clears the options', (
      tester,
    ) async {
      final rig = await _callee(tester);
      expect(rig.gift.options?.canRequest, isTrue);
      await rig.serverChanges(
        tester,
        callJson(status: 'ongoing', direction: 'incoming'),
      );
      expect(rig.gift.options, isNull);
      expect(rig.h.phase, CallPhase.ongoing);
      await rig.h.close(tester);
    });

    testWidgets('a new request id replaces the old one and is announced', (
      tester,
    ) async {
      final rig = await _caller(
        tester,
        first: _json(callee: false, request: _request()),
      );
      await rig.serverChanges(tester, rig.current);
      expect(rig.gift.noticeSeq, 1);
      await rig.serverChanges(
        tester,
        _json(callee: false, request: _request(id: 8, coins: 10)),
      );
      expect(rig.gift.request?.id, 8);
      expect(rig.gift.noticeSeq, 2);
      expect(rig.gift.noticeCoins, 10);
      await rig.h.close(tester);
    });

    testWidgets('a request without a server expiry times out after 60 s', (
      tester,
    ) async {
      final rig = await _callee(tester);
      final req = _request(mine: true)..remove('expires_in_seconds');
      rig.h.api.reply(
        'POST',
        '/calls/5/gift-requests',
        201,
        callBody(_json(callee: true, request: req)),
      );
      rig.h.bloc.add(const CallGiftRequestSubmitted(_ring));
      await _settle(tester);
      rig.current = _json(callee: true, request: req);

      await tester.pump(const Duration(seconds: 58));
      expect(rig.gift.request?.id, 7, reason: 'still pending before 60 s');
      rig.current = _json(callee: true);
      await tester.pump(const Duration(seconds: 3));
      expect(rig.gift.request, isNull);
      expect(rig.gift.notice, CallGiftNotice.expired);
      await rig.h.close(tester);
    });

    testWidgets('cooldown: a later server answer re-enables asking', (
      tester,
    ) async {
      final until = DateTime.now().toUtc().add(const Duration(seconds: 20));
      final cooling = {
        ..._calleeOptions,
        'can_request': false,
        'cooldown_until': until.toIso8601String(),
      };
      final rig = await _callee(
        tester,
        first: callJson(
          status: 'ongoing',
          direction: 'incoming',
          gifts: {'coins_received': 0},
          giftOptions: cooling,
        ),
      );
      expect(rig.gift.options?.canRequest, isFalse);
      expect(rig.gift.options?.cooldownUntil, isNotNull);

      // The next heartbeat (15 s) carries the reopened options.
      rig.current = _json(callee: true);
      await tester.pump(const Duration(seconds: 16));
      expect(rig.gift.options?.canRequest, isTrue);
      expect(rig.gift.options?.cooldownUntil, isNull);
      await rig.h.close(tester);
    });
  });
  group('fix round', () {
    testWidgets('a decline in the second half of the window is a decline', (
      tester,
    ) async {
      final rig = await _callee(
        tester,
        first: _json(
          callee: true,
          request: _request(mine: true, expiresIn: 60),
        ),
      );
      await tester.pump(const Duration(seconds: 29));
      // A refresh reports the time that is left: 30 s.
      rig.current = _json(
        callee: true,
        request: _request(mine: true, expiresIn: 30),
      );
      await tester.pump(const Duration(seconds: 2));
      expect(rig.gift.request?.id, 7);

      await rig.serverChanges(tester, _json(callee: true));

      expect(rig.gift.request, isNull);
      expect(rig.gift.notice, CallGiftNotice.declined);
      await rig.h.close(tester);
    });

    testWidgets('her own cancel is quiet even when a refresh lands first', (
      tester,
    ) async {
      final rig = await _callee(
        tester,
        first: _json(callee: true, request: _request(mine: true)),
      );
      rig.h.api
        ..reply(
          'POST',
          '/calls/5/gift-requests/7/cancel',
          200,
          callBody(_json(callee: true)),
        )
        ..hold('/calls/5/gift-requests/7/cancel');
      final seq = rig.gift.noticeSeq;

      rig.h.bloc.add(const CallGiftRequestCancelled(7));
      await _settle(tester);
      expect(rig.gift.busy, CallGiftBusy.cancelling);
      await rig.serverChanges(tester, _json(callee: true));
      expect(rig.gift.request, isNull);
      rig.h.api.release('/calls/5/gift-requests/7/cancel');
      await _settle(tester);

      // Only the cancel's own confirmation, no declined or expired notice.
      expect(rig.gift.noticeSeq, seq + 1);
      expect(rig.gift.notice, CallGiftNotice.cancelled);
      await rig.h.close(tester);
    });

    testWidgets('a retained key is dropped once the gift shows as sent', (
      tester,
    ) async {
      final rig = await _caller(tester);
      rig.h.api.on(
        'POST',
        '/calls/5/gifts',
        (_) => throw const SocketException('down'),
      );
      rig.h.bloc.add(const CallGiftSendRequested(_ring));
      await _settle(tester);
      expect(rig.gift.failureKind, FailureKind.network);

      final seq = rig.gift.noticeSeq;

      // The first attempt did land; a refresh shows it, and he is told.
      await rig.serverChanges(tester, _json(callee: false, sent: 100));

      expect(rig.gift.notice, CallGiftNotice.sent);
      expect(rig.gift.noticeCoins, 100);
      expect(rig.gift.noticeSeq, seq + 1);
      expect(rig.gift.summary?.coinsSent, 100);
      // Nothing was sent again.
      expect(rig.h.api.sent('POST', '/calls/5/gifts'), hasLength(1));
      expect(rig.h.giftKeyLog, ['key-1']);
      await rig.h.close(tester);
    });

    testWidgets('a retained key expires after 30 s', (tester) async {
      final rig = await _caller(tester);
      rig.h.api.on(
        'POST',
        '/calls/5/gifts',
        (_) => throw const SocketException('down'),
      );
      rig.h.bloc.add(const CallGiftSendRequested(_ring));
      await _settle(tester);
      await tester.pump(const Duration(seconds: 10));
      rig.h.bloc.add(const CallGiftSendRequested(_ring));
      await _settle(tester);
      expect(rig.h.giftKeyLog, ['key-1'], reason: 'a quick retry reuses it');

      await tester.pump(const Duration(seconds: 31));
      rig.h.bloc.add(const CallGiftSendRequested(_ring));
      await _settle(tester);
      expect(rig.h.giftKeyLog, ['key-1', 'key-2']);
      await rig.h.close(tester);
    });

    testWidgets('a server change during a fetch runs one more fetch', (
      tester,
    ) async {
      final rig = await _caller(tester);
      rig.h.api.hold('/calls/5');
      rig.h.bloc.add(const ActiveCallServerChanged());
      await tester.pump(tick);
      rig.current = _json(callee: false, request: _request());
      rig.h.bloc.add(const ActiveCallServerChanged());
      await tester.pump(tick);
      final before = rig.gets;

      rig.h.api.release('/calls/5');
      await tester.pump(tick);
      await tester.pump(tick);

      expect(rig.gets, before + 2);
      expect(rig.gift.request?.id, 7);
      await rig.h.close(tester);
    });

    testWidgets('the call is fetched when her cooldown ends', (tester) async {
      DateTime now() => tester.binding.clock.now();
      final until = now().toUtc().add(const Duration(seconds: 20));
      final cooling = callJson(
        status: 'ongoing',
        direction: 'incoming',
        gifts: {'coins_received': 0},
        giftOptions: {
          ..._calleeOptions,
          'can_request': false,
          'cooldown_until': until.toIso8601String(),
        },
      );
      final rig = await _callee(tester, first: cooling, now: now);
      // Heartbeats keep answering with the cooling view; only the timer's
      // fetch sees the reopened call.
      rig.heartbeatCall = cooling;
      rig.current = _json(callee: true);
      expect(rig.gift.options?.canRequest, isFalse);
      final before = rig.gets;

      await tester.pump(const Duration(seconds: 19));
      expect(rig.gift.options?.canRequest, isFalse);
      expect(rig.gets, before);

      await tester.pump(const Duration(seconds: 2));
      expect(rig.gets, before + 1);
      expect(rig.gift.options?.canRequest, isTrue);
      expect(rig.gift.options?.cooldownUntil, isNull);
      await rig.h.close(tester);
    });
  });

  group('catalog', () {
    testWidgets('loads once when a call has gift options', (tester) async {
      final rig = await _caller(tester);
      await _settle(tester);

      expect(rig.gift.catalogStatus, CallGiftCatalogStatus.loaded);
      expect(rig.gift.catalog.map((g) => g.name), [
        'Rose',
        'Bouquet',
        'Ring',
        'Crown',
      ]);
      expect(rig.gift.catalog[2], _ring);
      expect(rig.h.api.sent('GET', '/calls/gift-catalog'), hasLength(1));

      // Later server changes do not fetch it again.
      await rig.serverChanges(tester, rig.current);
      expect(rig.h.api.sent('GET', '/calls/gift-catalog'), hasLength(1));
      await rig.h.close(tester);
    });

    testWidgets('the callee loads it too', (tester) async {
      final rig = await _callee(tester);
      await _settle(tester);
      expect(rig.gift.catalogStatus, CallGiftCatalogStatus.loaded);
      expect(rig.gift.catalog, hasLength(4));
      await rig.h.close(tester);
    });

    testWidgets('a call without gift options never loads it', (tester) async {
      final rig = await _caller(
        tester,
        first: callJson(status: 'ongoing', billing: billing(120)),
      );
      await _settle(tester);
      expect(rig.gift.catalogStatus, CallGiftCatalogStatus.idle);
      expect(rig.h.api.sent('GET', '/calls/gift-catalog'), isEmpty);
      await rig.h.close(tester);
    });

    testWidgets('a failed load can be retried', (tester) async {
      final h = CallHarness();
      h.api.reply('GET', '/calls/gift-catalog', 500, {'message': 'Down.'});
      final rig = _Rig(h, _json(callee: false));
      h.api.reply('POST', '/calls', 201, sessionBody(callJson()));
      _serve(rig);
      await h.placeCall(tester);
      await tester.pump(const Duration(seconds: 2));
      await _settle(tester);
      expect(rig.gift.catalogStatus, CallGiftCatalogStatus.failed);
      expect(rig.gift.catalog, isEmpty);

      h.api.reply('GET', '/calls/gift-catalog', 200, giftCatalogBody());
      h.bloc.add(const ActiveCallGiftCatalogRequested());
      await _settle(tester);

      expect(rig.gift.catalogStatus, CallGiftCatalogStatus.loaded);
      expect(rig.gift.catalog, hasLength(4));
      await h.close(tester);
    });

    testWidgets('409 gift_price_changed: reloads the list and keeps the '
        'server message', (tester) async {
      final rig = await _caller(tester);
      await _settle(tester);
      rig.h.api.reply('POST', '/calls/5/gifts', 409, {
        'message': "This gift's price just changed. Check it and send again.",
        'gift': {'id': 3, 'name': 'Ring', 'image_url': null, 'coin_price': 150},
      });
      rig.h.api.reply(
        'GET',
        '/calls/gift-catalog',
        200,
        giftCatalogBody([
          giftJson(id: 3, code: 'ring', name: 'Ring', price: 150),
        ]),
      );

      rig.h.bloc.add(const CallGiftSendRequested(_ring));
      await _settle(tester);
      await _settle(tester);

      expect(rig.h.api.sent('POST', '/calls/5/gifts').single.json, {
        'gift_id': 3,
        'expected_coins': 100,
        'idempotency_key': 'key-1',
      });
      expect(rig.gift.failureKind, FailureKind.conflict);
      expect(
        rig.gift.failureMessage,
        "This gift's price just changed. Check it and send again.",
      );
      expect(rig.h.api.sent('GET', '/calls/gift-catalog'), hasLength(2));
      expect(rig.gift.catalog.single.coinPrice, 150);
      expect(rig.gift.notice, CallGiftNotice.none);
      await rig.h.close(tester);
    });

    testWidgets('422 gift_unknown: reloads the list', (tester) async {
      final rig = await _caller(tester);
      await _settle(tester);
      rig.h.api.reply('POST', '/calls/5/gifts', 422, {
        'message': 'This gift is no longer available.',
        'errors': {
          'gift_id': ['This gift is no longer available.'],
        },
      });
      rig.h.api.reply(
        'GET',
        '/calls/gift-catalog',
        200,
        giftCatalogBody([giftJson()]),
      );

      rig.h.bloc.add(const CallGiftSendRequested(_ring));
      await _settle(tester);
      await _settle(tester);

      expect(rig.gift.failureMessage, 'This gift is no longer available.');
      expect(rig.h.api.sent('GET', '/calls/gift-catalog'), hasLength(2));
      expect(rig.gift.catalog.map((g) => g.id), [1]);
      await rig.h.close(tester);
    });

    testWidgets('422 not enough coins: shows the server message and leaves '
        'the list alone', (tester) async {
      final rig = await _caller(tester);
      await _settle(tester);
      const message =
          "You don't have enough coins for this gift. 100 coins always stay "
          'in your balance.';
      rig.h.api.reply('POST', '/calls/5/gifts', 422, {
        'message': message,
        'errors': {
          'gift_id': [message],
        },
        'balance': 400,
        'reserve_coins': 100,
        'max_sendable': 300,
      });

      rig.h.bloc.add(const CallGiftSendRequested(_crown));
      await _settle(tester);
      await _settle(tester);

      expect(rig.gift.failureMessage, message);
      expect(rig.gift.failureKind, FailureKind.validation);
      expect(rig.h.api.sent('GET', '/calls/gift-catalog'), hasLength(1));
      await rig.h.close(tester);
    });

    testWidgets('422 gift_call_limit_reached: shows the message and leaves the '
        'list alone', (tester) async {
      final rig = await _caller(tester);
      await _settle(tester);
      rig.h.api.reply('POST', '/calls/5/gifts', 422, {
        'message': 'This call has reached its limit of 50 gifts.',
        'code': 'gift_call_limit_reached',
        'limit': 'call_cap',
        'max_gifts': 50,
        'gifts_sent': 50,
        'errors': {
          'gift_id': ['This call has reached its limit of 50 gifts.'],
        },
      });

      rig.h.bloc.add(const CallGiftSendRequested(_ring));
      await _settle(tester);
      await _settle(tester);

      expect(
        rig.gift.failureMessage,
        'This call has reached its limit of 50 gifts.',
      );
      expect(rig.gift.failureKind, FailureKind.validation);
      expect(rig.h.api.sent('GET', '/calls/gift-catalog'), hasLength(1));
      await rig.h.close(tester);
    });

    testWidgets('a request for a gift that is gone reloads the list', (
      tester,
    ) async {
      final rig = await _callee(tester);
      await _settle(tester);
      rig.h.api.reply('POST', '/calls/5/gift-requests', 422, {
        'message': 'This gift is no longer available.',
        'errors': {
          'gift_id': ['This gift is no longer available.'],
        },
      });

      rig.h.bloc.add(const CallGiftRequestSubmitted(_ring));
      await _settle(tester);
      await _settle(tester);

      expect(rig.gift.failureSeq, 1);
      expect(rig.h.api.sent('GET', '/calls/gift-catalog'), hasLength(2));
      await rig.h.close(tester);
    });
  });

  group('gift notices', () {
    testWidgets('a gift received names the newest gift from the server', (
      tester,
    ) async {
      final rig = await _callee(tester);
      await rig.serverChanges(
        tester,
        _json(
          callee: true,
          received: 100,
          latest: {
            'id': 91,
            'gift_id': 3,
            'name': 'Ring',
            'image_url': null,
            'coins': 100,
            'from_request': false,
          },
        ),
      );
      expect(rig.gift.notice, CallGiftNotice.received);
      expect(rig.gift.noticeCoins, 100);
      expect(
        rig.gift.noticeGift,
        const CallGiftInfo(giftId: 3, name: 'Ring', coins: 100),
      );
      expect(rig.gift.summary?.latest?.id, 91);

      // The same newest gift again names nothing new.
      await rig.serverChanges(
        tester,
        _json(
          callee: true,
          received: 200,
          latest: {
            'id': 91,
            'gift_id': 3,
            'name': 'Ring',
            'coins': 100,
            'from_request': false,
          },
        ),
      );
      expect(rig.gift.noticeSeq, 2);
      expect(rig.gift.noticeGift, isNull);
      await rig.h.close(tester);
    });

    testWidgets('a send shows the newest gift the server reports', (
      tester,
    ) async {
      final rig = await _caller(tester);
      rig.h.api.reply(
        'POST',
        '/calls/5/gifts',
        201,
        callBody(
          _json(
            callee: false,
            sent: 10,
            latest: {
              'id': 92,
              'gift_id': 2,
              'name': 'Bouquet',
              'image_url': 'https://cdn.luvzy.test/gifts/2/b.png',
              'coins': 10,
              'from_request': false,
            },
          ),
        ),
      );
      rig.h.bloc.add(const CallGiftSendRequested(_bouquet));
      await _settle(tester);
      expect(rig.gift.notice, CallGiftNotice.sent);
      expect(rig.gift.noticeGift?.name, 'Bouquet');
      expect(
        rig.gift.noticeGift?.imageUrl,
        'https://cdn.luvzy.test/gifts/2/b.png',
      );
      await rig.h.close(tester);
    });

    testWidgets('the request card shows the gift the callee asked for', (
      tester,
    ) async {
      final rig = await _caller(
        tester,
        first: _json(callee: false, request: _request()),
      );
      await rig.serverChanges(tester, rig.current);
      expect(rig.gift.request?.gift.name, 'Ring');
      expect(rig.gift.request?.coins, 100);
      await rig.h.close(tester);
    });
  });
}
