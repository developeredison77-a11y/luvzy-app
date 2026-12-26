// Port of test/wallet_purchase_test.dart (commit 3b4607a) to PurchaseBloc.
// Old Riverpod PurchaseController scenarios keep their names; the bloc's
// states replace controller phases (see docs/ai/mobile-integration/test-map.md).
import 'dart:io';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/wallet/data/models/wallet_models.dart';
import 'package:luvzy_app/modules/wallet/data/services/unavailable_alternative_billing.dart';
import 'package:luvzy_app/modules/wallet/domain/entities/checkout.dart';
import 'package:luvzy_app/modules/wallet/domain/entities/coin_order.dart';
import 'package:luvzy_app/modules/wallet/domain/services/alternative_billing.dart';
import 'package:luvzy_app/modules/wallet/domain/services/play_billing.dart';
import 'package:luvzy_app/modules/wallet/domain/services/razorpay_gateway.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/create_coin_order.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/get_coin_order.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/report_coin_order_failure.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/verify_coin_order.dart';
import 'package:luvzy_app/modules/wallet/purchase/presentation/bloc/purchase_bloc.dart';
import 'package:luvzy_app/modules/wallet/purchase/presentation/bloc/purchase_event.dart';
import 'package:luvzy_app/modules/wallet/purchase/presentation/bloc/purchase_state.dart';
import 'package:luvzy_app/modules/wallet/purchase/presentation/widgets/purchase_notice.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/support/module_test_kit.dart';
import '../../fakes/wallet/wallet_kit.dart';

const _success = RazorpaySuccess(
  paymentId: 'pay_1',
  orderId: 'order_ABC',
  signature: 'sig',
);

void main() {
  late PurchaseRig rig;
  late FakeHttpAdapter adapter;

  PurchaseBloc bloc() => rig.bloc;

  void build({bool checkoutEnabled = true}) {
    final kit = ModuleTestKit();
    adapter = kit.adapter
      ..reply('POST', '/wallet/orders', 201, {
        'data': {'order': orderJson('created'), 'checkout': checkoutJson},
      })
      ..reply('POST', '/wallet/orders/12/failure', 200, {});
    rig = PurchaseRig(kit, checkoutEnabled: checkoutEnabled);
  }

  setUp(build);
  tearDown(() => rig.dispose());

  /// The next state of type [T]; call it before the action that causes it.
  Future<T> next<T extends PurchaseState>() async =>
      (await bloc().stream.firstWhere((s) => s is T)) as T;

  Future<void> startCheckout({String? platform}) async {
    final ready = bloc().stream.firstWhere(
      (s) =>
          s is PurchaseInProgress && s.phase == PurchasePhase.awaitingCheckout,
    );
    bloc().add(PurchaseRequested(starterPack, platform: platform));
    await ready;
  }

  /// Emits a Checkout result and waits for the bloc's next [T].
  Future<T> checkoutResult<T extends PurchaseState>(RazorpayEvent event) {
    final result = next<T>();
    rig.gateway.emit(event);
    return result;
  }

  /// Buys the pack and waits for the finished state [T].
  Future<T> buy<T extends PurchaseState>({String? platform}) {
    final result = next<T>();
    bloc().add(PurchaseRequested(starterPack, platform: platform));
    return result;
  }

  Future<void> acknowledge() async {
    final idle = next<PurchaseIdle>();
    bloc().add(const PurchaseAcknowledged());
    await idle;
  }

  Iterable<Object?> orderKeys() => adapter
      .sent('POST', '/wallet/orders')
      .map((r) => r.json['idempotency_key']);

  void verifyProcessing() {
    adapter
      ..reply('POST', '/wallet/orders/12/verify', 202, {
        'data': {'order': orderJson('processing')},
      })
      ..reply('GET', '/wallet/orders/12', 200, {
        'data': {'order': orderJson('processing')},
      });
  }

  /// Checkout succeeds, the server keeps answering `processing`, and the
  /// purchase ends as pending (its key is dropped).
  Future<void> settleAsPending() async {
    verifyProcessing();
    await startCheckout();
    await checkoutResult<PurchasePending>(
      const RazorpaySuccess(
        paymentId: 'p',
        orderId: 'order_ABC',
        signature: 's',
      ),
    );
    await acknowledge();
  }

  test(
    'another Checkout\'s payment is never verified against this order',
    () async {
      adapter.reply('POST', '/wallet/orders/12/verify', 200, {
        'data': {'order': orderJson('paid')},
      });
      await startCheckout();
      // A second page's Checkout on the shared gateway paid its own order.
      rig.gateway.emit(
        const RazorpaySuccess(
          paymentId: 'p2',
          orderId: 'order_OTHER',
          signature: 's2',
        ),
      );
      await pumpEventQueue();
      expect(adapter.sent('POST', '/wallet/orders/12/verify'), isEmpty);
      expect(
        bloc().state,
        const PurchaseInProgress(PurchasePhase.awaitingCheckout),
      );
      // Its own payment still verifies.
      await checkoutResult<PurchaseSucceeded>(
        const RazorpaySuccess(
          paymentId: 'p',
          orderId: 'order_ABC',
          signature: 's',
        ),
      );
      expect(adapter.sent('POST', '/wallet/orders/12/verify'), hasLength(1));
    },
  );

  test('payments info parses platform and unavailable_reason', () {
    final info = PaymentsInfoModel.fromJson({
      'enabled': false,
      'platform': 'android',
      'unavailable_reason': 'billing_not_enrolled',
    });
    expect(info.platform, 'android');
    expect(info.unavailableReason, 'billing_not_enrolled');
    expect(info.isPlatformBlocked, isTrue);
    final plain = PaymentsInfoModel.fromJson({'enabled': true});
    expect(plain.platform, isNull);
    expect(plain.isPlatformBlocked, isFalse);
  });

  test(
    'order creation sends a uuid idempotency key and opens Checkout',
    () async {
      await startCheckout();
      expect(
        bloc().state,
        const PurchaseInProgress(PurchasePhase.awaitingCheckout),
      );
      final body = adapter.sent('POST', '/wallet/orders').single.json;
      expect(body['package_id'], 1);
      expect(
        body['idempotency_key'],
        matches(
          RegExp(
            r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
          ),
        ),
      );
      expect(body.containsKey('external_transaction_token'), isFalse);
      expect(rig.gateway.opened.single, {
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
    adapter.reply('POST', '/wallet/orders/12/verify', 200, {
      'data': {
        'order': orderJson('paid'),
        'wallet': {'balance': 720},
      },
    });
    await startCheckout();
    final done = await checkoutResult<PurchaseSucceeded>(_success);
    expect(done.coinsAdded, 110);
    expect(done.balance, 720);
    expect(adapter.sent('POST', '/wallet/orders/12/verify').single.json, {
      'razorpay_order_id': 'order_ABC',
      'razorpay_payment_id': 'pay_1',
      'razorpay_signature': 'sig',
    });
    expect(adapter.sent('GET', '/wallet/orders/12'), isEmpty);
  });

  test(
    'verify falls back to the server order id when Checkout sent none',
    () async {
      adapter.reply('POST', '/wallet/orders/12/verify', 200, {
        'data': {'order': orderJson('paid')},
      });
      await startCheckout();
      await checkoutResult<PurchaseSucceeded>(
        const RazorpaySuccess(
          paymentId: 'pay_9',
          orderId: null,
          signature: 's',
        ),
      );
      expect(
        adapter.sent('POST', '/wallet/orders/12/verify').single.json,
        containsPair('razorpay_order_id', 'order_ABC'),
      );
    },
  );

  test('202 processing polls the order until it is paid', () async {
    var polls = 0;
    adapter
      ..reply('POST', '/wallet/orders/12/verify', 202, {
        'data': {'order': orderJson('processing')},
      })
      ..on('GET', '/wallet/orders/12', (_) {
        polls++;
        return FakeResponse.json(200, {
          'data': {'order': orderJson(polls < 2 ? 'processing' : 'paid')},
        });
      });
    await startCheckout();
    final states = <PurchaseState>[];
    final sub = bloc().stream.listen(states.add);
    addTearDown(sub.cancel);
    final done = await checkoutResult<PurchaseSucceeded>(_success);
    expect(states.length, 3);
    expect(states[0], const PurchaseInProgress(PurchasePhase.verifying));
    expect(states[1], const PurchaseInProgress(PurchasePhase.processing));
    expect(polls, 2);
    // The poll answer carries no balance: the page re-reads the wallet.
    expect(done, const PurchaseSucceeded(coinsAdded: 110));
  });

  test('a payment that never settles ends as pending, not failed', () async {
    verifyProcessing();
    await startCheckout();
    await checkoutResult<PurchasePending>(_success);
    expect(bloc().state, const PurchasePending());
    expect(adapter.sent('GET', '/wallet/orders/12'), hasLength(3));
  });

  test('network loss during verify falls back to polling the order', () async {
    adapter
      ..on(
        'POST',
        '/wallet/orders/12/verify',
        (_) => throw const SocketException('offline'),
      )
      ..reply('GET', '/wallet/orders/12', 200, {
        'data': {'order': orderJson('paid')},
      });
    await startCheckout();
    final done = await checkoutResult<PurchaseSucceeded>(_success);
    expect(done.coinsAdded, 110);
    expect(done.balance, isNull);
    expect(adapter.sent('GET', '/wallet/orders/12'), hasLength(1));
  });

  test('a polled order the server failed ends as not completed', () async {
    adapter
      ..reply('POST', '/wallet/orders/12/verify', 202, {
        'data': {'order': orderJson('processing')},
      })
      ..reply('GET', '/wallet/orders/12', 200, {
        'data': {'order': orderJson('failed', reason: 'Bank declined.')},
      });
    await startCheckout();
    final failed = await checkoutResult<PurchaseFailed>(_success);
    expect(failed.reason, PurchaseFailureReason.notCompleted);
    expect(failed.message, 'Bank declined.');
  });

  test('signature mismatch (422) fails without polling', () async {
    adapter.reply('POST', '/wallet/orders/12/verify', 422, {
      'message': 'Payment signature mismatch.',
    });
    await startCheckout();
    final failed = await checkoutResult<PurchaseFailed>(
      const RazorpaySuccess(
        paymentId: 'p',
        orderId: 'order_ABC',
        signature: 'bad',
      ),
    );
    expect(failed.reason, PurchaseFailureReason.requestFailed);
    expect(failed.failure?.statusCode, 422);
    expect(failed.failure?.serverMessage, 'Payment signature mismatch.');
    expect(
      purchaseNotice(appText, failed)?.text,
      'Payment signature mismatch.',
    );
    expect(adapter.sent('GET', '/wallet/orders/12'), isEmpty);
  });

  test(
    'dismissing Checkout records a cancelled failure and is retryable',
    () async {
      await startCheckout();
      await checkoutResult<PurchaseCancelled>(
        const RazorpayFailure(
          code: 2,
          message: 'Payment cancelled',
          cancelled: true,
        ),
      );
      final body = adapter
          .sent('POST', '/wallet/orders/12/failure')
          .single
          .json;
      expect(body['reason'], 'cancelled');
      expect(bloc().state, const PurchaseCancelled());
      // Retrying reuses the same idempotency key, so the server returns the
      // same order.
      await startCheckout();
      expect(adapter.sent('POST', '/wallet/orders'), hasLength(2));
      expect(orderKeys().toSet(), hasLength(1));
    },
  );

  test('a pending purchase drops its idempotency key', () async {
    await settleAsPending();
    await startCheckout();
    final keys = orderKeys().toList();
    expect(keys, hasLength(2));
    expect(keys.first, isNot(keys.last));
  });

  test('a failed payment drops its idempotency key', () async {
    await startCheckout();
    await checkoutResult<PurchaseFailed>(
      const RazorpayFailure(code: 1, message: 'Declined', cancelled: false),
    );
    await acknowledge();
    await startCheckout();
    expect(orderKeys().toSet(), hasLength(2));
  });

  test('an external wallet result drops its idempotency key', () async {
    await startCheckout();
    await checkoutResult<PurchaseFailed>(const RazorpayExternalWallet('paytm'));
    await acknowledge();
    await startCheckout();
    expect(orderKeys().toSet(), hasLength(2));
  });

  for (final status in ['paid', 'processing']) {
    test('a replayed $status order with no checkout refreshes the wallet and '
        'does not open Checkout', () async {
      await settleAsPending();
      adapter.reply('POST', '/wallet/orders', 200, {
        'data': {'order': orderJson(status), 'checkout': null},
      });
      await buy<PurchasePending>();
      expect(rig.gateway.opened, hasLength(1), reason: 'only the first open');
      expect(
        purchaseNotice(appText, bloc().state)?.text,
        appText.walletPurchasePending,
      );
      // The replayed order does not pin the pack: the next try is fresh.
      await acknowledge();
      adapter.reply('POST', '/wallet/orders', 201, {
        'data': {'order': orderJson('created'), 'checkout': checkoutJson},
      });
      await startCheckout();
      expect(rig.gateway.opened, hasLength(2));
      expect(orderKeys().toSet(), hasLength(3));
    });
  }

  test('an order with an empty checkout key is not opened', () async {
    adapter.reply('POST', '/wallet/orders', 201, {
      'data': {
        'order': orderJson('created'),
        'checkout': {...checkoutJson, 'key': '', 'order_id': ''},
      },
    });
    await buy<PurchasePending>();
    expect(rig.gateway.opened, isEmpty);
  });

  test('a failed payment is reported with its code and description', () async {
    await startCheckout();
    final failed = await checkoutResult<PurchaseFailed>(
      const RazorpayFailure(
        code: 1,
        message: 'Card declined',
        cancelled: false,
      ),
    );
    expect(failed.reason, PurchaseFailureReason.declined);
    expect(failed.message, 'Card declined');
    expect(purchaseNotice(appText, failed)?.text, 'Card declined');
    final body = adapter.sent('POST', '/wallet/orders/12/failure').single.json;
    expect(body['reason'], 'failed');
    expect(body['code'], '1');
    expect(body['description'], 'Card declined');
  });

  test(
    'a Checkout that could not open fails as checkout unavailable',
    () async {
      await startCheckout();
      final failed = await checkoutResult<PurchaseFailed>(
        const RazorpayFailure(
          code: null,
          message: null,
          cancelled: false,
          couldNotOpen: true,
        ),
      );
      expect(failed.reason, PurchaseFailureReason.checkoutUnavailable);
    },
  );

  test('external wallet selection is reported as a failure', () async {
    await startCheckout();
    final failed = await checkoutResult<PurchaseFailed>(
      const RazorpayExternalWallet('paytm'),
    );
    expect(failed.reason, PurchaseFailureReason.walletUnsupported);
    final body = adapter.sent('POST', '/wallet/orders/12/failure').single.json;
    expect(body['code'], 'EXTERNAL_WALLET');
    expect(body['description'], contains('paytm'));
  });

  test('payments disabled (503) surfaces the unavailable state', () async {
    adapter.reply('POST', '/wallet/orders', 503, {
      'message': 'Payments are not configured.',
    });
    final unavailable = await buy<PurchaseUnavailable>();
    expect(unavailable.reason, PurchaseUnavailableReason.server);
    expect(unavailable.failure?.kind, FailureKind.unavailable);
    expect(
      purchaseNotice(appText, unavailable)?.text,
      'Payments are not configured.',
    );
    expect(rig.gateway.opened, isEmpty);
  });

  test('403 platform_disabled is unavailable with neutral copy', () async {
    adapter.reply('POST', '/wallet/orders', 403, {
      'message': 'Disabled for this platform.',
      'reason': 'platform_disabled',
    });
    final unavailable = await buy<PurchaseUnavailable>();
    expect(unavailable.reason, PurchaseUnavailableReason.notInApp);
    final notice = purchaseNotice(appText, unavailable);
    expect(notice?.text, appText.walletPurchasesNotInAppMessage);
    expect(notice?.type, AppToastType.info);
    expect(rig.gateway.opened, isEmpty);
  });

  test('403 billing_not_enrolled is unavailable with neutral copy', () async {
    adapter.reply('POST', '/wallet/orders', 403, {
      'message': 'Not enrolled.',
      'reason': 'billing_not_enrolled',
    });
    final unavailable = await buy<PurchaseUnavailable>();
    expect(unavailable.reason, PurchaseUnavailableReason.notInApp);
  });

  test('403 with another reason keeps the server message', () async {
    adapter.reply('POST', '/wallet/orders', 403, {'message': 'Nope.'});
    final unavailable = await buy<PurchaseUnavailable>();
    expect(unavailable.reason, PurchaseUnavailableReason.server);
    final notice = purchaseNotice(appText, unavailable);
    expect(notice?.text, 'Nope.');
    expect(notice?.type, AppToastType.error);
    expect(rig.gateway.opened, isEmpty);
  });

  test('a closed order (409) drops its idempotency key', () async {
    adapter.reply('POST', '/wallet/orders', 409, {
      'message': 'This order has expired.',
    });
    await buy<PurchaseFailed>();
    await acknowledge();
    adapter.reply('POST', '/wallet/orders', 201, {
      'data': {'order': orderJson('created'), 'checkout': checkoutJson},
    });
    await startCheckout();
    expect(orderKeys().toSet(), hasLength(2));
  });

  test('a refused order (422) keeps its idempotency key', () async {
    adapter.reply('POST', '/wallet/orders', 422, {'message': 'Bad pack.'});
    await buy<PurchaseFailed>();
    await acknowledge();
    adapter.reply('POST', '/wallet/orders', 201, {
      'data': {'order': orderJson('created'), 'checkout': checkoutJson},
    });
    await startCheckout();
    expect(orderKeys().toSet(), hasLength(1));
  });

  test('a refused order (422) fails as a request failure', () async {
    adapter.reply('POST', '/wallet/orders', 422, {'message': 'Bad pack.'});
    final failed = await buy<PurchaseFailed>();
    expect(failed.reason, PurchaseFailureReason.requestFailed);
    expect(failed.failure?.serverMessage, 'Bad pack.');
  });

  test(
    'lock off: no order request and no Checkout though server enabled',
    () async {
      await rig.dispose();
      build(checkoutEnabled: false);
      final unavailable = await buy<PurchaseUnavailable>(platform: 'android');
      expect(unavailable.reason, PurchaseUnavailableReason.notInApp);
      expect(adapter.sent('POST', '/wallet/orders'), isEmpty);
      expect(rig.gateway.opened, isEmpty);
      expect(rig.billing.asked, isEmpty);
    },
  );

  test('android sends the alternative billing token with the order', () async {
    await startCheckout(platform: 'android');
    expect(rig.billing.asked.single.id, 1);
    final body = adapter.sent('POST', '/wallet/orders').single.json;
    expect(body['external_transaction_token'], 'ext-token-1');
    expect(
      bloc().state,
      const PurchaseInProgress(PurchasePhase.awaitingCheckout),
    );
  });

  for (final result in <AlternativeBillingResult>[
    const PlayBillingChosen(
      PlayPurchase(
        purchaseToken: 'tok',
        productIds: ['coins_starter'],
        purchaseState: PlayPurchaseState.purchased,
      ),
    ),
    const AlternativeBillingUnavailable(),
  ]) {
    test(
      '${result.runtimeType} creates no order and opens no Checkout',
      () async {
        rig.billing.result = result;
        final unavailable = await buy<PurchaseUnavailable>(platform: 'android');
        expect(unavailable.reason, PurchaseUnavailableReason.notInApp);
        expect(rig.billing.asked, hasLength(1));
        expect(adapter.sent('POST', '/wallet/orders'), isEmpty);
        expect(rig.gateway.opened, isEmpty);
      },
    );
  }

  test('the default alternative billing is unavailable', () async {
    final result = await const UnavailableAlternativeBilling().chooseBilling(
      starterPack,
    );
    expect(result, isA<AlternativeBillingUnavailable>());
  });

  test('a second purchase cannot start while one is in progress', () async {
    await startCheckout();
    bloc().add(const PurchaseRequested(starterPack));
    // Events are handled in order: once the Checkout result below has been
    // handled, the second request has been handled (and refused) before it.
    adapter.reply('POST', '/wallet/orders/12/verify', 200, {
      'data': {'order': orderJson('paid')},
    });
    await checkoutResult<PurchaseSucceeded>(_success);
    expect(adapter.sent('POST', '/wallet/orders'), hasLength(1));
    expect(rig.gateway.opened, hasLength(1));
  });

  test('a Checkout result with no order in progress is ignored', () async {
    // Handled in order: the stray result is dropped before this request.
    rig.gateway.emit(_success);
    await startCheckout();
    expect(adapter.sent('POST', '/wallet/orders/12/verify'), isEmpty);
    expect(adapter.sent('POST', '/wallet/orders'), hasLength(1));
  });

  group('with a fake clock', () {
    PurchaseBloc scripted(
      ScriptedWalletRepository repo,
      FakeRazorpayGateway gateway,
    ) => PurchaseBloc(
      checkoutEnabled: true,
      gateway: gateway,
      billing: FakeAlternativeBilling(),
      createOrder: CreateCoinOrder(repo),
      verifyOrder: VerifyCoinOrder(repo),
      reportFailure: ReportCoinOrderFailure(repo),
      getOrder: GetCoinOrder(repo),
      platformName: () => 'ios',
      newKey: () => 'key',
    );

    ScriptedWalletRepository repoWith(
      CoinOrderStatus Function(int read) onRead,
    ) {
      late final ScriptedWalletRepository repo;
      repo = ScriptedWalletRepository(
        onCreate: () async => createdOrder(),
        onVerify: () async =>
            VerifyResult(order: coinOrder(CoinOrderStatus.processing)),
        onOrder: () async => coinOrder(onRead(repo.orderReads)),
      );
      return repo;
    }

    /// Runs the purchase up to Checkout's success on a scripted repository.
    List<PurchaseState> paidInCheckout(
      FakeAsync async,
      PurchaseBloc bloc,
      FakeRazorpayGateway gateway,
    ) {
      final states = <PurchaseState>[];
      bloc.stream.listen(states.add);
      bloc.add(const PurchaseRequested(starterPack));
      async.flushMicrotasks();
      expect(
        states.last,
        const PurchaseInProgress(PurchasePhase.awaitingCheckout),
      );
      gateway.emit(_success);
      async.flushMicrotasks();
      return states;
    }

    test('202 processing polls every 2 seconds until the order is paid', () {
      fakeAsync((async) {
        final repo = repoWith(
          (read) =>
              read < 2 ? CoinOrderStatus.processing : CoinOrderStatus.paid,
        );
        final gateway = FakeRazorpayGateway();
        final bloc = scripted(repo, gateway);
        final states = paidInCheckout(async, bloc, gateway);
        expect(states.last, const PurchaseInProgress(PurchasePhase.processing));
        expect(repo.orderReads, 0);

        async.elapse(const Duration(milliseconds: 1999));
        expect(repo.orderReads, 0, reason: 'no poll before the interval');
        async.elapse(const Duration(milliseconds: 1));
        expect(repo.orderReads, 1);
        expect(states.last, const PurchaseInProgress(PurchasePhase.processing));

        async.elapse(const Duration(seconds: 2));
        expect(repo.orderReads, 2);
        expect(states.last, const PurchaseSucceeded(coinsAdded: 110));
        async.elapse(const Duration(seconds: 30));
        expect(repo.orderReads, 2, reason: 'polling stops once paid');

        bloc.close();
        gateway.controller.close();
        async.flushMicrotasks();
      });
    });

    test('a payment that never settles ends as pending after 10 polls', () {
      fakeAsync((async) {
        final repo = repoWith((_) => CoinOrderStatus.processing);
        final gateway = FakeRazorpayGateway();
        final bloc = scripted(repo, gateway);
        final states = paidInCheckout(async, bloc, gateway);

        async.elapse(const Duration(seconds: 19));
        expect(repo.orderReads, 9);
        expect(states.last, const PurchaseInProgress(PurchasePhase.processing));
        async.elapse(const Duration(seconds: 1));
        expect(repo.orderReads, 10);
        expect(states.last, const PurchasePending());
        async.elapse(const Duration(minutes: 1));
        expect(repo.orderReads, 10, reason: 'no polling after giving up');

        bloc.close();
        gateway.controller.close();
        async.flushMicrotasks();
      });
    });

    test('a transient poll error keeps polling instead of failing', () {
      fakeAsync((async) {
        late final ScriptedWalletRepository repo;
        repo = ScriptedWalletRepository(
          onCreate: () async => createdOrder(),
          onVerify: () async => throw const Failure(FailureKind.network),
          onOrder: () async {
            if (repo.orderReads == 1) throw const Failure(FailureKind.timeout);
            return coinOrder(CoinOrderStatus.paid);
          },
        );
        final gateway = FakeRazorpayGateway();
        final bloc = scripted(repo, gateway);
        final states = paidInCheckout(async, bloc, gateway);

        async.elapse(const Duration(seconds: 2));
        expect(repo.orderReads, 1);
        expect(states.last, const PurchaseInProgress(PurchasePhase.processing));
        async.elapse(const Duration(seconds: 2));
        expect(states.last, const PurchaseSucceeded(coinsAdded: 110));

        bloc.close();
        gateway.controller.close();
        async.flushMicrotasks();
      });
    });
  });
}
