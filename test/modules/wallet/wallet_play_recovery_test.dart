// Play purchase recovery through the app's PlayRecoveryCoordinator and the
// WalletBloc (throttle, one run at a time, refresh on credit, pending notice,
// reset on logout) and the Play prices of the packs.
import 'dart:async';

import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/core/lifecycle/app_lifecycle.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_activity.dart';
import 'package:luvzy_app/modules/calls/domain/repositories/call_repository.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/watch_call_activity.dart';
import 'package:luvzy_app/modules/wallet/domain/entities/coin_order.dart';
import 'package:luvzy_app/modules/wallet/domain/entities/coin_package.dart';
import 'package:luvzy_app/modules/wallet/domain/entities/paged_result.dart';
import 'package:luvzy_app/modules/wallet/domain/entities/payments_info.dart';
import 'package:luvzy_app/modules/wallet/domain/entities/play_order.dart';
import 'package:luvzy_app/modules/wallet/domain/entities/wallet_summary.dart';
import 'package:luvzy_app/modules/wallet/domain/entities/wallet_transaction.dart';
import 'package:luvzy_app/modules/wallet/domain/repositories/wallet_repository.dart';
import 'package:luvzy_app/modules/wallet/domain/services/play_billing.dart';
import 'package:luvzy_app/modules/wallet/domain/services/play_billing_flags.dart';
import 'package:luvzy_app/modules/wallet/domain/services/play_recovery_coordinator.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/get_coin_packages.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/get_wallet_orders.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/get_wallet_summary.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/get_wallet_transactions.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/query_play_products.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/recover_play_purchases.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/verify_play_purchase.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/watch_wallet_changes.dart';
import 'package:luvzy_app/modules/wallet/wallet/presentation/bloc/wallet_bloc.dart';
import 'package:luvzy_app/modules/wallet/wallet/presentation/bloc/wallet_event.dart';
import 'package:luvzy_app/modules/wallet/wallet/presentation/bloc/wallet_state.dart';

import '../../fakes/wallet/wallet_kit.dart';

class _Calls implements CallRepository {
  @override
  Stream<CallActivity> watchActivity() => const Stream.empty();
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('Unexpected call request');
}

class _Wallet implements WalletRepository {
  _Wallet(this.payments);

  final PaymentsInfo payments;
  int reads = 0;
  List<CoinPackage> packs = const [];

  @override
  Future<WalletSummary> wallet() async {
    reads++;
    return WalletSummary(balance: 50, payments: payments);
  }

  @override
  Future<List<CoinPackage>> packages() async => packs;
  @override
  Future<PagedResult<WalletTransaction>> transactions({
    int page = 1,
    int perPage = 20,
  }) async =>
      const PagedResult(items: [], page: PageInfo(currentPage: 1, lastPage: 1));
  @override
  Future<PagedResult<CoinOrder>> orders({
    int page = 1,
    int perPage = 20,
  }) async =>
      const PagedResult(items: [], page: PageInfo(currentPage: 1, lastPage: 1));
  @override
  Stream<void> watchChanges() => const Stream.empty();
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('Unexpected wallet request');
}

const _enabled = PaymentsInfo(
  enabled: true,
  playBillingEnabled: true,
  playAccountId: 'acc',
);

const _pendingResult = PlayVerifyResult(
  order: CoinOrder(
    id: 12,
    status: CoinOrderStatus.processing,
    packageName: 'Starter',
    coins: 110,
  ),
  pending: true,
);

const _pack = CoinPackage(
  id: 1,
  code: 'STARTER',
  name: 'Starter',
  coins: 100,
  bonusCoins: 10,
  totalCoins: 110,
  priceMinor: 2000,
  currency: 'INR',
  playProductId: 'coins_starter',
);

class _Rig {
  _Rig({
    PaymentsInfo payments = _enabled,
    String platform = 'android',
    bool withPlay = true,
  }) : wallet = _Wallet(payments) {
    coordinator = PlayRecoveryCoordinator(
      recover: RecoverPlayPurchases(
        play,
        VerifyPlayPurchase(verifier),
        userChoiceEnabled: () => false,
      ),
      activity: activity,
      playEvents: () {
        eventsOpened++;
        return play.events;
      },
      foreground: lifecycle.changes,
      platformName: () => platform,
      now: () => clock,
    );
    bloc = WalletBloc(
      getSummary: GetWalletSummary(wallet),
      getPackages: GetCoinPackages(wallet),
      getTransactions: GetWalletTransactions(wallet),
      getOrders: GetWalletOrders(wallet),
      watchChanges: WatchWalletChanges(wallet),
      watchCallActivity: WatchCallActivity(_Calls()),
      recovery: withPlay ? coordinator : null,
      queryPlayProducts: withPlay
          ? QueryPlayProducts(play, userChoiceEnabled: () => false)
          : null,
      platformName: () => platform,
    );
    bloc.pendingNotices.listen((_) => notices++);
  }

  final _Wallet wallet;
  final play = FakePlayBilling();
  final verifier = FakePlayVerifyRepository();
  final activity = PlayPurchaseActivity();
  final lifecycle = AppLifecycle();
  late final PlayRecoveryCoordinator coordinator;
  late final WalletBloc bloc;
  DateTime clock = DateTime(2026, 12, 23, 10);
  int notices = 0;
  int eventsOpened = 0;

  Future<void> start() async {
    bloc.add(const WalletStarted());
    await pumpEventQueue();
  }

  /// The app goes to the background and comes back.
  Future<void> resume() async {
    lifecycle.didChangeAppLifecycleState(AppLifecycleState.paused);
    lifecycle.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await pumpEventQueue();
  }

  Future<void> dispose() async {
    await bloc.close();
    await coordinator.dispose();
    await play.controller.close();
  }
}

void main() {
  late _Rig rig;

  Future<_Rig> make({
    PaymentsInfo payments = _enabled,
    String platform = 'android',
    bool withPlay = true,
  }) async {
    rig = _Rig(payments: payments, platform: platform, withPlay: withPlay);
    addTearDown(rig.dispose);
    return rig;
  }

  group('recovery', () {
    test(
      'runs when the wallet loads and refreshes the balance on a credit',
      () async {
        await make();
        rig.play.purchases = [playPurchase()];

        await rig.start();

        expect(rig.verifier.verified, ['tok-1']);
        expect(rig.play.connects, [false]);
        // Once for the load, once for the refresh after the credit.
        expect(rig.wallet.reads, 2);
      },
    );

    test('no refresh when nothing was credited', () async {
      await make();
      rig.play.purchases = [playPurchase(account: 'someone-else')];

      await rig.start();

      expect(rig.verifier.verified, isEmpty);
      expect(rig.wallet.reads, 1);
    });

    test('a closed order is announced once and not sent again', () async {
      await make();
      var closed = 0;
      rig.bloc.closedNotices.listen((_) => closed++);
      rig.play.purchases = [playPurchase()];
      rig.verifier.results['tok-1'] = PlayPurchaseRejectedFailure(
        const Failure(FailureKind.validation, reason: 'order_closed'),
      );

      await rig.start();
      rig.bloc.add(const WalletPlayRecoveryRequested(force: true));
      await pumpEventQueue();

      expect(closed, 1);
      expect(rig.verifier.verified, ['tok-1']);
    });

    test('a refused live purchase has its own notice, once', () async {
      await make();
      var closed = 0;
      var live = 0;
      rig.bloc.closedNotices.listen((_) => closed++);
      rig.bloc.liveRefusedNotices.listen((_) => live++);
      rig.play.purchases = [playPurchase()];
      rig.verifier.results['tok-1'] = PlayPurchaseRejectedFailure(
        const Failure(FailureKind.validation, reason: 'live_purchase_refused'),
      );

      await rig.start();
      rig.bloc.add(const WalletPlayRecoveryRequested(force: true));
      await pumpEventQueue();

      expect(live, 1);
      expect(closed, 0);
      expect(rig.verifier.verified, ['tok-1']);
    });

    test('a reset stops a run at its next purchase', () async {
      await make();
      rig.play.purchases = [playPurchase(token: 'a'), playPurchase(token: 'b')];
      rig.verifier.onVerify = (_) => rig.coordinator.reset();

      await rig.start();

      expect(rig.verifier.verified, ['a']);
    });

    test('automatic runs wait at least 60 seconds', () async {
      await make();
      await rig.start();
      expect(rig.play.purchaseQueries, 1);

      rig.clock = rig.clock.add(const Duration(seconds: 59));
      await rig.resume();
      expect(rig.play.purchaseQueries, 1);

      rig.clock = rig.clock.add(const Duration(seconds: 2));
      await rig.resume();
      expect(rig.play.purchaseQueries, 2);
    });

    test('a forced run skips the wait', () async {
      await make();
      await rig.start();

      rig.bloc.add(const WalletPlayRecoveryRequested(force: true));
      await pumpEventQueue();

      expect(rig.play.purchaseQueries, 2);
    });

    test(
      'one run at a time: a forced request meanwhile runs once after',
      () async {
        await make();
        rig.play.purchases = [playPurchase()];
        rig.verifier.gate = Completer<void>();

        rig.bloc.add(const WalletStarted());
        await pumpEventQueue();
        expect(rig.verifier.verified, ['tok-1']);

        rig.bloc
          ..add(const WalletPlayRecoveryRequested(force: true))
          ..add(const WalletPlayRecoveryRequested(force: true))
          ..add(const WalletPlayRecoveryRequested());
        await pumpEventQueue();
        expect(rig.play.purchaseQueries, 1, reason: 'still the first run');

        final gate = rig.verifier.gate!;
        rig.verifier.gate = null;
        gate.complete();
        await pumpEventQueue();

        expect(rig.play.purchaseQueries, 2, reason: 'one follow-up run');
      },
    );

    test(
      'off when not Android, Play billing is off or no account id',
      () async {
        for (final (payments, platform) in <(PaymentsInfo, String)>[
          (_enabled, 'ios'),
          (const PaymentsInfo(enabled: true, playAccountId: 'acc'), 'android'),
          (
            const PaymentsInfo(enabled: true, playBillingEnabled: true),
            'android',
          ),
        ]) {
          await make(payments: payments, platform: platform);
          rig.play.purchases = [playPurchase()];
          await rig.start();
          rig.bloc.add(const WalletPlayRecoveryRequested(force: true));
          rig.play.controller.add(
            PlayPurchasesUpdated(
              responseCode: PlayResponseCode.ok,
              purchases: [playPurchase()],
            ),
          );
          await pumpEventQueue();

          expect(rig.play.purchaseQueries, 0, reason: '$platform $payments');
          expect(rig.play.productQueries, 0);
          expect(rig.verifier.verified, isEmpty);
          // The native purchase channel is never opened where it is off.
          expect(rig.eventsOpened, 0, reason: '$platform $payments');
        }
      },
    );

    test('the purchase channel opens only once recovery is on', () async {
      await make();
      rig.coordinator.start();
      expect(rig.eventsOpened, 0, reason: 'nothing known yet');

      await rig.start();
      expect(rig.eventsOpened, 1);

      // Another summary load does not open it twice.
      rig.coordinator.configure(playBillingEnabled: true, playAccountId: 'acc');
      expect(rig.eventsOpened, 1);

      rig.coordinator.reset();
      expect(rig.play.controller.hasListener, isFalse);
    });

    test('a failing purchase channel never escapes', () async {
      final play = FakePlayBilling();
      addTearDown(play.controller.close);
      final verifier = FakePlayVerifyRepository();
      final coordinator = PlayRecoveryCoordinator(
        recover: RecoverPlayPurchases(
          play,
          VerifyPlayPurchase(verifier),
          userChoiceEnabled: () => false,
        ),
        activity: PlayPurchaseActivity(),
        platformName: () => 'android',
        playEvents: () => throw StateError('no channel'),
      );
      addTearDown(coordinator.dispose);

      coordinator
        ..start()
        ..configure(playBillingEnabled: true, playAccountId: 'acc');
      await pumpEventQueue();

      final errors = StreamController<PlayBillingEvent>();
      addTearDown(errors.close);
      final withError = PlayRecoveryCoordinator(
        recover: RecoverPlayPurchases(
          play,
          VerifyPlayPurchase(verifier),
          userChoiceEnabled: () => false,
        ),
        activity: PlayPurchaseActivity(),
        platformName: () => 'android',
        playEvents: () => errors.stream,
      );
      addTearDown(withError.dispose);
      withError
        ..start()
        ..configure(playBillingEnabled: true, playAccountId: 'acc');
      errors.addError(StateError('channel failed'));
      await pumpEventQueue();
    });

    test('off without the use cases', () async {
      await make(withPlay: false);
      await rig.start();
      expect(rig.play.purchaseQueries, 0);
    });

    test('a purchases event while no flow is open runs recovery', () async {
      await make();
      await rig.start();
      rig.play.purchases = [playPurchase(token: 'late')];

      rig.play.controller.add(
        PlayPurchasesUpdated(
          responseCode: PlayResponseCode.ok,
          purchases: [playPurchase(token: 'late')],
        ),
      );
      await pumpEventQueue();

      expect(rig.verifier.verified, ['late']);
    });

    test(
      'a purchases event while a flow is open is left to the flow',
      () async {
        await make();
        await rig.start();
        final queries = rig.play.purchaseQueries;
        rig.activity.begin();

        rig.play.controller.add(
          PlayPurchasesUpdated(
            responseCode: PlayResponseCode.ok,
            purchases: [playPurchase()],
          ),
        );
        // Errors and empty updates never start a run either.
        rig.play.controller.add(
          const PlayPurchasesUpdated(
            responseCode: PlayResponseCode.userCanceled,
            purchases: [],
          ),
        );
        await pumpEventQueue();

        expect(rig.play.purchaseQueries, queries);
      },
    );

    test(
      'a pending purchase gives one notice, then stays quiet until it settles',
      () async {
        await make();
        rig.play.purchases = [playPurchase(state: PlayPurchaseState.pending)];
        rig.verifier.results['tok-1'] = _pendingResult;

        await rig.start();
        expect(rig.notices, 1);

        rig.bloc.add(const WalletPlayRecoveryRequested(force: true));
        await pumpEventQueue();
        expect(rig.notices, 1);

        rig.play.purchases = [];
        rig.bloc.add(const WalletPlayRecoveryRequested(force: true));
        await pumpEventQueue();
        rig.play.purchases = [playPurchase(state: PlayPurchaseState.pending)];
        rig.bloc.add(const WalletPlayRecoveryRequested(force: true));
        await pumpEventQueue();
        expect(rig.notices, 2);
      },
    );

    test('a failing run is silent', () async {
      await make();
      rig.play.purchasesError = const PlayBillingException('query_failed');

      await rig.start();

      expect(rig.notices, 0);
      expect(rig.bloc.state, isA<WalletReady>());
    });
  });

  group('app-scoped coordinator', () {
    test('a purchase flow that ends later releases a waiting run', () async {
      await make();
      await rig.start();
      final queries = rig.play.purchaseQueries;
      rig.activity.begin();

      rig.coordinator.request(force: true);
      await pumpEventQueue();
      expect(rig.play.purchaseQueries, queries, reason: 'flow still open');

      rig.activity.end();
      await pumpEventQueue();
      expect(rig.play.purchaseQueries, queries + 1);
    });

    test('learns the account id from a Play order (no wallet page)', () async {
      await make(payments: const PaymentsInfo(enabled: true));
      rig.play.purchases = [playPurchase()];

      rig.coordinator.request(force: true);
      await pumpEventQueue();
      expect(rig.play.purchaseQueries, 0, reason: 'account unknown');

      rig.coordinator.learnAccount('acc');
      await pumpEventQueue();
      // The forced request that waited now runs.
      expect(rig.verifier.verified, ['tok-1']);
    });

    test('reset forgets the account, the throttle and the flows', () async {
      await make();
      await rig.start();
      rig.activity.begin();
      final queries = rig.play.purchaseQueries;

      rig.coordinator.reset();
      expect(rig.activity.isActive, isFalse);
      rig.coordinator.request(force: true);
      await pumpEventQueue();
      expect(rig.play.purchaseQueries, queries, reason: 'no account now');

      // The next member's summary switches it on again, at once.
      rig.coordinator.configure(
        playBillingEnabled: true,
        playAccountId: 'acc-2',
      );
      await pumpEventQueue();
      expect(rig.play.purchaseQueries, queries + 1);
    });

    test('a different user id resets, the same one does not', () async {
      await make();
      await rig.start();
      expect(rig.coordinator.bindUser(1), isFalse);
      expect(rig.coordinator.bindUser(1), isFalse);
      final queries = rig.play.purchaseQueries;
      expect(rig.coordinator.bindUser(2), isTrue);

      rig.coordinator.request(force: true);
      await pumpEventQueue();
      expect(rig.play.purchaseQueries, queries);
    });

    test('a run that was in flight at reset reports to nobody', () async {
      await make();
      rig.play.purchases = [playPurchase(state: PlayPurchaseState.pending)];
      rig.verifier.results['tok-1'] = _pendingResult;
      rig.verifier.gate = Completer<void>();
      rig.bloc.add(const WalletStarted());
      await pumpEventQueue();

      rig.coordinator.reset();
      final gate = rig.verifier.gate!;
      rig.verifier.gate = null;
      gate.complete();
      await pumpEventQueue();

      expect(rig.notices, 0);
    });
  });

  group('Play prices', () {
    test('are queried once per load, by product id', () async {
      await make();
      rig.wallet.packs = [_pack];
      rig.play.products = const [
        PlayProduct(
          productId: 'coins_starter',
          formattedPrice: '₹19.00',
          priceMicros: 19000000,
          currencyCode: 'INR',
        ),
      ];

      await rig.start();

      final state = rig.bloc.state as WalletReady;
      expect(state.playProducts?['coins_starter']?.formattedPrice, '₹19.00');
      expect(rig.play.productQueries, 1);

      // A refresh with the same packs does not ask Play again.
      rig.bloc.add(const WalletRefreshRequested(includePackages: true));
      await pumpEventQueue();
      expect(rig.play.productQueries, 1);
      expect((rig.bloc.state as WalletReady).playProducts, isNotNull);
    });

    test('stay unknown when Play does not answer or is not used', () async {
      await make();
      rig.wallet.packs = [_pack];
      rig.play.productsError = const PlayBillingException('not_connected');
      await rig.start();
      expect((rig.bloc.state as WalletReady).playProducts, isNull);

      await make(platform: 'ios');
      rig.wallet.packs = [_pack];
      await rig.start();
      expect(rig.play.productQueries, 0);
      expect((rig.bloc.state as WalletReady).playProducts, isNull);
    });
  });
}
