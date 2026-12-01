import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/network/customer_api.dart';
import 'package:luvzy_app/features/session/session_controller.dart';
import 'package:luvzy_app/features/wallet/data/alternative_billing.dart';
import 'package:luvzy_app/features/wallet/data/razorpay_gateway.dart';
import 'package:luvzy_app/features/wallet/data/wallet_models.dart';
import 'package:luvzy_app/features/wallet/presentation/state/wallet_providers.dart';

import 'support/fakes.dart';

const _package = CoinPackage(
  id: 1,
  code: 'STARTER',
  name: 'Starter',
  coins: 100,
  bonusCoins: 10,
  totalCoins: 110,
  priceMinor: 2000,
  currency: 'INR',
);

Map<String, Object?> _order(String status, {String? reason}) => {
  'id': 12,
  'status': status,
  'package_name': 'Starter',
  'coins': 110,
  'amount_minor': 2000,
  'price': '20.00',
  'currency': 'INR',
  'failure_reason': reason,
};

const _checkout = {
  'key': 'rzp_test_abc',
  'order_id': 'order_ABC',
  'amount': 2000,
  'currency': 'INR',
  'name': 'Luvzy',
  'description': 'Starter · 110 coins',
  'prefill': {'name': 'Asha', 'contact': '+919999999999'},
  'notes': {'purchase_id': '12'},
};

void main() {
  test('the compile-time lock defaults to off', () {
    expect(kRazorpayCheckoutCompiledIn, isFalse);
  });

  test(
    'lock off: no order request and no Checkout though server enabled',
    () async {
      final transport = FakeTransport()
        ..reply('GET', '/wallet', 200, {
          'data': {
            'balance': 1,
            'payments': {'enabled': true, 'provider': 'razorpay'},
          },
        });
      final razorpay = FakeRazorpay();
      final container = ProviderContainer(
        overrides: [
          customerApiProvider.overrideWithValue(testApi(transport)),
          sessionControllerProvider.overrideWith(FixedSession.new),
          razorpayGatewayProvider.overrideWithValue(razorpay),
          alternativeBillingProvider.overrideWithValue(
            FakeAlternativeBilling(),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.listen(purchaseControllerProvider, (_, __) {});
      await container.read(walletProvider.future);
      await container.read(purchaseControllerProvider.notifier).buy(_package);
      final state = container.read(purchaseControllerProvider);
      expect(state.phase, PurchasePhase.unavailable);
      expect(state.message, 'Coin purchases are not available in the app yet.');
      expect(transport.sent('POST', '/wallet/orders'), isEmpty);
      expect(razorpay.opened, isEmpty);
      expect(container.read(coinCheckoutAvailableProvider), isFalse);
    },
  );

  test('payments info parses platform and unavailable_reason', () {
    final info = PaymentsInfo.fromJson({
      'enabled': false,
      'platform': 'android',
      'unavailable_reason': 'billing_not_enrolled',
    });
    expect(info.platform, 'android');
    expect(info.unavailableReason, 'billing_not_enrolled');
    expect(info.isPlatformBlocked, isTrue);
    expect(PaymentsInfo.fromJson({'enabled': true}).platform, isNull);
  });

  late FakeTransport transport;
  late FakeRazorpay razorpay;
  late FakeAlternativeBilling billing;
  late ProviderContainer container;

  setUp(() {
    transport = FakeTransport()
      ..reply('GET', '/wallet', 200, {
        'data': {
          'balance': 610,
          'unit': 'COIN',
          'payments': {'enabled': true, 'provider': 'razorpay', 'mode': 'test'},
        },
      })
      ..reply('POST', '/wallet/orders', 201, {
        'data': {'order': _order('created'), 'checkout': _checkout},
      })
      ..reply('POST', '/wallet/orders/12/failure', 200, {});
    razorpay = FakeRazorpay();
    billing = FakeAlternativeBilling();
    container = ProviderContainer(
      overrides: [
        razorpayCheckoutEnabledProvider.overrideWithValue(true),
        alternativeBillingProvider.overrideWithValue(billing),
        customerApiProvider.overrideWithValue(testApi(transport)),
        sessionControllerProvider.overrideWith(FixedSession.new),
        razorpayGatewayProvider.overrideWithValue(razorpay),
        purchaseTimingsProvider.overrideWithValue(
          const PurchaseTimings(pollInterval: Duration.zero, maxPolls: 3),
        ),
      ],
    );
    container.listen(purchaseControllerProvider, (_, __) {});
    container.listen(walletProvider, (_, __) {});
  });

  tearDown(() => container.dispose());

  Future<void> until(bool Function() done) async {
    for (var i = 0; i < 200 && !done(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 1));
    }
    expect(done(), isTrue, reason: 'state never settled');
  }

  PurchaseState purchase() => container.read(purchaseControllerProvider);
  PurchaseController controller() =>
      container.read(purchaseControllerProvider.notifier);

  Future<void> startCheckout() async {
    await container.read(walletProvider.future);
    await controller().buy(_package);
  }

  test('wallet exposes the server balance and payments mode', () async {
    final summary = await container.read(walletProvider.future);
    expect(summary?.balance, 610);
    expect(summary?.payments.enabled, isTrue);
    expect(summary?.payments.isTestMode, isTrue);
    expect(container.read(walletBalanceProvider), 610);
  });

  test(
    'order creation sends a uuid idempotency key and opens Checkout',
    () async {
      await startCheckout();
      expect(purchase().phase, PurchasePhase.awaitingCheckout);
      final body = transport.bodyOf(
        transport.sent('POST', '/wallet/orders').single,
      );
      expect(body['package_id'], 1);
      expect(
        body['idempotency_key'],
        matches(
          RegExp(
            r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
          ),
        ),
      );
      expect(razorpay.opened.single, {
        'key': 'rzp_test_abc',
        'amount': 2000,
        'currency': 'INR',
        'order_id': 'order_ABC',
        'name': 'Luvzy',
        'description': 'Starter · 110 coins',
        'prefill': {'name': 'Asha', 'contact': '+919999999999'},
        'notes': {'purchase_id': '12'},
      });
    },
  );

  test('success verifies on the server and updates the balance', () async {
    transport.reply('POST', '/wallet/orders/12/verify', 200, {
      'data': {
        'order': _order('paid'),
        'wallet': {'balance': 720},
      },
    });
    await startCheckout();
    razorpay.emit(
      const RazorpaySuccess(
        paymentId: 'pay_1',
        orderId: 'order_ABC',
        signature: 'sig',
      ),
    );
    await until(() => purchase().phase == PurchasePhase.succeeded);
    expect(purchase().coinsAdded, 110);
    expect(container.read(walletBalanceProvider), 720);
    expect(
      transport.bodyOf(
        transport.sent('POST', '/wallet/orders/12/verify').single,
      ),
      {
        'razorpay_order_id': 'order_ABC',
        'razorpay_payment_id': 'pay_1',
        'razorpay_signature': 'sig',
      },
    );
  });

  test('202 processing polls the order until it is paid', () async {
    var polls = 0;
    transport
      ..reply('POST', '/wallet/orders/12/verify', 202, {
        'data': {'order': _order('processing')},
      })
      ..on('GET', '/wallet/orders/12', (_) {
        polls++;
        return jsonResponse(200, {
          'data': {'order': _order(polls < 2 ? 'processing' : 'paid')},
        });
      });
    await startCheckout();
    razorpay.emit(
      const RazorpaySuccess(
        paymentId: 'pay_1',
        orderId: 'order_ABC',
        signature: 's',
      ),
    );
    await until(() => purchase().phase == PurchasePhase.processing);
    await until(() => purchase().phase == PurchasePhase.succeeded);
    expect(polls, 2);
    // No balance in the poll response, so the wallet is re-read.
    expect(transport.sent('GET', '/wallet').length, greaterThanOrEqualTo(2));
  });

  test('a payment that never settles ends as pending, not failed', () async {
    transport
      ..reply('POST', '/wallet/orders/12/verify', 202, {
        'data': {'order': _order('processing')},
      })
      ..reply('GET', '/wallet/orders/12', 200, {
        'data': {'order': _order('processing')},
      });
    await startCheckout();
    razorpay.emit(
      const RazorpaySuccess(
        paymentId: 'p',
        orderId: 'order_ABC',
        signature: 's',
      ),
    );
    await until(() => purchase().phase == PurchasePhase.pending);
    expect(purchase().busy, isFalse);
    expect(transport.sent('GET', '/wallet/orders/12').length, 3);
  });

  test('network loss during verify falls back to polling the order', () async {
    transport
      ..on(
        'POST',
        '/wallet/orders/12/verify',
        (_) => throw TimeoutException('slow'),
      )
      ..reply('GET', '/wallet/orders/12', 200, {
        'data': {'order': _order('paid')},
      });
    await startCheckout();
    razorpay.emit(
      const RazorpaySuccess(
        paymentId: 'p',
        orderId: 'order_ABC',
        signature: 's',
      ),
    );
    await until(() => purchase().phase == PurchasePhase.succeeded);
  });

  test('signature mismatch (422) fails without polling', () async {
    transport.reply('POST', '/wallet/orders/12/verify', 422, {
      'message': 'Payment signature mismatch.',
    });
    await startCheckout();
    razorpay.emit(
      const RazorpaySuccess(
        paymentId: 'p',
        orderId: 'order_ABC',
        signature: 'bad',
      ),
    );
    await until(() => purchase().phase == PurchasePhase.failed);
    expect(purchase().message, 'Payment signature mismatch.');
    expect(transport.sent('GET', '/wallet/orders/12'), isEmpty);
  });

  test(
    'dismissing Checkout records a cancelled failure and is retryable',
    () async {
      await startCheckout();
      razorpay.emit(
        const RazorpayFailure(
          code: 2,
          message: 'Payment cancelled',
          cancelled: true,
        ),
      );
      await until(() => purchase().phase == PurchasePhase.cancelled);
      final body = transport.bodyOf(
        transport.sent('POST', '/wallet/orders/12/failure').single,
      );
      expect(body['reason'], 'cancelled');
      expect(purchase().busy, isFalse);
      // Retrying reuses the same idempotency key so the server returns the same order.
      await controller().buy(_package);
      final keys = transport
          .sent('POST', '/wallet/orders')
          .map((r) => transport.bodyOf(r)['idempotency_key'])
          .toSet();
      expect(keys.length, 1);
    },
  );

  Iterable<Object?> orderKeys() => transport
      .sent('POST', '/wallet/orders')
      .map((r) => transport.bodyOf(r)['idempotency_key']);

  Future<void> settleAsPending() async {
    transport
      ..reply('POST', '/wallet/orders/12/verify', 202, {
        'data': {'order': _order('processing')},
      })
      ..reply('GET', '/wallet/orders/12', 200, {
        'data': {'order': _order('processing')},
      });
    await startCheckout();
    razorpay.emit(
      const RazorpaySuccess(
        paymentId: 'p',
        orderId: 'order_ABC',
        signature: 's',
      ),
    );
    await until(() => purchase().phase == PurchasePhase.pending);
    controller().acknowledge();
  }

  test('a pending purchase drops its idempotency key', () async {
    await settleAsPending();
    await controller().buy(_package);
    final keys = orderKeys().toList();
    expect(keys, hasLength(2));
    expect(keys.first, isNot(keys.last));
  });

  test('a failed payment drops its idempotency key', () async {
    await startCheckout();
    razorpay.emit(
      const RazorpayFailure(code: 1, message: 'Declined', cancelled: false),
    );
    await until(() => purchase().phase == PurchasePhase.failed);
    controller().acknowledge();
    await controller().buy(_package);
    expect(orderKeys().toSet(), hasLength(2));
  });

  test('an external wallet result drops its idempotency key', () async {
    await startCheckout();
    razorpay.emit(const RazorpayExternalWallet('paytm'));
    await until(() => purchase().phase == PurchasePhase.failed);
    controller().acknowledge();
    await controller().buy(_package);
    expect(orderKeys().toSet(), hasLength(2));
  });

  for (final status in ['paid', 'processing']) {
    test('a replayed $status order with no checkout refreshes the wallet and '
        'does not open Checkout', () async {
      await settleAsPending();
      final walletReads = transport.sent('GET', '/wallet').length;
      transport.reply('POST', '/wallet/orders', 200, {
        'data': {'order': _order(status), 'checkout': null},
      });
      await controller().buy(_package);
      expect(razorpay.opened, hasLength(1), reason: 'only the first open');
      expect(purchase().phase, PurchasePhase.pending);
      expect(purchase().message, contains('still being confirmed'));
      expect(purchase().busy, isFalse);
      expect(transport.sent('GET', '/wallet').length, greaterThan(walletReads));
      // The replayed order does not pin the pack: the next try is fresh.
      controller().acknowledge();
      transport.reply('POST', '/wallet/orders', 201, {
        'data': {'order': _order('created'), 'checkout': _checkout},
      });
      await controller().buy(_package);
      expect(purchase().phase, PurchasePhase.awaitingCheckout);
      expect(razorpay.opened, hasLength(2));
      expect(orderKeys().toSet(), hasLength(3));
    });
  }

  test('an order with an empty checkout key is not opened', () async {
    transport.reply('POST', '/wallet/orders', 201, {
      'data': {
        'order': _order('created'),
        'checkout': {..._checkout, 'key': '', 'order_id': ''},
      },
    });
    await container.read(walletProvider.future);
    await controller().buy(_package);
    expect(razorpay.opened, isEmpty);
    expect(purchase().phase, PurchasePhase.pending);
  });

  test('a failed payment is reported with its code and description', () async {
    await startCheckout();
    razorpay.emit(
      const RazorpayFailure(
        code: 1,
        message: 'Card declined',
        cancelled: false,
      ),
    );
    await until(() => purchase().phase == PurchasePhase.failed);
    expect(purchase().message, 'Card declined');
    final body = transport.bodyOf(
      transport.sent('POST', '/wallet/orders/12/failure').single,
    );
    expect(body['reason'], 'failed');
    expect(body['code'], '1');
    expect(body['description'], 'Card declined');
  });

  test('external wallet selection is reported as a failure', () async {
    await startCheckout();
    razorpay.emit(const RazorpayExternalWallet('paytm'));
    await until(() => purchase().phase == PurchasePhase.failed);
    final body = transport.bodyOf(
      transport.sent('POST', '/wallet/orders/12/failure').single,
    );
    expect(body['code'], 'EXTERNAL_WALLET');
    expect(body['description'], contains('paytm'));
  });

  test('payments disabled (503) surfaces the unavailable state', () async {
    transport.reply('POST', '/wallet/orders', 503, {
      'message': 'Payments are not configured.',
    });
    await container.read(walletProvider.future);
    await controller().buy(_package);
    expect(purchase().phase, PurchasePhase.unavailable);
    expect(purchase().message, 'Payments are not configured.');
    expect(razorpay.opened, isEmpty);
  });

  test('403 platform_disabled is unavailable with neutral copy', () async {
    transport.reply('POST', '/wallet/orders', 403, {
      'message': 'Disabled for this platform.',
      'reason': 'platform_disabled',
    });
    await container.read(walletProvider.future);
    await controller().buy(_package);
    expect(purchase().phase, PurchasePhase.unavailable);
    expect(
      purchase().message,
      'Coin purchases are not available in the app yet.',
    );
    expect(razorpay.opened, isEmpty);
  });

  test('403 with another reason keeps the server message', () async {
    transport.reply('POST', '/wallet/orders', 403, {'message': 'Nope.'});
    await container.read(walletProvider.future);
    await controller().buy(_package);
    expect(purchase().phase, PurchasePhase.unavailable);
    expect(purchase().message, 'Nope.');
    expect(razorpay.opened, isEmpty);
  });

  test('android sends the alternative billing token with the order', () async {
    await startCheckout();
    expect(billing.asked.single.id, 1);
    final body = transport.bodyOf(
      transport.sent('POST', '/wallet/orders').single,
    );
    expect(body['external_transaction_token'], 'ext-token-1');
    expect(purchase().phase, PurchasePhase.awaitingCheckout);
  });

  for (final result in <AlternativeBillingResult>[
    const PlayBillingChosen(),
    const AlternativeBillingUnavailable(),
  ]) {
    test(
      '${result.runtimeType} creates no order and opens no Checkout',
      () async {
        billing.result = result;
        await startCheckout();
        expect(purchase().phase, PurchasePhase.unavailable);
        expect(transport.sent('POST', '/wallet/orders'), isEmpty);
        expect(razorpay.opened, isEmpty);
      },
    );
  }

  test('the default alternative billing is unavailable', () async {
    final result = await const UnavailableAlternativeBilling().chooseBilling(
      _package,
    );
    expect(result, isA<AlternativeBillingUnavailable>());
  });

  test('a second purchase cannot start while one is in progress', () async {
    await startCheckout();
    await controller().buy(_package);
    expect(transport.sent('POST', '/wallet/orders'), hasLength(1));
  });

  test('transactions paginate with Load more', () async {
    transport.on('GET', '/wallet/transactions', (request) {
      final page = int.parse(request.uri.queryParameters['page']!);
      return jsonResponse(200, {
        'data': [
          {
            'id': '$page',
            'direction': page == 1 ? 'credit' : 'debit',
            'coins': 110,
            'balance_after': 610,
            'type': 'purchase',
            'description': 'Entry $page',
            'created_at': '2026-11-19T10:00:00+00:00',
          },
        ],
        'meta': {
          'current_page': page,
          'last_page': 2,
          'per_page': 20,
          'total': 2,
        },
      });
    });
    container.listen(transactionsProvider, (_, __) {});
    await until(() => !container.read(transactionsProvider).loading);
    expect(
      container.read(transactionsProvider).items.single.description,
      'Entry 1',
    );
    expect(container.read(transactionsProvider).hasMore, isTrue);
    await container.read(transactionsProvider.notifier).loadMore();
    final state = container.read(transactionsProvider);
    expect(state.items.map((e) => e.description), ['Entry 1', 'Entry 2']);
    expect(state.items.last.isCredit, isFalse);
    expect(state.hasMore, isFalse);
  });
}
