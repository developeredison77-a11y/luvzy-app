// Gift data layer: JSON parsing, the five endpoints and error mapping.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/api/api_support.dart';
import 'package:luvzy_app/core/api/session_signal.dart';
import 'package:luvzy_app/core/config/app_env.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/core/realtime/realtime_hub.dart';
import 'package:luvzy_app/modules/calls/data/datasources/call_remote_data_source.dart';
import 'package:luvzy_app/modules/calls/data/models/call_models.dart';
import 'package:luvzy_app/modules/calls/data/repositories/call_repository_impl.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_gift.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/cancel_call_gift_request.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/request_call_gift.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/respond_to_call_gift_request.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/send_call_gift.dart';

import '../../fakes/calls/call_fakes.dart';
import '../../fakes/calls/call_harness.dart';
import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/core/fake_reverb_client.dart';

const _callerGifts = {'coins_sent': 300};
const _calleeGifts = {
  'coins_received': 300,
  'earnings': {'paise': 1200, 'amount': '12.00'},
};
const _callerOptions = {
  'can_send': true,
  'min_coins': 50,
  'max_sendable': 400,
  'reserve_coins': 100,
  'packages': [100, 300, 500],
};
const _calleeOptions = {
  'can_request': true,
  'min_coins': 50,
  'max_coins': 100000,
  'packages': [100, 300, 500],
  'cooldown_until': '2026-12-06T10:00:20+00:00',
};
const _request = {
  'id': 7,
  'coins': 300,
  'expires_at': '2026-12-06T10:01:00+00:00',
  'expires_in_seconds': 58,
  'mine': false,
};

void main() {
  group('parsing', () {
    test('caller payload: gifts, options and an incoming request', () {
      final call = CallModels.call(
        callJson(
          status: 'ongoing',
          gifts: _callerGifts,
          giftOptions: _callerOptions,
          giftRequest: _request,
        ),
      );
      expect(call.gifts, const CallGiftSummary(coinsSent: 300));
      expect(
        call.giftOptions,
        const CallGiftOptions(
          canSend: true,
          minCoins: 50,
          maxSendable: 400,
          reserveCoins: 100,
          packages: [100, 300, 500],
        ),
      );
      expect(
        call.giftRequest,
        CallGiftRequest(
          id: 7,
          coins: 300,
          mine: false,
          expiresAt: DateTime.parse('2026-12-06T10:01:00+00:00'),
          expiresInSeconds: 58,
        ),
      );
    });

    test('manual_max: parsed, defaults to 1000, never goes below 50', () {
      int manualMax(Object? value) => CallModels.giftOptions({
        'can_send': true,
        if (value != null) 'manual_max': value,
      })!.manualMax;
      expect(manualMax(150), 150);
      expect(manualMax(null), 1000);
      expect(callGiftDefaultManualMax, 1000);
      expect(manualMax(10), 50);
      expect(manualMax('abc'), 1000);
    });

    test('callee payload: earnings, options and her own request', () {
      final call = CallModels.call(
        callJson(
          status: 'ongoing',
          direction: 'incoming',
          earnings: {
            'paise': 4000,
            'amount': '40.00',
            'gift_paise': 1200,
            'total_paise': 5200,
            'total_amount': '52.00',
          },
          gifts: _calleeGifts,
          giftOptions: _calleeOptions,
          giftRequest: {..._request, 'mine': true},
        ),
      );
      expect(call.earningsAmount, '40.00');
      expect(call.earningsTotalAmount, '52.00');
      expect(
        call.gifts,
        const CallGiftSummary(
          coinsReceived: 300,
          earningsPaise: 1200,
          earningsAmount: '12.00',
        ),
      );
      expect(call.giftOptions?.canRequest, isTrue);
      expect(call.giftOptions?.canSend, isFalse);
      expect(call.giftOptions?.maxCoins, 100000);
      expect(
        call.giftOptions?.cooldownUntil,
        DateTime.parse('2026-12-06T10:00:20+00:00'),
      );
      expect(call.giftRequest?.mine, isTrue);
    });

    test('ISO dates with fractional seconds and an offset parse', () {
      final call = CallModels.call(
        callJson(
          status: 'ongoing',
          giftOptions: {
            ..._calleeOptions,
            'cooldown_until': '2026-12-07T10:00:20.700000+05:30',
          },
          giftRequest: {
            ..._request,
            'expires_at': '2026-12-07T10:01:00.123456+05:30',
          },
        ),
      );
      expect(
        call.giftOptions?.cooldownUntil,
        DateTime.utc(2026, 12, 7, 4, 30, 20, 700),
      );
      expect(
        call.giftRequest?.expiresAt,
        DateTime.utc(2026, 12, 7, 4, 31, 0, 123, 456),
      );
    });

    test('caller options: cap fields parse', () {
      final expected = {
        'balance': CallGiftLimit.balance,
        'daily_cap': CallGiftLimit.dailyCap,
        'pair_cap': CallGiftLimit.pairCap,
        'paused': CallGiftLimit.paused,
      };
      for (final entry in expected.entries) {
        final options = CallModels.call(
          callJson(
            status: 'ongoing',
            giftOptions: {
              ..._callerOptions,
              'limit': entry.key,
              'daily_remaining': 120,
              'pair_remaining': 80,
              'resets_at': '2026-12-07T18:30:00+00:00',
            },
          ),
        ).giftOptions!;
        expect(options.limit, entry.value);
        expect(options.dailyRemaining, 120);
        expect(options.pairRemaining, 80);
        expect(options.resetsAt, DateTime.utc(2026, 12, 7, 18, 30));
      }
    });

    test('caller options from an older server: cap fields are null', () {
      final options = CallModels.call(
        callJson(status: 'ongoing', giftOptions: _callerOptions),
      ).giftOptions!;
      expect(options.limit, isNull);
      expect(options.dailyRemaining, isNull);
      expect(options.pairRemaining, isNull);
      expect(options.resetsAt, isNull);
    });

    test('an unknown limit reads as null', () {
      final options = CallModels.call(
        callJson(
          status: 'ongoing',
          giftOptions: {..._callerOptions, 'limit': 'whatever'},
        ),
      ).giftOptions!;
      expect(options.limit, isNull);
    });

    test('old server: no gift keys read as null', () {
      final call = CallModels.call(callJson(status: 'ongoing'));
      expect(call.gifts, isNull);
      expect(call.giftOptions, isNull);
      expect(call.giftRequest, isNull);
      expect(call.earningsTotalAmount, isNull);
    });

    test('null gift_request and an earnings block without totals', () {
      final json = callJson(
        status: 'ongoing',
        earnings: {'paise': 100, 'amount': '1.00'},
        giftOptions: _callerOptions,
      )..['gift_request'] = null;
      final call = CallModels.call(json);
      expect(call.giftRequest, isNull);
      expect(call.earningsAmount, '1.00');
      expect(call.earningsTotalAmount, isNull);
    });
  });

  group('endpoints', () {
    late GatedHttpAdapter api;
    late StreamController<SessionSignal> signals;
    late RealtimeHub hub;
    late CallRepositoryImpl repository;

    setUp(() {
      ApiSupport.configure(const AppEnv(apiBaseUrl: testApiBase));
      api = GatedHttpAdapter();
      signals = StreamController<SessionSignal>.broadcast();
      hub = RealtimeHub(
        client: FakeReverbClient(),
        sessionSignals: signals.stream,
      );
      repository = CallRepositoryImpl(
        remote: CallRemoteDataSource(testClient(api)),
        realtime: hub,
      )..updateSession('boy');
    });

    tearDown(() async {
      await hub.dispose();
      await repository.dispose();
      await signals.close();
    });

    final updated = callBody(callJson(status: 'ongoing', gifts: _callerGifts));

    test('send posts coins and the idempotency key', () async {
      api.reply('POST', '/calls/5/gifts', 201, {
        'data': {
          'call': callJson(status: 'ongoing', gifts: _callerGifts),
          'gift': {'id': 1, 'coins': 300},
        },
      });
      final call = await SendCallGift(repository)(
        5,
        coins: 300,
        idempotencyKey: 'key-0123456789abcd',
      );
      expect(call.gifts?.coinsSent, 300);
      final sent = api.sent('POST', '/calls/5/gifts').single;
      expect(sent.json, {
        'coins': 300,
        'idempotency_key': 'key-0123456789abcd',
      });
    });

    test('request posts coins and returns the call', () async {
      api.reply('POST', '/calls/5/gift-requests', 201, {
        'data': {
          'call': callJson(
            status: 'ongoing',
            direction: 'incoming',
            giftRequest: {..._request, 'mine': true},
          ),
          'gift_request': _request,
        },
      });
      final call = await RequestCallGift(repository)(5, coins: 300);
      expect(call.giftRequest?.id, 7);
      expect(call.giftRequest?.mine, isTrue);
      expect(api.sent('POST', '/calls/5/gift-requests').single.json, {
        'coins': 300,
      });
    });

    test('accept posts the key, and coins only when changed', () async {
      api.reply('POST', '/calls/5/gift-requests/7/accept', 200, updated);
      final respond = RespondToCallGiftRequest(repository);
      await respond.accept(5, 7, idempotencyKey: 'key-0123456789abcd');
      await respond.accept(
        5,
        7,
        coins: 100,
        idempotencyKey: 'key-0123456789abce',
      );
      final bodies = api
          .sent('POST', '/calls/5/gift-requests/7/accept')
          .map((r) => r.json)
          .toList();
      expect(bodies, [
        {'idempotency_key': 'key-0123456789abcd'},
        {'coins': 100, 'idempotency_key': 'key-0123456789abce'},
      ]);
    });

    test('decline and cancel post to their paths', () async {
      api
        ..reply('POST', '/calls/5/gift-requests/7/decline', 200, updated)
        ..reply('POST', '/calls/5/gift-requests/7/cancel', 200, updated);
      final declined = await RespondToCallGiftRequest(repository).decline(5, 7);
      final cancelled = await CancelCallGiftRequest(repository)(5, 7);
      expect(declined.gifts?.coinsSent, 300);
      expect(cancelled.id, 5);
      expect(
        api.sent('POST', '/calls/5/gift-requests/7/decline'),
        hasLength(1),
      );
      expect(api.sent('POST', '/calls/5/gift-requests/7/cancel'), hasLength(1));
    });

    test(
      '422 maps to a validation failure with message and field error',
      () async {
        api.reply('POST', '/calls/5/gifts', 422, {
          'message': 'Send at least 50 coins.',
          'errors': {
            'coins': ['Send at least 50 coins.'],
          },
          'min_coins': 50,
          'max_sendable': 400,
          'balance': 500,
        });
        await expectLater(
          repository.sendGift(
            5,
            coins: 10,
            idempotencyKey: 'key-0123456789abcd',
          ),
          throwsA(
            isA<Failure>()
                .having((f) => f.kind, 'kind', FailureKind.validation)
                .having((f) => f.statusCode, 'status', 422)
                .having(
                  (f) => f.serverMessage,
                  'message',
                  'Send at least 50 coins.',
                )
                .having(
                  (f) => f.fieldError('coins'),
                  'coins error',
                  'Send at least 50 coins.',
                )
                .having((f) => f.balance, 'balance', 500),
          ),
        );
      },
    );

    test('409 maps to a conflict failure with the server message', () async {
      api.reply('POST', '/calls/5/gift-requests/7/accept', 409, {
        'message': 'This request is closed.',
      });
      await expectLater(
        repository.acceptGiftRequest(
          5,
          7,
          idempotencyKey: 'key-0123456789abcd',
        ),
        throwsA(
          isA<Failure>()
              .having((f) => f.kind, 'kind', FailureKind.conflict)
              .having(
                (f) => f.serverMessage,
                'message',
                'This request is closed.',
              ),
        ),
      );
    });

    test(
      '429 maps to a rate-limited failure with the server message',
      () async {
        api.reply('POST', '/calls/5/gift-requests', 429, {
          'message': 'Wait a moment before asking again.',
          'retry_after_seconds': 12,
        });
        await expectLater(
          repository.requestGift(5, coins: 100),
          throwsA(
            isA<Failure>()
                .having((f) => f.kind, 'kind', FailureKind.rateLimited)
                .having(
                  (f) => f.serverMessage,
                  'message',
                  'Wait a moment before asking again.',
                ),
          ),
        );
      },
    );
  });
}
