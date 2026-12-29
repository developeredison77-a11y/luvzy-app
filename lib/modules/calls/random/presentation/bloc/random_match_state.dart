import 'package:equatable/equatable.dart';

import '../../../../wallet/domain/entities/coin_package.dart';
import '../../../../wallet/domain/entities/play_checkout.dart';
import '../../../domain/entities/random_match.dart';

/// Why a Random Call search failed, for the page to word.
enum RandomMatchFailureKind { network, unavailable, forbidden, other }

/// The Random Call page. Every state carries the last known coin [balance]
/// and the photos for the searching animation ([orbitPhotos], real hosts).
sealed class RandomMatchState extends Equatable {
  const RandomMatchState({this.balance, this.orbitPhotos = const []});

  final int? balance;
  final List<String> orbitPhotos;

  @override
  List<Object?> get props => [balance, orbitPhotos];
}

final class RandomMatchInitial extends RandomMatchState {
  const RandomMatchInitial({super.balance, super.orbitPhotos});
}

final class RandomMatchSearching extends RandomMatchState {
  const RandomMatchSearching({super.balance, super.orbitPhotos});
}

/// Looking for someone else after "Shuffle".
final class RandomMatchShuffling extends RandomMatchState {
  const RandomMatchShuffling({super.balance, super.orbitPhotos});
}

/// A host was found; the countdown starts next.
final class RandomMatchFound extends RandomMatchState {
  const RandomMatchFound(this.host, {super.balance, super.orbitPhotos});

  final RandomMatchHost host;

  @override
  List<Object?> get props => [...super.props, host];
}

/// The countdown to the call. [paused]: the page is not in front, nothing
/// ticks; on return the match is re-checked and the countdown restarts.
final class RandomMatchCountdown extends RandomMatchState {
  const RandomMatchCountdown(
    this.host, {
    required this.secondsLeft,
    this.paused = false,
    super.balance,
    super.orbitPhotos,
  });

  final RandomMatchHost host;
  final int secondsLeft;
  final bool paused;

  @override
  List<Object?> get props => [...super.props, host, secondsLeft, paused];
}

/// Re-checking the match with the server (at 0, or after a pause).
final class RandomMatchConnecting extends RandomMatchState {
  const RandomMatchConnecting(this.host, {super.balance, super.orbitPhotos});

  final RandomMatchHost host;

  @override
  List<Object?> get props => [...super.props, host];
}

/// Hand-off signal, emitted once: the page places the call now with
/// `CallTarget.randomMatch(host.profileKey)` and `preconfirmed: true`.
final class RandomMatchCallReady extends RandomMatchState {
  const RandomMatchCallReady(this.host, {super.balance, super.orbitPhotos});

  final RandomMatchHost host;

  @override
  List<Object?> get props => [...super.props, host];
}

/// The page handed the call to the active call bloc.
final class RandomMatchCallInitiated extends RandomMatchState {
  const RandomMatchCallInitiated(this.host, {super.balance, super.orbitPhotos});

  final RandomMatchHost host;

  @override
  List<Object?> get props => [...super.props, host];
}

/// A state of the coins panel: the call needs [requiredCoins] and the member
/// has less. [packs] are Home's coin packs when [checkoutOffered]; otherwise
/// the page offers the wallet.
sealed class RandomMatchCoinsState extends RandomMatchState {
  const RandomMatchCoinsState({
    required this.requiredCoins,
    required this.packs,
    required this.checkoutOffered,
    this.platform,
    this.testMode = false,
    this.playBilling = false,
    this.alternativeBilling = false,
    this.play,
    super.balance,
    super.orbitPhotos,
  });

  final int requiredCoins;
  final List<CoinPackage> packs;
  final bool checkoutOffered;
  final String? platform;
  final bool testMode;
  final bool playBilling;
  final bool alternativeBilling;

  /// Set when [packs] are sold through Google Play.
  final PlayCheckout? play;

  @override
  List<Object?> get props => [
    ...super.props,
    requiredCoins,
    packs,
    checkoutOffered,
    platform,
    testMode,
    playBilling,
    alternativeBilling,
    play,
  ];
}

/// The member cannot pay the call.
final class RandomMatchInsufficientCoins extends RandomMatchCoinsState {
  const RandomMatchInsufficientCoins({
    required super.requiredCoins,
    required super.packs,
    required super.checkoutOffered,
    super.platform,
    super.testMode,
    super.playBilling,
    super.alternativeBilling,
    super.play,
    super.balance,
    super.orbitPhotos,
  });
}

/// A coin purchase is under way, or awaiting credit ([buyingId] is the pack
/// being bought). It keeps the packs, so the panel stays as it was.
final class RandomMatchPurchasing extends RandomMatchCoinsState {
  const RandomMatchPurchasing({
    required super.requiredCoins,
    required super.packs,
    required super.checkoutOffered,
    this.buyingId,
    super.platform,
    super.testMode,
    super.playBilling,
    super.alternativeBilling,
    super.play,
    super.balance,
    super.orbitPhotos,
  });

  final int? buyingId;

  @override
  List<Object?> get props => [...super.props, buyingId];
}

/// No host is online. [exhausted]: every eligible host was already shown,
/// so "Try again" starts over with a clean list.
final class RandomMatchNoHosts extends RandomMatchState {
  const RandomMatchNoHosts({
    required this.exhausted,
    super.balance,
    super.orbitPhotos,
  });

  final bool exhausted;

  @override
  List<Object?> get props => [...super.props, exhausted];
}

/// The matched host can no longer be called.
final class RandomMatchHostUnavailable extends RandomMatchState {
  const RandomMatchHostUnavailable({super.balance, super.orbitPhotos});
}

final class RandomMatchFailed extends RandomMatchState {
  const RandomMatchFailed(
    this.kind, {
    this.message,
    super.balance,
    super.orbitPhotos,
  });

  final RandomMatchFailureKind kind;

  /// The server's own message, when it sent one.
  final String? message;

  @override
  List<Object?> get props => [...super.props, kind, message];
}

final class RandomMatchCancelled extends RandomMatchState {
  const RandomMatchCancelled({super.balance, super.orbitPhotos});
}
