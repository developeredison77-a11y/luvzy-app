// PlayUserChoiceBilling over a fake PlayBilling.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/wallet/data/services/play_user_choice_billing.dart';
import 'package:luvzy_app/modules/wallet/domain/entities/coin_order.dart';
import 'package:luvzy_app/modules/wallet/domain/entities/play_order.dart';
import 'package:luvzy_app/modules/wallet/domain/services/alternative_billing.dart';
import 'package:luvzy_app/modules/wallet/domain/services/play_billing.dart';
import 'package:luvzy_app/modules/wallet/domain/services/play_billing_flags.dart';

import '../../fakes/wallet/wallet_kit.dart';

class _FakePlayBilling implements PlayBilling {
  final controller = StreamController<PlayBillingEvent>.broadcast(sync: true);
  final connects = <bool>[];
  int ends = 0;
  final launches = <Map<String, String>>[];
  PlayLaunchResult launchResult = const PlayLaunchResult(PlayResponseCode.ok);
  Object? launchError;
  Object? connectError;

  /// Runs inside `launch`, after the call was recorded.
  void Function()? duringLaunch;

  /// Whether the events stream had a listener when `launch` ran.
  bool listenedAtLaunch = false;

  @override
  Future<void> connect({bool userChoice = false}) async {
    connects.add(userChoice);
    if (connectError != null) throw connectError!;
  }

  @override
  Future<PlayLaunchResult> launch({
    required String productId,
    required String obfuscatedAccountId,
    required String obfuscatedProfileId,
  }) async {
    listenedAtLaunch = controller.hasListener;
    launches.add({
      'productId': productId,
      'account': obfuscatedAccountId,
      'profile': obfuscatedProfileId,
    });
    duringLaunch?.call();
    if (launchError != null) throw launchError!;
    return launchResult;
  }

  @override
  Stream<PlayBillingEvent> get events => controller.stream;

  @override
  Future<void> endConnection() async => ends++;

  @override
  Future<List<PlayProduct>> queryProducts(List<String> productIds) =>
      throw UnimplementedError();

  @override
  Future<List<PlayPurchase>> queryPurchases() => throw UnimplementedError();
}

const _order = PlayOrder(
  order: CoinOrder(
    id: 12,
    status: CoinOrderStatus.created,
    packageName: 'Starter',
    coins: 110,
  ),
  productId: 'coins_starter',
  obfuscatedAccountId: 'acc',
  obfuscatedProfileId: 'lvz_cp_12',
);

PlayPurchase _purchase({
  String product = 'coins_starter',
  String? profile = 'lvz_cp_12',
  PlayPurchaseState state = PlayPurchaseState.purchased,
  String token = 'tok',
}) => PlayPurchase(
  purchaseToken: token,
  productIds: [product],
  purchaseState: state,
  obfuscatedAccountId: 'acc',
  obfuscatedProfileId: profile,
);

PlayPurchasesUpdated _updated(
  List<PlayPurchase> purchases, {
  int code = PlayResponseCode.ok,
}) => PlayPurchasesUpdated(responseCode: code, purchases: purchases);

void main() {
  late _FakePlayBilling play;
  late bool userChoice;
  late PlayUserChoiceBilling billing;

  setUp(() {
    play = _FakePlayBilling();
    userChoice = true;
    billing = PlayUserChoiceBilling(
      play,
      userChoiceEnabled: () => userChoice,
      timeout: const Duration(milliseconds: 200),
    );
  });
  tearDown(() => play.controller.close());

  Future<AlternativeBillingResult> choose({PlayOrder? order = _order}) =>
      billing.chooseBilling(starterPack, playOrder: order);

  /// Emits [event] once the sheet is open (after `launch` returned).
  void emitLater(PlayBillingEvent event) =>
      Future<void>.delayed(const Duration(milliseconds: 10), () {
        play.controller.add(event);
      });

  test('no play order is unavailable and touches nothing', () async {
    expect(await choose(order: null), isA<AlternativeBillingUnavailable>());
    expect(play.connects, isEmpty);
    expect(play.launches, isEmpty);
  });

  test('connects once with the user choice flag and launches', () async {
    emitLater(_updated([_purchase()]));
    await choose();
    emitLater(_updated([_purchase()]));
    await choose();
    expect(play.connects, [true]);
    expect(play.ends, 0);
    expect(play.launches.first, {
      'productId': 'coins_starter',
      'account': 'acc',
      'profile': 'lvz_cp_12',
    });
  });

  test('tells the purchase activity while the flow is open', () async {
    final activity = PlayPurchaseActivity();
    final tracked = PlayUserChoiceBilling(
      play,
      userChoiceEnabled: () => true,
      timeout: const Duration(milliseconds: 200),
      activity: activity,
    );
    var during = false;
    play.duringLaunch = () => during = activity.isActive;
    emitLater(_updated([_purchase()]));
    await tracked.chooseBilling(starterPack, playOrder: _order);
    expect(during, isTrue);
    expect(activity.isActive, isFalse);

    // A failed flow closes the activity too.
    play.launchError = const PlayBillingException('x');
    await tracked.chooseBilling(starterPack, playOrder: _order);
    expect(activity.isActive, isFalse);
  });

  test('reconnects when the user choice flag changes', () async {
    emitLater(_updated([_purchase()]));
    await choose();
    userChoice = false;
    emitLater(_updated([_purchase()]));
    await choose();
    expect(play.connects, [true, false]);
    expect(play.ends, 1);
  });

  test('a failed connect is unavailable and retried next time', () async {
    play.connectError = const PlayBillingException('not_connected');
    expect(await choose(), isA<AlternativeBillingUnavailable>());
    expect(play.launches, isEmpty);
    play.connectError = null;
    emitLater(_updated([_purchase()]));
    expect(await choose(), isA<PlayBillingChosen>());
    expect(play.connects.length, 2);
  });

  test('purchased purchase becomes PlayBillingChosen', () async {
    emitLater(_updated([_purchase()]));
    final result = await choose();
    expect(result, isA<PlayBillingChosen>());
    final chosen = result as PlayBillingChosen;
    expect(chosen.purchase.purchaseToken, 'tok');
    expect(chosen.purchase.purchaseState, PlayPurchaseState.purchased);
  });

  test('pending purchase becomes PlayBillingChosen', () async {
    emitLater(_updated([_purchase(state: PlayPurchaseState.pending)]));
    final result = await choose();
    expect(
      (result as PlayBillingChosen).purchase.purchaseState,
      PlayPurchaseState.pending,
    );
  });

  test('user choice token becomes AlternativeBillingChosen', () async {
    emitLater(
      const PlayUserChoiceSelected(
        externalTransactionToken: 'ext-1',
        productIds: ['coins_starter'],
      ),
    );
    final result = await choose();
    expect(
      (result as AlternativeBillingChosen).externalTransactionToken,
      'ext-1',
    );
  });

  test('user choice with empty token or other product is ignored', () async {
    emitLater(
      const PlayUserChoiceSelected(
        externalTransactionToken: '',
        productIds: ['coins_starter'],
      ),
    );
    Future<void>.delayed(
      const Duration(milliseconds: 20),
      () => play.controller.add(
        const PlayUserChoiceSelected(
          externalTransactionToken: 'ext-2',
          productIds: ['coins_other'],
        ),
      ),
    );
    final result = await choose();
    expect(
      result,
      isA<AlternativeBillingNeedsRecovery>().having(
        (r) => r.reason,
        'reason',
        PlayRecoveryReason.timedOut,
      ),
    );
  });

  test('USER_CANCELED update is cancelled', () async {
    emitLater(_updated(const [], code: PlayResponseCode.userCanceled));
    final result = await choose();
    expect(result, isA<AlternativeBillingCancelled>());
    expect(result, isA<AlternativeBillingUnavailable>());
  });

  test('ITEM_ALREADY_OWNED update asks for recovery', () async {
    emitLater(_updated(const [], code: PlayResponseCode.itemAlreadyOwned));
    expect(
      await choose(),
      isA<AlternativeBillingNeedsRecovery>().having(
        (r) => r.reason,
        'reason',
        PlayRecoveryReason.alreadyOwned,
      ),
    );
  });

  test('ITEM_ALREADY_OWNED from launch asks for recovery', () async {
    play.launchResult = const PlayLaunchResult(
      PlayResponseCode.itemAlreadyOwned,
    );
    expect(
      await choose(),
      isA<AlternativeBillingNeedsRecovery>().having(
        (r) => r.reason,
        'reason',
        PlayRecoveryReason.alreadyOwned,
      ),
    );
  });

  test('USER_CANCELED from launch is cancelled', () async {
    play.launchResult = const PlayLaunchResult(PlayResponseCode.userCanceled);
    expect(await choose(), isA<AlternativeBillingCancelled>());
  });

  test('other launch response codes are unavailable', () async {
    for (final code in [
      PlayResponseCode.billingUnavailable,
      PlayResponseCode.itemUnavailable,
      PlayResponseCode.developerError,
      PlayResponseCode.error,
    ]) {
      play.launchResult = PlayLaunchResult(code);
      final result = await choose();
      expect(result, isA<AlternativeBillingUnavailable>(), reason: '$code');
      expect(result, isNot(isA<AlternativeBillingCancelled>()));
      expect(result, isNot(isA<AlternativeBillingNeedsRecovery>()));
    }
  });

  test('launch exception is unavailable', () async {
    play.launchError = const PlayBillingException('launch_failed');
    final result = await choose();
    expect(result.runtimeType, AlternativeBillingUnavailable);
  });

  test('not_connected on launch reconnects next time', () async {
    play.launchError = const PlayBillingException('not_connected');
    expect(await choose(), isA<AlternativeBillingUnavailable>());
    play.launchError = null;
    emitLater(_updated([_purchase()]));
    expect(await choose(), isA<PlayBillingChosen>());
    expect(play.connects.length, 2);
  });

  test(
    'purchase of another profile id is ignored, matching accepted',
    () async {
      emitLater(_updated([_purchase(profile: 'lvz_cp_99', token: 'stale')]));
      Future<void>.delayed(
        const Duration(milliseconds: 30),
        () => play.controller.add(_updated([_purchase(token: 'mine')])),
      );
      final result = await choose();
      expect((result as PlayBillingChosen).purchase.purchaseToken, 'mine');
    },
  );

  test('purchase of another product or unspecified state is ignored', () async {
    emitLater(
      _updated([
        _purchase(product: 'coins_other'),
        _purchase(state: PlayPurchaseState.unspecified),
      ]),
    );
    expect(await choose(), isA<AlternativeBillingNeedsRecovery>());
  });

  test('matching purchase is picked among several', () async {
    emitLater(
      _updated([
        _purchase(profile: 'lvz_cp_1', token: 'a'),
        _purchase(token: 'b'),
      ]),
    );
    final result = await choose();
    expect((result as PlayBillingChosen).purchase.purchaseToken, 'b');
  });

  test('timeout asks for recovery', () async {
    final result = await choose();
    expect(
      result,
      isA<AlternativeBillingNeedsRecovery>().having(
        (r) => r.reason,
        'reason',
        PlayRecoveryReason.timedOut,
      ),
    );
  });

  test(
    'subscribes before launch: a sync event during launch is caught',
    () async {
      play.duringLaunch = () => play.controller.add(_updated([_purchase()]));
      final result = await choose();
      expect(play.listenedAtLaunch, isTrue);
      expect(result, isA<PlayBillingChosen>());
    },
  );

  test('listener is released after the outcome', () async {
    emitLater(_updated([_purchase()]));
    await choose();
    expect(play.controller.hasListener, isFalse);
  });

  test('a late event after the outcome does not leak into next call', () async {
    emitLater(_updated([_purchase(token: 'first')]));
    await choose();
    play.controller.add(_updated([_purchase(token: 'late')]));
    emitLater(_updated([_purchase(token: 'second')]));
    final result = await choose();
    expect((result as PlayBillingChosen).purchase.purchaseToken, 'second');
  });
}
