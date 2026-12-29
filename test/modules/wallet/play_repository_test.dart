// Repository mapping of the Play order and purchase calls, and the use cases.
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/modules/wallet/data/datasources/wallet_remote_data_source.dart';
import 'package:luvzy_app/modules/wallet/data/repositories/wallet_repository_impl.dart';
import 'package:luvzy_app/modules/wallet/domain/entities/coin_order.dart';
import 'package:luvzy_app/modules/wallet/domain/entities/play_order.dart';
import 'package:luvzy_app/modules/wallet/domain/repositories/wallet_repository.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/create_play_order.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/verify_play_purchase.dart';

import '../../fakes/support/module_test_kit.dart';
import '../../fakes/wallet/wallet_kit.dart';

void main() {
  late ModuleTestKit kit;
  late WalletRepositoryImpl repository;

  setUp(() {
    kit = ModuleTestKit();
    repository = WalletRepositoryImpl(WalletRemoteDataSource(kit.api), kit.hub);
  });
  tearDown(() => kit.dispose());

  Matcher failure(FailureKind kind, {int? status, String? reason}) =>
      isA<Failure>()
          .having((f) => f.kind, 'kind', kind)
          .having((f) => f.statusCode, 'status', status)
          .having((f) => f.reason, 'reason', reason);

  group('createPlayOrder', () {
    test('201 maps order and play ids', () async {
      kit.adapter.reply('POST', '/wallet/play/orders', 201, {
        'data': {
          'order': orderJson('created'),
          'play': {
            'product_id': 'coins_starter',
            'obfuscated_account_id': 'acc',
            'obfuscated_profile_id': 'lvz_cp_12',
          },
        },
      });
      final order = await CreatePlayOrder(
        repository,
      ).call(packageId: 3, idempotencyKey: 'k1');
      expect(order.order.status, CoinOrderStatus.created);
      expect(order.productId, 'coins_starter');
      expect(order.obfuscatedAccountId, 'acc');
      expect(order.obfuscatedProfileId, 'lvz_cp_12');
      expect(kit.adapter.sent('POST', '/wallet/play/orders').single.json, {
        'package_id': 3,
        'idempotency_key': 'k1',
      });
    });

    test('maps 403, 409, 429, 503 to failures keeping reason', () async {
      final cases = {
        403: ('play_billing_disabled', FailureKind.forbidden),
        409: ('order_expired', FailureKind.conflict),
        429: ('payments_paused', FailureKind.rateLimited),
        503: (null, FailureKind.unavailable),
      };
      for (final entry in cases.entries) {
        final (reason, kind) = entry.value;
        kit.adapter.reply('POST', '/wallet/play/orders', entry.key, {
          'message': 'no',
          'reason': ?reason,
        });
        await expectLater(
          repository.createPlayOrder(packageId: 1, idempotencyKey: 'k'),
          throwsA(failure(kind, status: entry.key, reason: reason)),
          reason: '${entry.key}',
        );
      }
    });
  });

  group('verifyPlayPurchase', () {
    Future<PlayVerifyResult> verify() => VerifyPlayPurchase(
      repository,
    ).call(purchaseToken: 'tok', productId: 'coins_starter');

    test('200 is credited with balance', () async {
      kit.adapter.reply('POST', '/wallet/play/purchases', 200, {
        'data': {
          'order': orderJson('paid'),
          'wallet': {'balance': 77},
          'consumed': true,
        },
      });
      final result = await verify();
      expect(result.pending, isFalse);
      expect(result.balance, 77);
      expect(result.consumed, isTrue);
      expect(result.order.status, CoinOrderStatus.paid);
      expect(kit.adapter.sent('POST', '/wallet/play/purchases').single.json, {
        'purchase_token': 'tok',
        'product_id': 'coins_starter',
      });
    });

    test('202 is pending', () async {
      kit.adapter.reply('POST', '/wallet/play/purchases', 202, {
        'data': {'order': orderJson('processing')},
      });
      final result = await verify();
      expect(result.pending, isTrue);
      expect(result.balance, isNull);
    });

    test('422 reasons become typed rejections', () async {
      final expected = {
        'purchase_mismatch': PlayPurchaseRejection.purchaseMismatch,
        'purchase_cancelled': PlayPurchaseRejection.purchaseCancelled,
        'test_purchase_refused': PlayPurchaseRejection.testPurchaseRefused,
        'quantity_unsupported': PlayPurchaseRejection.quantityUnsupported,
        'order_closed': PlayPurchaseRejection.orderClosed,
        'live_purchase_refused': PlayPurchaseRejection.livePurchaseRefused,
        'something_new': PlayPurchaseRejection.other,
      };
      for (final entry in expected.entries) {
        kit.adapter.reply('POST', '/wallet/play/purchases', 422, {
          'message': 'bad',
          'reason': entry.key,
        });
        await expectLater(
          verify(),
          throwsA(
            isA<PlayPurchaseRejectedFailure>()
                .having((f) => f.rejection, 'rejection', entry.value)
                .having((f) => f.kind, 'kind', FailureKind.validation)
                .having((f) => f.reason, 'reason', entry.key),
          ),
          reason: entry.key,
        );
      }
    });

    test('422 without a reason stays a plain validation failure', () async {
      kit.adapter.reply('POST', '/wallet/play/purchases', 422, {
        'message': 'bad',
      });
      await expectLater(
        verify(),
        throwsA(
          isA<Failure>()
              .having(
                (f) => f,
                'not rejection',
                isNot(isA<PlayPurchaseRejectedFailure>()),
              )
              .having((f) => f.kind, 'kind', FailureKind.validation),
        ),
      );
    });

    test('502 and 503 are retryable unavailable failures', () async {
      for (final status in [502, 503]) {
        kit.adapter.reply('POST', '/wallet/play/purchases', status, {
          'message': 'later',
        });
        await expectLater(
          verify(),
          throwsA(failure(FailureKind.unavailable, status: status)),
          reason: '$status',
        );
      }
    });

    test('403, 409 and 429 map to their failure kinds', () async {
      final cases = {
        403: FailureKind.forbidden,
        409: FailureKind.conflict,
        429: FailureKind.rateLimited,
      };
      for (final entry in cases.entries) {
        kit.adapter.reply('POST', '/wallet/play/purchases', entry.key, {
          'message': 'no',
        });
        await expectLater(
          verify(),
          throwsA(failure(entry.value, status: entry.key)),
          reason: '${entry.key}',
        );
      }
    });
  });
}
