import 'package:equatable/equatable.dart';

import '../../../host_plans/domain/entities/host_plan.dart';
import '../../../wallet/domain/entities/coin_package.dart';

/// The promo card of Home: a boy's coin packs, a paid girl's plan rates, or
/// nothing. Every number is the server's.
sealed class HomePromo extends Equatable {
  const HomePromo();

  @override
  List<Object?> get props => [];
}

/// The promoted coin packs: those with a promotional label, else the first
/// three, in the server's order; for a boy who may buy coins in this app.
final class HomeCoinPacksPromo extends HomePromo {
  const HomeCoinPacksPromo(
    this.packs, {
    this.platform,
    this.testMode = false,
    this.playBilling = false,
    this.alternativeBilling = false,
  });

  final List<CoinPackage> packs;

  /// What the server saw as the client platform (`payments.platform`), for
  /// a purchase started from Home; null: the app's own.
  final String? platform;

  /// Razorpay runs in test mode: the confirm dialog says no real money moves.
  final bool testMode;

  /// `payments.play_billing.enabled` and `.alternative_billing`, passed to
  /// the purchase request.
  final bool playBilling;
  final bool alternativeBilling;

  @override
  List<Object?> get props => [
    packs,
    platform,
    testMode,
    playBilling,
    alternativeBilling,
  ];
}

/// What the girl's current plan pays per unit ([earnings], paise).
final class HomePlanRatesPromo extends HomePromo {
  const HomePlanRatesPromo({
    required this.planName,
    required this.earnings,
    required this.chatMessageLimit,
  });

  final String planName;
  final HostPlanEarnings earnings;

  /// How many messages one chat package covers.
  final int chatMessageLimit;

  @override
  List<Object?> get props => [planName, earnings, chatMessageLimit];
}

/// Nothing to promote (no plan, payments off, or the account has none).
final class HomeNoPromo extends HomePromo {
  const HomeNoPromo();
}
