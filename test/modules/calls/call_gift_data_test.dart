// Gift data layer: JSON parsing, the catalog and gift endpoints, error mapping.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/api/api_support.dart';
import 'package:luvzy_app/core/api/session_signal.dart';
import 'package:luvzy_app/core/config/app_env.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/core/realtime/realtime_hub.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/calls/data/datasources/call_remote_data_source.dart';
import 'package:luvzy_app/modules/calls/data/models/call_models.dart';
import 'package:luvzy_app/modules/calls/data/repositories/call_repository_impl.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_gift.dart';
import 'package:luvzy_app/modules/calls/domain/entities/gift_catalog_item.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/cancel_call_gift_request.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/get_gift_catalog.dart';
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
  'max_sendable': 400,
  'reserve_coins': 100,
};
const _calleeOptions = {
  'can_request': true,
  'cooldown_until': '2026-12-06T10:00:20+00:00',
};
const _request = {
  'id': 7,
  'gift_id': 3,
  'name': 'Heart',
  'image_url': 'https://cdn.luvzy.test/gifts/3/heart.png',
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
          maxSendable: 400,
          reserveCoins: 100,
        ),
      );
      expect(
        call.giftRequest,
        CallGiftRequest(
          id: 7,
          gift: const CallGiftInfo(
            giftId: 3,
            name: 'Heart',
            coins: 300,
            imageUrl: 'https://cdn.luvzy.test/gifts/3/heart.png',
          ),
          mine: false,
          expiresAt: DateTime.parse('2026-12-06T10:01:00+00:00'),
          expiresInSeconds: 58,
        ),
      );
    });

    test('a request without a name or picture reads as a Coins gift', () {
      final call = CallModels.call(
        callJson(
          status: 'ongoing',
          giftRequest: {'id': 8, 'coins': 120, 'mine': false},
        ),
      );
      expect(
        call.giftRequest?.gift,
        const CallGiftInfo(name: 'Coins gift', coins: 120),
      );
      expect(call.giftRequest?.gift.imageUrl, isNull);
      expect(call.giftRequest?.gift.giftId, isNull);
    });

    test('the newest gift parses, and reads as a Coins gift when legacy', () {
      final call = CallModels.call(
        callJson(
          status: 'ongoing',
          gifts: {
            'coins_sent': 5,
            'latest': {
              'id': 91,
              'gift_id': 1,
              'name': 'Rose',
              'image_url': null,
              'coins': 5,
              'from_request': true,
              'created_at': '2026-12-06T10:00:30+00:00',
            },
          },
        ),
      );
      expect(
        call.gifts?.latest,
        CallGiftEvent(
          id: 91,
          gift: const CallGiftInfo(giftId: 1, name: 'Rose', coins: 5),
          fromRequest: true,
          createdAt: DateTime.parse('2026-12-06T10:00:30+00:00'),
        ),
      );
      final legacy = CallModels.call(
        callJson(
          status: 'ongoing',
          gifts: {
            'coins_sent': 50,
            'latest': {'id': 5, 'coins': 50, 'name': null, 'gift_id': null},
          },
        ),
      );
      expect(legacy.gifts?.latest?.gift.name, 'Coins gift');
      expect(legacy.gifts?.latest?.fromRequest, isFalse);
      expect(
        CallModels.call(
          callJson(status: 'ongoing', gifts: _callerGifts),
        ).gifts?.latest,
        isNull,
      );
    });

    test('the catalog parses in order and skips rows without an id', () {
      final items = CallModels.giftCatalog({
        'data': {
          'gifts': [
            {
              'id': 1,
              'code': 'rose',
              'name': 'Rose',
              'coin_price': 5,
              'image_url': null,
            },
            {'code': 'broken'},
            {
              'id': 2,
              'code': 'bouquet',
              'name': 'Bouquet',
              'coin_price': 10,
              'image_url': 'https://cdn.luvzy.test/gifts/2/b.png',
            },
          ],
          'reserve_coins': 100,
        },
      });
      expect(items, const [
        GiftCatalogItem(id: 1, code: 'rose', name: 'Rose', coinPrice: 5),
        GiftCatalogItem(
          id: 2,
          code: 'bouquet',
          name: 'Bouquet',
          coinPrice: 10,
          imageUrl: 'https://cdn.luvzy.test/gifts/2/b.png',
        ),
      ]);
      expect(CallModels.giftCatalog({}), isEmpty);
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
      final expected = <String, CallGiftLimit?>{
        'balance': CallGiftLimit.balance,
        // Limits the server no longer sends fall back to null, never throw.
        'daily_cap': null,
        'pair_cap': null,
        'something_new': null,
        'call_cap': CallGiftLimit.callCap,
        'paused': CallGiftLimit.paused,
      };
      for (final entry in expected.entries) {
        final options = CallModels.call(
          callJson(
            status: 'ongoing',
            giftOptions: {
              ..._callerOptions,
              'limit': entry.key,
              'call_gifts_remaining': 12,
            },
          ),
        ).giftOptions!;
        expect(options.limit, entry.value);
        expect(options.callGiftsRemaining, 12);
      }
    });

    test('call cap reached: limit and zero remaining both read as reached', () {
      final byLimit = CallModels.call(
        callJson(
          status: 'ongoing',
          giftOptions: {
            ..._callerOptions,
            'can_send': false,
            'limit': 'call_cap',
            'call_gifts_remaining': 0,
          },
        ),
      ).giftOptions!;
      expect(byLimit.limit, CallGiftLimit.callCap);
      expect(byLimit.callCapReached, isTrue);
      final byCount = CallModels.call(
        callJson(
          status: 'ongoing',
          giftOptions: {
            ..._calleeOptions,
            'can_request': false,
            'call_gifts_remaining': 0,
            'call_gift_limit': 40,
          },
        ),
      ).giftOptions!;
      expect(byCount.callCapReached, isTrue);
      expect(byCount.callGiftLimit, 40);
      expect(
        appText.callsGiftCallCapReached(byCount.callGiftLimit),
        "This call has reached its limit of 40 gifts.",
      );
    });

    test('no call_gift_limit (older server): cap text names no number', () {
      final options = CallModels.call(
        callJson(
          status: 'ongoing',
          giftOptions: {..._calleeOptions, 'call_gifts_remaining': 0},
        ),
      ).giftOptions!;
      expect(options.callGiftLimit, isNull);
      expect(options.callCapReached, isTrue);
      expect(
        appText.callsGiftCallCapReached(options.callGiftLimit),
        "This call has reached its gift limit.",
      );
    });

    test('caller options from an older server: cap fields are null', () {
      final options = CallModels.call(
        callJson(status: 'ongoing', giftOptions: _callerOptions),
      ).giftOptions!;
      expect(options.limit, isNull);
      expect(options.callGiftsRemaining, isNull);
      expect(options.callCapReached, isFalse);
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

    test('the catalog is fetched from /calls/gift-catalog', () async {
      api.reply('GET', '/calls/gift-catalog', 200, {
        'data': {
          'gifts': [
            {
              'id': 1,
              'code': 'rose',
              'name': 'Rose',
              'coin_price': 5,
              'image_url': null,
            },
          ],
          'reserve_coins': 100,
        },
      });
      final gifts = await GetGiftCatalog(repository)();
      expect(gifts.single.name, 'Rose');
      expect(gifts.single.coinPrice, 5);
      expect(api.sent('GET', '/calls/gift-catalog'), hasLength(1));
    });

    test(
      'send posts gift_id, expected_coins and the key, never coins',
      () async {
        api.reply('POST', '/calls/5/gifts', 201, {
          'data': {
            'call': callJson(status: 'ongoing', gifts: _callerGifts),
            'gift': {'id': 1, 'gift_id': 3, 'name': 'Heart', 'coins': 300},
          },
        });
        final call = await SendCallGift(repository)(
          5,
          giftId: 3,
          expectedCoins: 300,
          idempotencyKey: 'key-0123456789abcd',
        );
        expect(call.gifts?.coinsSent, 300);
        final sent = api.sent('POST', '/calls/5/gifts').single;
        expect(sent.json, {
          'gift_id': 3,
          'expected_coins': 300,
          'idempotency_key': 'key-0123456789abcd',
        });
      },
    );

    test('request posts gift_id and returns the call', () async {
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
      final call = await RequestCallGift(repository)(5, giftId: 3);
      expect(call.giftRequest?.id, 7);
      expect(call.giftRequest?.gift.name, 'Heart');
      expect(call.giftRequest?.mine, isTrue);
      expect(api.sent('POST', '/calls/5/gift-requests').single.json, {
        'gift_id': 3,
      });
    });

    test('accept posts only the key', () async {
      api.reply('POST', '/calls/5/gift-requests/7/accept', 200, updated);
      await RespondToCallGiftRequest(
        repository,
      ).accept(5, 7, idempotencyKey: 'key-0123456789abcd');
      final bodies = api
          .sent('POST', '/calls/5/gift-requests/7/accept')
          .map((r) => r.json)
          .toList();
      expect(bodies, [
        {'idempotency_key': 'key-0123456789abcd'},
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
          'message': "You don't have enough coins for this gift.",
          'errors': {
            'gift_id': ["You don't have enough coins for this gift."],
          },
          'reserve_coins': 100,
          'max_sendable': 400,
          'balance': 500,
        });
        await expectLater(
          repository.sendGift(
            5,
            giftId: 3,
            expectedCoins: 600,
            idempotencyKey: 'key-0123456789abcd',
          ),
          throwsA(
            isA<Failure>()
                .having((f) => f.kind, 'kind', FailureKind.validation)
                .having((f) => f.statusCode, 'status', 422)
                .having(
                  (f) => f.serverMessage,
                  'message',
                  "You don't have enough coins for this gift.",
                )
                .having(
                  (f) => f.fieldError('gift_id'),
                  'gift error',
                  "You don't have enough coins for this gift.",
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
          repository.requestGift(5, giftId: 3),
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
