// RecoverPlayPurchases: only this member's Play purchases reach the server.
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/modules/wallet/domain/entities/coin_order.dart';
import 'package:luvzy_app/modules/wallet/domain/entities/play_order.dart';
import 'package:luvzy_app/modules/wallet/domain/repositories/wallet_repository.dart';
import 'package:luvzy_app/modules/wallet/domain/services/play_billing.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/recover_play_purchases.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/verify_play_purchase.dart';

import '../../fakes/wallet/wallet_kit.dart';

const _pending = PlayVerifyResult(
  order: CoinOrder(
    id: 12,
    status: CoinOrderStatus.processing,
    packageName: 'Starter',
    coins: 110,
  ),
  pending: true,
);

void main() {
  late FakePlayBilling play;
  late FakePlayVerifyRepository repo;
  late RecoverPlayPurchases recover;

  setUp(() {
    play = FakePlayBilling();
    repo = FakePlayVerifyRepository();
    recover = RecoverPlayPurchases(
      play,
      VerifyPlayPurchase(repo),
      userChoiceEnabled: () => true,
    );
  });

  tearDown(() => play.controller.close());

  test('sends this member\'s purchased and pending purchases', () async {
    play.purchases = [
      playPurchase(token: 'a'),
      playPurchase(token: 'b', state: PlayPurchaseState.pending),
    ];
    repo.results['b'] = _pending;

    final summary = await recover(playAccountId: 'acc');

    expect(repo.verified, ['a', 'b']);
    expect(summary, const PlayRecoverySummary(credited: 1, pending: 1));
    expect(play.connects, [true]);
  });

  test('skips a purchase of another account, or without one', () async {
    play.purchases = [
      playPurchase(token: 'other', account: 'someone-else'),
      playPurchase(token: 'none', account: null),
      playPurchase(token: 'mine'),
    ];

    final summary = await recover(playAccountId: 'acc');

    expect(repo.verified, ['mine']);
    expect(summary.credited, 1);
    expect(summary.failed, 0);
  });

  test('the account id is compared exactly', () async {
    play.purchases = [playPurchase(token: 'a', account: 'ACC')];

    await recover(playAccountId: 'acc');

    expect(repo.verified, isEmpty);
  });

  test(
    'skips a bad profile id, an unknown state and an empty product',
    () async {
      play.purchases = [
        playPurchase(token: 'p1', profile: 'lvz_cp_'),
        playPurchase(token: 'p2', profile: 'lvz_cp_12x'),
        playPurchase(token: 'p3', profile: 'other_12'),
        playPurchase(token: 'p4', profile: null),
        playPurchase(token: 'p5', state: PlayPurchaseState.unspecified),
        const PlayPurchase(
          purchaseToken: 'p6',
          productIds: [],
          purchaseState: PlayPurchaseState.purchased,
          obfuscatedAccountId: 'acc',
          obfuscatedProfileId: 'lvz_cp_12',
        ),
      ];

      final summary = await recover(playAccountId: 'acc');

      expect(repo.verified, isEmpty);
      expect(summary, const PlayRecoverySummary());
    },
  );

  test('without an account id it does not even ask Play', () async {
    play.purchases = [playPurchase()];

    expect(await recover(playAccountId: null), const PlayRecoverySummary());
    expect(await recover(playAccountId: ''), const PlayRecoverySummary());
    expect(play.purchaseQueries, 0);
    expect(play.connects, isEmpty);
  });

  test(
    'mixed outcomes are counted and one failure does not stop the rest',
    () async {
      play.purchases = [
        playPurchase(token: 'ok'),
        playPurchase(token: 'bad'),
        playPurchase(token: 'wait', state: PlayPurchaseState.pending),
        playPurchase(token: 'offline'),
        playPurchase(token: 'ok'),
      ];
      repo.results['bad'] = PlayPurchaseRejectedFailure(
        const Failure(FailureKind.validation, reason: 'purchase_mismatch'),
      );
      repo.results['wait'] = _pending;
      repo.results['offline'] = const Failure(FailureKind.network);

      final summary = await recover(playAccountId: 'acc');

      expect(
        summary,
        const PlayRecoverySummary(credited: 1, pending: 1, failed: 2),
      );
      // The repeated token is sent once.
      expect(repo.verified, ['ok', 'bad', 'wait', 'offline']);
    },
  );

  test('stops before the next purchase once the session changed', () async {
    play.purchases = [playPurchase(token: 'a'), playPurchase(token: 'b')];
    var current = true;
    repo.onVerify = (_) => current = false;

    final summary = await recover(
      playAccountId: 'acc',
      isCurrent: () => current,
    );

    expect(repo.verified, ['a']);
    expect(summary.credited, 1);
  });

  test(
    'a closed order is counted apart and never sent again in this run',
    () async {
      play.purchases = [playPurchase(token: 'gone'), playPurchase(token: 'ok')];
      repo.results['gone'] = PlayPurchaseRejectedFailure(
        const Failure(FailureKind.validation, reason: 'order_closed'),
      );

      final first = await recover(playAccountId: 'acc');
      final second = await recover(playAccountId: 'acc');

      expect(first, const PlayRecoverySummary(credited: 1, closed: 1));
      expect(second, const PlayRecoverySummary(credited: 1));
      expect(repo.verified, ['gone', 'ok', 'ok']);
    },
  );

  test('a refused live purchase is counted apart and not sent again', () async {
    play.purchases = [playPurchase(token: 'live')];
    repo.results['live'] = PlayPurchaseRejectedFailure(
      const Failure(FailureKind.validation, reason: 'live_purchase_refused'),
    );

    final first = await recover(playAccountId: 'acc');
    final second = await recover(playAccountId: 'acc');

    expect(first, const PlayRecoverySummary(liveRefused: 1));
    expect(second, const PlayRecoverySummary());
    expect(repo.verified, ['live']);
  });

  test('never throws when Play cannot be reached', () async {
    play.connectError = const PlayBillingException('not_connected');
    expect(
      await recover(playAccountId: 'acc'),
      const PlayRecoverySummary(failed: 1),
    );

    play.connectError = null;
    play.purchasesError = const PlayBillingException('query_failed');
    expect(
      await recover(playAccountId: 'acc'),
      const PlayRecoverySummary(failed: 1),
    );
    expect(repo.verified, isEmpty);
  });
}
