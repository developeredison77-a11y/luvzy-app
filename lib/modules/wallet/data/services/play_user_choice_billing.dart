import 'dart:async';

import '../../domain/entities/coin_package.dart';
import '../../domain/entities/play_order.dart';
import '../../domain/services/alternative_billing.dart';
import '../../domain/services/play_billing.dart';
import '../../domain/services/play_billing_flags.dart';

/// Google Play purchase sheet with user choice billing (India).
///
/// Opens the sheet for the server's [PlayOrder] and waits for the first
/// outcome that belongs to that order: a Play purchase (purchased or pending,
/// matched by the order's obfuscated profile id), or the user picking the
/// developer's billing (external transaction token). Never consumes a
/// purchase (the server does) and never logs a token.
class PlayUserChoiceBilling implements AlternativeBillingChoice {
  PlayUserChoiceBilling(
    this._play, {
    required bool Function() userChoiceEnabled,
    this.timeout = const Duration(minutes: 10),
    PlayPurchaseActivity? activity,
  }) : _userChoiceEnabled = userChoiceEnabled,
       _activity = activity;

  final PlayBilling _play;

  /// Told while a flow is open, so recovery leaves its purchase alone.
  final PlayPurchaseActivity? _activity;

  /// Whether to connect with the user choice dialog (`AppEnv.userChoiceBilling`
  /// and the server's `alternative_billing`), read at each purchase.
  final bool Function() _userChoiceEnabled;

  /// How long to wait for an outcome after the sheet opened. Long: the user
  /// may pay slowly. On expiry the caller gets a recovery result.
  final Duration timeout;

  Future<void>? _connecting;
  bool? _connectedWithUserChoice;

  Future<void> _ensureConnected() {
    final userChoice = _userChoiceEnabled();
    final pending = _connecting;
    if (pending != null && _connectedWithUserChoice == userChoice) {
      return pending;
    }
    final hadConnection = pending != null;
    _connectedWithUserChoice = userChoice;
    final attempt = () async {
      if (hadConnection) await _play.endConnection();
      await _play.connect(userChoice: userChoice);
    }();
    _connecting = attempt;
    // A failed connect must not be cached.
    attempt.catchError((Object _) {
      if (identical(_connecting, attempt)) {
        _connecting = null;
        _connectedWithUserChoice = null;
      }
    });
    return attempt;
  }

  @override
  Future<AlternativeBillingResult> chooseBilling(
    CoinPackage pack, {
    PlayOrder? playOrder,
  }) async {
    if (playOrder == null) return const AlternativeBillingUnavailable();

    _activity?.begin();
    final outcome = Completer<AlternativeBillingResult>();
    StreamSubscription<PlayBillingEvent>? subscription;
    try {
      await _ensureConnected();
      // Subscribe before launching: an outcome may arrive during `launch`.
      subscription = _play.events.listen((event) {
        final result = _resultFor(event, playOrder);
        if (result != null && !outcome.isCompleted) outcome.complete(result);
      });
      final launched = await _play.launch(
        productId: playOrder.productId,
        obfuscatedAccountId: playOrder.obfuscatedAccountId,
        obfuscatedProfileId: playOrder.obfuscatedProfileId,
      );
      if (!launched.isOk && !outcome.isCompleted) {
        return _resultForCode(launched.responseCode);
      }
      return await outcome.future.timeout(
        timeout,
        onTimeout: () =>
            const AlternativeBillingNeedsRecovery(PlayRecoveryReason.timedOut),
      );
    } on PlayBillingException catch (error) {
      if (error.isNotConnected) {
        _connecting = null;
        _connectedWithUserChoice = null;
      }
      return const AlternativeBillingUnavailable();
    } finally {
      await subscription?.cancel();
      _activity?.end();
    }
  }

  AlternativeBillingResult _resultForCode(int code) => switch (code) {
    PlayResponseCode.userCanceled => const AlternativeBillingCancelled(),
    PlayResponseCode.itemAlreadyOwned => const AlternativeBillingNeedsRecovery(
      PlayRecoveryReason.alreadyOwned,
    ),
    _ => const AlternativeBillingUnavailable(),
  };

  /// The result [event] settles for [order], or null when it is not about
  /// this order (another product or purchase, or nothing usable in it).
  AlternativeBillingResult? _resultFor(
    PlayBillingEvent event,
    PlayOrder order,
  ) {
    switch (event) {
      case PlayUserChoiceSelected():
        if (event.externalTransactionToken.isEmpty ||
            !event.productIds.contains(order.productId)) {
          return null;
        }
        return AlternativeBillingChosen(event.externalTransactionToken);
      case PlayPurchasesUpdated():
        if (event.responseCode != PlayResponseCode.ok) {
          return _resultForCode(event.responseCode);
        }
        for (final purchase in event.purchases) {
          if (purchase.productIds.contains(order.productId) &&
              purchase.obfuscatedProfileId == order.obfuscatedProfileId &&
              purchase.purchaseState != PlayPurchaseState.unspecified) {
            return PlayBillingChosen(purchase);
          }
        }
        return null;
    }
  }
}
