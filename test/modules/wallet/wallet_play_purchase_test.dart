// Google Play Billing through PurchaseBloc (Android, server play_billing on).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/modules/wallet/domain/entities/play_order.dart';
import 'package:luvzy_app/modules/wallet/domain/repositories/wallet_repository.dart';
import 'package:luvzy_app/modules/wallet/domain/services/alternative_billing.dart';
import 'package:luvzy_app/modules/wallet/domain/services/play_billing.dart';
import 'package:luvzy_app/modules/wallet/domain/services/play_billing_flags.dart';
import 'package:luvzy_app/modules/wallet/domain/services/play_recovery_coordinator.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/recover_play_purchases.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/verify_play_purchase.dart';
import 'package:luvzy_app/modules/wallet/purchase/presentation/bloc/purchase_bloc.dart';
import 'package:luvzy_app/modules/wallet/purchase/presentation/bloc/purchase_event.dart';
import 'package:luvzy_app/modules/wallet/purchase/presentation/bloc/purchase_state.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/support/module_test_kit.dart';
import '../../fakes/wallet/wallet_kit.dart';

const _purchase = PlayPurchase(
  purchaseToken: 'play-token-1',
  productIds: ['coins_starter'],
  purchaseState: PlayPurchaseState.purchased,
  obfuscatedProfileId: 'lvz_cp_12',
);

const _pendingPurchase = PlayPurchase(
  purchaseToken: 'play-token-1',
  productIds: ['coins_starter'],
  purchaseState: PlayPurchaseState.pending,
  obfuscatedProfileId: 'lvz_cp_12',
);

/// Records what the purchase bloc asks of the app's Play recovery.
class _SpyRecovery extends PlayRecoveryCoordinator {
  _SpyRecovery()
    : super(
        recover: RecoverPlayPurchases(
          FakePlayBilling(),
          VerifyPlayPurchase(FakePlayVerifyRepository()),
          userChoiceEnabled: () => false,
        ),
        activity: PlayPurchaseActivity(),
        platformName: () => 'android',
      );

  final requests = <bool>[];
  final accounts = <String>[];

  @override
  void request({bool force = false}) => requests.add(force);

  @override
  void learnAccount(String playAccountId) => accounts.add(playAccountId);
}

void main() {
  late PurchaseRig rig;
  late _SpyRecovery recovery;
  late FakeHttpAdapter adapter;

  PurchaseBloc bloc() => rig.bloc;

  void build({
    bool userChoiceBilling = false,
    bool checkoutEnabled = true,
    bool playSupported = true,
  }) {
    recovery = _SpyRecovery();
    final kit = ModuleTestKit();
    adapter = kit.adapter
      ..reply('POST', '/wallet/play/orders', 201, playOrderJson)
      ..reply('POST', '/wallet/orders', 201, {
        'data': {'order': orderJson('created'), 'checkout': checkoutJson},
      });
    rig = PurchaseRig(
      kit,
      checkoutEnabled: checkoutEnabled,
      platform: 'android',
      userChoiceBilling: userChoiceBilling,
      recovery: recovery,
      playSupported: playSupported,
      timings: const PurchaseTimings(
        pollInterval: Duration.zero,
        maxPolls: 3,
        verifyRetryDelay: Duration.zero,
        maxVerifyRetries: 2,
      ),
    );
    rig.billing.result = const PlayBillingChosen(_purchase);
  }

  Future<void> rebuild({bool userChoiceBilling = false}) async {
    await rig.dispose();
    build(userChoiceBilling: userChoiceBilling);
  }

  setUp(build);
  tearDown(() => rig.dispose());

  Future<T> next<T extends PurchaseState>() async =>
      (await bloc().stream.firstWhere((s) => s is T)) as T;

  Future<T> buy<T extends PurchaseState>({
    bool playBilling = true,
    bool alternativeBilling = false,
    String? platform,
  }) {
    final result = next<T>();
    bloc().add(
      PurchaseRequested(
        starterPack,
        platform: platform,
        playBilling: playBilling,
        alternativeBilling: alternativeBilling,
      ),
    );
    return result;
  }

  void verifyReplies(int status, Object? json) =>
      adapter.reply('POST', '/wallet/play/purchases', status, json);

  Map<String, Object?> verifyBody(String status, {int? balance}) => {
    'data': {
      'order': orderJson(status),
      'wallet': ?(balance == null ? null : {'balance': balance}),
    },
  };

  int verifyCalls() => adapter.sent('POST', '/wallet/play/purchases').length;

  group('credited and pending', () {
    test('200 credits the coins with the new balance', () async {
      verifyReplies(200, verifyBody('paid', balance: 210));
      final state = await buy<PurchaseSucceeded>();
      expect(state.coinsAdded, 110);
      expect(state.balance, 210);
      expect(rig.billing.playOrders.single?.productId, 'coins_starter');
      expect(adapter.sent('POST', '/wallet/play/purchases').single.json, {
        'purchase_token': 'play-token-1',
        'product_id': 'coins_starter',
      });
      expect(adapter.sent('POST', '/wallet/orders'), isEmpty);
    });

    test('202 processing is pending, not an error', () async {
      verifyReplies(202, verifyBody('processing'));
      expect(await buy<PurchasePending>(), isA<PurchasePending>());
    });

    test('a pending Play purchase is still verified, then pending', () async {
      rig.billing.result = const PlayBillingChosen(_pendingPurchase);
      verifyReplies(202, verifyBody('processing'));
      await buy<PurchasePending>();
      expect(verifyCalls(), 1);
    });

    test('a second tap while running is ignored', () async {
      verifyReplies(200, verifyBody('paid', balance: 1));
      final done = next<PurchaseSucceeded>();
      bloc()
        ..add(const PurchaseRequested(starterPack, playBilling: true))
        ..add(const PurchaseRequested(starterPack, playBilling: true));
      await done;
      await Future<void>.delayed(Duration.zero);
      expect(rig.billing.asked, hasLength(1));
      expect(verifyCalls(), 1);
    });
  });

  group('rejections', () {
    final cases = {
      'purchase_mismatch': PlayPurchaseRejection.purchaseMismatch,
      'purchase_cancelled': PlayPurchaseRejection.purchaseCancelled,
      'test_purchase_refused': PlayPurchaseRejection.testPurchaseRefused,
      'quantity_unsupported': PlayPurchaseRejection.quantityUnsupported,
      'order_closed': PlayPurchaseRejection.orderClosed,
      'live_purchase_refused': PlayPurchaseRejection.livePurchaseRefused,
      'something_new': PlayPurchaseRejection.other,
    };
    for (final entry in cases.entries) {
      test('422 ${entry.key} fails with the typed reason', () async {
        verifyReplies(422, {'message': 'bad', 'reason': entry.key});
        final state = await buy<PurchaseFailed>();
        expect(state.reason, PurchaseFailureReason.playRejected);
        expect(
          state.failure,
          isA<PlayPurchaseRejectedFailure>().having(
            (f) => f.rejection,
            'rejection',
            entry.value,
          ),
        );
        expect(verifyCalls(), 1);
      });
    }
  });

  group('verify retry', () {
    test('a 503 twice then 200 credits, billing launched once', () async {
      var calls = 0;
      adapter.on('POST', '/wallet/play/purchases', (_) {
        calls++;
        return calls < 3
            ? const FakeResponse(503)
            : FakeResponse.json(200, verifyBody('paid', balance: 5));
      });
      final state = await buy<PurchaseSucceeded>();
      expect(state.balance, 5);
      expect(calls, 3);
      expect(rig.billing.asked, hasLength(1));
    });

    test('a lost connection then 3 failures ends pending', () async {
      var calls = 0;
      adapter.on('POST', '/wallet/play/purchases', (_) {
        calls++;
        if (calls == 1) throw const SocketException('offline');
        return const FakeResponse(503);
      });
      await buy<PurchasePending>();
      expect(calls, 3);
      expect(rig.billing.asked, hasLength(1));
    });

    test('a 403 on verify is a failure, not retried', () async {
      verifyReplies(403, {'message': 'no'});
      final state = await buy<PurchaseFailed>();
      expect(state.reason, PurchaseFailureReason.requestFailed);
      expect(verifyCalls(), 1);
    });
  });

  group('app Play recovery', () {
    test('the Play order teaches it the account id', () async {
      verifyReplies(200, verifyBody('paid'));
      await buy<PurchaseSucceeded>();
      expect(recovery.accounts, ['acc']);
    });

    test('verify retries used up ask for a forced recovery', () async {
      adapter.on(
        'POST',
        '/wallet/play/purchases',
        (_) => const FakeResponse(503),
      );
      await buy<PurchasePending>();
      expect(recovery.requests, [true]);
    });

    test('a credited purchase asks for no recovery', () async {
      verifyReplies(200, verifyBody('paid'));
      await buy<PurchaseSucceeded>();
      expect(recovery.requests, isEmpty);
    });

    test('needs recovery asks for a forced recovery', () async {
      rig.billing.result = const AlternativeBillingNeedsRecovery(
        PlayRecoveryReason.timedOut,
      );
      await buy<PurchaseRecovering>();
      expect(recovery.requests, [true]);
    });

    test('a sideload build never starts a Play order', () async {
      await rig.dispose();
      build(playSupported: false);
      rig.billing.result = const AlternativeBillingChosen('ext-1');
      final ready = bloc().stream.firstWhere(
        (s) =>
            s is PurchaseInProgress &&
            s.phase == PurchasePhase.awaitingCheckout,
      );
      bloc().add(
        const PurchaseRequested(
          starterPack,
          platform: 'android',
          playBilling: true,
        ),
      );
      await ready;
      expect(adapter.sent('POST', '/wallet/play/orders'), isEmpty);
      expect(recovery.accounts, isEmpty);
    });
  });

  group('billing results', () {
    test('alternative chosen with both flags runs Razorpay', () async {
      await rebuild(userChoiceBilling: true);
      rig.billing.result = const AlternativeBillingChosen('ext-1');
      final ready = bloc().stream.firstWhere(
        (s) =>
            s is PurchaseInProgress &&
            s.phase == PurchasePhase.awaitingCheckout,
      );
      bloc().add(
        const PurchaseRequested(
          starterPack,
          playBilling: true,
          alternativeBilling: true,
        ),
      );
      await ready;
      final sent = adapter.sent('POST', '/wallet/orders').single.json;
      expect(sent['external_transaction_token'], 'ext-1');
      final playKey = adapter
          .sent('POST', '/wallet/play/orders')
          .single
          .json['idempotency_key'];
      expect(sent['idempotency_key'], isNot(playKey));
      expect(rig.gateway.opened, hasLength(1));
      expect(rig.flags.alternativeBilling, isTrue);
    });

    test(
      'alternative chosen with the server flag off is unavailable',
      () async {
        await rebuild(userChoiceBilling: true);
        rig.billing.result = const AlternativeBillingChosen('ext-1');
        await buy<PurchaseUnavailable>();
        expect(adapter.sent('POST', '/wallet/orders'), isEmpty);
        expect(rig.gateway.opened, isEmpty);
      },
    );

    test('alternative chosen with the build flag off is unavailable', () async {
      rig.billing.result = const AlternativeBillingChosen('ext-1');
      await buy<PurchaseUnavailable>(alternativeBilling: true);
      expect(adapter.sent('POST', '/wallet/orders'), isEmpty);
    });

    test('cancelled returns to idle silently', () async {
      rig.billing.result = const AlternativeBillingCancelled();
      final states = <PurchaseState>[];
      final sub = bloc().stream.listen(states.add);
      final done = bloc().stream.firstWhere((s) => s is PurchaseIdle);
      bloc().add(const PurchaseRequested(starterPack, playBilling: true));
      await done;
      await sub.cancel();
      expect(states.whereType<PurchaseUnavailable>(), isEmpty);
      expect(states.whereType<PurchaseFailed>(), isEmpty);
      expect(verifyCalls(), 0);
    });

    test('needs recovery emits the recovering state', () async {
      rig.billing.result = const AlternativeBillingNeedsRecovery(
        PlayRecoveryReason.alreadyOwned,
      );
      final state = await buy<PurchaseRecovering>();
      expect(state.reason, PlayRecoveryReason.alreadyOwned);
      expect(verifyCalls(), 0);
    });

    test('plain unavailable keeps the unavailable state', () async {
      rig.billing.result = const AlternativeBillingUnavailable();
      final state = await buy<PurchaseUnavailable>();
      expect(state.reason, PurchaseUnavailableReason.notInApp);
    });
  });

  group('create play order failures', () {
    test('403 play_billing_disabled is unavailable', () async {
      adapter.reply('POST', '/wallet/play/orders', 403, {
        'message': 'off',
        'reason': 'play_billing_disabled',
      });
      final state = await buy<PurchaseUnavailable>();
      expect(state.reason, PurchaseUnavailableReason.server);
      expect(state.failure?.kind, FailureKind.forbidden);
      expect(rig.billing.asked, isEmpty);
    });

    test('409 fails and the next tap uses a fresh key', () async {
      adapter.reply('POST', '/wallet/play/orders', 409, {
        'message': 'expired',
        'reason': 'order_expired',
      });
      final state = await buy<PurchaseFailed>();
      expect(state.failure?.kind, FailureKind.conflict);
      adapter.reply('POST', '/wallet/play/orders', 201, playOrderJson);
      verifyReplies(200, verifyBody('paid'));
      await buy<PurchaseSucceeded>();
      final keys = adapter
          .sent('POST', '/wallet/play/orders')
          .map((r) => r.json['idempotency_key'])
          .toList();
      expect(keys[0], isNot(keys[1]));
    });

    test('429 fails with the rate limit', () async {
      adapter.reply('POST', '/wallet/play/orders', 429, {
        'message': 'paused',
        'reason': 'payments_paused',
      });
      final state = await buy<PurchaseFailed>();
      expect(state.failure?.kind, FailureKind.rateLimited);
      expect(rig.billing.asked, isEmpty);
    });
  });

  group('playBilling false keeps the Razorpay path', () {
    test('no Play order is created; Checkout opens', () async {
      rig.billing.result = const AlternativeBillingChosen('ext-1');
      final ready = bloc().stream.firstWhere(
        (s) =>
            s is PurchaseInProgress &&
            s.phase == PurchasePhase.awaitingCheckout,
      );
      bloc().add(const PurchaseRequested(starterPack, playBilling: false));
      await ready;
      expect(adapter.sent('POST', '/wallet/play/orders'), isEmpty);
      expect(rig.billing.playOrders.single, isNull);
      expect(rig.gateway.opened, hasLength(1));
    });

    test('a non-android platform never uses Play', () async {
      final ready = bloc().stream.firstWhere(
        (s) =>
            s is PurchaseInProgress &&
            s.phase == PurchasePhase.awaitingCheckout,
      );
      bloc().add(
        const PurchaseRequested(
          starterPack,
          platform: 'ios',
          playBilling: true,
        ),
      );
      await ready;
      expect(adapter.sent('POST', '/wallet/play/orders'), isEmpty);
    });
  });
}
