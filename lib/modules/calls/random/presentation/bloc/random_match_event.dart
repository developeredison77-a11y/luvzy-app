import 'package:equatable/equatable.dart';

sealed class RandomMatchEvent extends Equatable {
  const RandomMatchEvent();

  @override
  List<Object?> get props => [];
}

/// The Random Call page opened: start the first search.
final class RandomMatchStarted extends RandomMatchEvent {
  const RandomMatchStarted();
}

/// Cancel (or back) before the call is handed off. Safe to repeat.
final class RandomMatchCancelRequested extends RandomMatchEvent {
  const RandomMatchCancelRequested();
}

/// "Shuffle": find someone else. Only while a match is shown.
final class RandomMatchShuffleRequested extends RandomMatchEvent {
  const RandomMatchShuffleRequested();
}

/// Try again after no one was found, the host went away or an error.
final class RandomMatchRetryRequested extends RandomMatchEvent {
  const RandomMatchRetryRequested();
}

/// The page is in front of the member ([foreground] true) or not (app in the
/// background, or another route on top).
final class RandomMatchForegroundChanged extends RandomMatchEvent {
  const RandomMatchForegroundChanged(this.foreground);

  final bool foreground;

  @override
  List<Object?> get props => [foreground];
}

/// A coin purchase of the pack [packId] was started from the coins sheet.
final class RandomMatchPurchaseStarted extends RandomMatchEvent {
  const RandomMatchPurchaseStarted(this.packId);

  final int packId;

  @override
  List<Object?> get props => [packId];
}

/// The purchase ended without credit (cancelled or failed): show the coins
/// sheet again.
final class RandomMatchPurchaseAbandoned extends RandomMatchEvent {
  const RandomMatchPurchaseAbandoned();
}

/// A purchase finished. [verified] true: the coins are credited, search
/// again. False: payment is still pending, keep waiting.
final class RandomMatchPurchaseCompleted extends RandomMatchEvent {
  const RandomMatchPurchaseCompleted({required this.verified});

  final bool verified;

  @override
  List<Object?> get props => [verified];
}

/// A pack was tapped without a Google Play price: ask Play again.
final class RandomMatchPlayPricesRequested extends RandomMatchEvent {
  const RandomMatchPlayPricesRequested();
}

/// The member came back from the wallet page.
final class RandomMatchReturnedFromWallet extends RandomMatchEvent {
  const RandomMatchReturnedFromWallet();
}

/// The page started the call (after `RandomMatchCallReady`).
final class RandomMatchCallHandedOff extends RandomMatchEvent {
  const RandomMatchCallHandedOff();
}

/// The call is being set up or live (the active call left idle).
final class RandomMatchCallStarted extends RandomMatchEvent {
  const RandomMatchCallStarted();
}

/// Placing the call failed (the server's [statusCode] and [code]).
final class RandomMatchCallFailed extends RandomMatchEvent {
  const RandomMatchCallFailed({
    this.statusCode,
    this.code,
    this.requiredCoins,
    this.balance,
  });

  final int? statusCode;
  final String? code;

  /// With a 422: what the call needs and what the member has.
  final int? requiredCoins;
  final int? balance;

  @override
  List<Object?> get props => [statusCode, code, requiredCoins, balance];
}

/// Internal: one second of the countdown passed. [generation] drops ticks of
/// an older run.
final class RandomMatchTicked extends RandomMatchEvent {
  const RandomMatchTicked(this.generation);

  final int generation;

  @override
  List<Object?> get props => [generation];
}

/// Internal: the wallet may have changed.
final class RandomMatchWalletChanged extends RandomMatchEvent {
  const RandomMatchWalletChanged();
}
