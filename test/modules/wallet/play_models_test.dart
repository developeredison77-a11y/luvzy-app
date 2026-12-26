// Play billing wallet models and the Play calls of the remote data source.
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/api/api_exception.dart';
import 'package:luvzy_app/modules/wallet/data/datasources/wallet_remote_data_source.dart';
import 'package:luvzy_app/modules/wallet/data/models/wallet_models.dart';
import 'package:luvzy_app/modules/wallet/domain/entities/coin_order.dart';
import 'package:luvzy_app/modules/wallet/domain/entities/play_order.dart';

import '../../fakes/support/module_test_kit.dart';
import '../../fakes/wallet/wallet_kit.dart';

Map<String, Object?> _package([Map<String, Object?> extra = const {}]) => {
  'id': 1,
  'code': 'starter',
  'name': 'Starter',
  'coins': 100,
  'bonus_coins': 10,
  'price_minor': 2000,
  'currency': 'INR',
  ...extra,
};

void main() {
  group('PaymentsInfoModel play_billing', () {
    test('defaults to false when absent or malformed', () {
      for (final json in <Object?>[
        {'enabled': true},
        {'enabled': true, 'play_billing': null},
        {'enabled': true, 'play_billing': 'x'},
        {'enabled': true, 'play_billing': <String, Object?>{}},
      ]) {
        final info = PaymentsInfoModel.fromJson(json);
        expect(info.playBillingEnabled, isFalse, reason: '$json');
        expect(info.alternativeBilling, isFalse, reason: '$json');
        expect(info.playAccountId, isNull, reason: '$json');
      }
    });

    test('reads enabled and alternative_billing', () {
      final info = PaymentsInfoModel.fromJson({
        'enabled': false,
        'play_billing': {'enabled': true, 'alternative_billing': true},
      });
      expect(info.playBillingEnabled, isTrue);
      expect(info.alternativeBilling, isTrue);
      expect(info.enabled, isFalse);
      final only = PaymentsInfoModel.fromJson({
        'play_billing': {'enabled': true, 'alternative_billing': false},
      });
      expect(only.playBillingEnabled, isTrue);
      expect(only.alternativeBilling, isFalse);
    });

    test('reads the member\'s own Play account id', () {
      final info = PaymentsInfoModel.fromJson({
        'play_billing': {'enabled': true, 'obfuscated_account_id': 'abc123'},
      });
      expect(info.playAccountId, 'abc123');
      final off = PaymentsInfoModel.fromJson({
        'play_billing': {'enabled': false, 'obfuscated_account_id': null},
      });
      expect(off.playAccountId, isNull);
    });

    test('flows through the wallet summary', () {
      final summary = WalletSummaryModel.fromJson({
        'data': {
          'balance': 5,
          'payments': {
            'enabled': true,
            'play_billing': {'enabled': true, 'alternative_billing': false},
          },
        },
      });
      expect(summary.payments.playBillingEnabled, isTrue);
    });
  });

  group('CoinPackageModel play_product_id', () {
    test('absent or empty is null', () {
      expect(CoinPackageModel.fromJson(_package()).playProductId, isNull);
      expect(
        CoinPackageModel.fromJson(
          _package({'play_product_id': ''}),
        ).playProductId,
        isNull,
      );
      expect(
        CoinPackageModel.fromJson(
          _package({'play_product_id': null}),
        ).playProductId,
        isNull,
      );
    });

    test('is read when present', () {
      expect(
        CoinPackageModel.fromJson(
          _package({'play_product_id': 'coins_starter'}),
        ).playProductId,
        'coins_starter',
      );
    });
  });

  group('PlayOrderModel', () {
    test('reads the order and the play block', () {
      final model = PlayOrderModel.fromJson({
        'data': {
          'order': orderJson('created'),
          'play': {
            'product_id': 'coins_starter',
            'obfuscated_account_id': 'acc',
            'obfuscated_profile_id': 'lvz_cp_12',
          },
        },
      });
      expect(model.order.id, 12);
      expect(model.order.status, CoinOrderStatus.created);
      expect(model.productId, 'coins_starter');
      expect(model.obfuscatedAccountId, 'acc');
      expect(model.obfuscatedProfileId, 'lvz_cp_12');
    });

    test('a missing play block yields empty ids, not a crash', () {
      final model = PlayOrderModel.fromJson({
        'data': {'order': orderJson('created')},
      });
      expect(model.productId, isEmpty);
      expect(model.obfuscatedProfileId, isEmpty);
    });
  });

  group('PlayVerifyResultModel', () {
    test('200: paid order with balance and consumed', () {
      final result = PlayVerifyResultModel.fromJson({
        'data': {
          'order': orderJson('paid'),
          'wallet': {'balance': 210},
          'consumed': true,
        },
      });
      expect(result.pending, isFalse);
      expect(result.balance, 210);
      expect(result.consumed, isTrue);
    });

    test('202: processing order is pending without balance', () {
      final result = PlayVerifyResultModel.fromJson({
        'data': {'order': orderJson('processing')},
      });
      expect(result.pending, isTrue);
      expect(result.balance, isNull);
      expect(result.consumed, isFalse);
    });
  });

  test('PlayPurchaseRejection maps the 422 reasons', () {
    expect(
      PlayPurchaseRejection.fromReason('purchase_mismatch'),
      PlayPurchaseRejection.purchaseMismatch,
    );
    expect(
      PlayPurchaseRejection.fromReason('purchase_cancelled'),
      PlayPurchaseRejection.purchaseCancelled,
    );
    expect(
      PlayPurchaseRejection.fromReason('test_purchase_refused'),
      PlayPurchaseRejection.testPurchaseRefused,
    );
    expect(
      PlayPurchaseRejection.fromReason('quantity_unsupported'),
      PlayPurchaseRejection.quantityUnsupported,
    );
    expect(
      PlayPurchaseRejection.fromReason('order_closed'),
      PlayPurchaseRejection.orderClosed,
    );
    expect(
      PlayPurchaseRejection.fromReason('new'),
      PlayPurchaseRejection.other,
    );
    expect(PlayPurchaseRejection.fromReason(null), PlayPurchaseRejection.other);
  });

  group('WalletRemoteDataSource play calls', () {
    late ModuleTestKit kit;
    late WalletRemoteDataSource remote;

    setUp(() {
      kit = ModuleTestKit();
      remote = WalletRemoteDataSource(kit.api);
    });
    tearDown(() => kit.dispose());

    test('createPlayOrder posts package and idempotency key', () async {
      kit.adapter.reply('POST', '/wallet/play/orders', 201, {
        'data': {
          'order': orderJson('created'),
          'play': {'product_id': 'coins_starter'},
        },
      });
      final json = await remote.createPlayOrder(
        packageId: 3,
        idempotencyKey: 'key-1',
      );
      expect(kit.adapter.sent('POST', '/wallet/play/orders').single.json, {
        'package_id': 3,
        'idempotency_key': 'key-1',
      });
      expect(PlayOrderModel.fromJson(json).productId, 'coins_starter');
    });

    test('createPlayOrder errors keep status and reason', () async {
      final cases = {
        403: ('play_billing_disabled', ApiErrorKind.forbidden),
        409: ('order_expired', ApiErrorKind.conflict),
        429: ('payments_paused', ApiErrorKind.rateLimited),
        503: (null, ApiErrorKind.unavailable),
      };
      for (final entry in cases.entries) {
        final (reason, kind) = entry.value;
        kit.adapter.reply('POST', '/wallet/play/orders', entry.key, {
          'message': 'no',
          'reason': ?reason,
        });
        await expectLater(
          remote.createPlayOrder(packageId: 1, idempotencyKey: 'k'),
          throwsA(
            isA<ApiException>()
                .having((e) => e.kind, 'kind', kind)
                .having((e) => e.statusCode, 'status', entry.key)
                .having((e) => e.reason, 'reason', reason),
          ),
          reason: '${entry.key}',
        );
      }
    });

    test(
      'verifyPlayPurchase posts token and product, parses 200 and 202',
      () async {
        kit.adapter.reply('POST', '/wallet/play/purchases', 200, {
          'data': {
            'order': orderJson('paid'),
            'wallet': {'balance': 99},
            'consumed': true,
          },
        });
        final ok = PlayVerifyResultModel.fromJson(
          await remote.verifyPlayPurchase(
            purchaseToken: 'tok',
            productId: 'coins_starter',
          ),
        );
        expect(kit.adapter.sent('POST', '/wallet/play/purchases').single.json, {
          'purchase_token': 'tok',
          'product_id': 'coins_starter',
        });
        expect(ok.pending, isFalse);
        expect(ok.balance, 99);

        kit.adapter.reply('POST', '/wallet/play/purchases', 202, {
          'data': {'order': orderJson('processing')},
        });
        final accepted = PlayVerifyResultModel.fromJson(
          await remote.verifyPlayPurchase(
            purchaseToken: 'tok',
            productId: 'coins_starter',
          ),
        );
        expect(accepted.pending, isTrue);
      },
    );

    test('verifyPlayPurchase 422 reasons and retryable 502/503', () async {
      for (final reason in [
        'purchase_mismatch',
        'purchase_cancelled',
        'test_purchase_refused',
        'quantity_unsupported',
        'order_closed',
      ]) {
        kit.adapter.reply('POST', '/wallet/play/purchases', 422, {
          'message': 'bad',
          'reason': reason,
        });
        await expectLater(
          remote.verifyPlayPurchase(purchaseToken: 't', productId: 'p'),
          throwsA(
            isA<ApiException>()
                .having((e) => e.kind, 'kind', ApiErrorKind.validation)
                .having(
                  (e) => PlayPurchaseRejection.fromReason(e.reason),
                  'rejection',
                  isNot(PlayPurchaseRejection.other),
                ),
          ),
          reason: reason,
        );
      }
      for (final status in [502, 503]) {
        kit.adapter.reply('POST', '/wallet/play/purchases', status, {
          'message': 'later',
        });
        await expectLater(
          remote.verifyPlayPurchase(purchaseToken: 't', productId: 'p'),
          throwsA(
            isA<ApiException>().having(
              (e) => e.kind,
              'kind',
              ApiErrorKind.unavailable,
            ),
          ),
          reason: '$status',
        );
      }
    });
  });
}
