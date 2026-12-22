import '../../../../core/errors/failure.dart';
import '../../../host_plans/domain/usecases/get_current_host_plan.dart';
import '../../../wallet/domain/usecases/get_coin_packages.dart';
import '../../../wallet/domain/usecases/get_wallet_summary.dart';
import '../entities/home_promo.dart';

/// Reads the Home promo: a girl's current plan rates, or a boy's badged coin
/// packs when this app may sell coins. A missing plan or an account that has
/// none is [HomeNoPromo]; forbidden/not-found reads also become [HomeNoPromo].
/// Transient failures (network, server, etc.) propagate so the UI can keep the
/// last loaded value and surface a retry. With checkout disabled in this build
/// a boy's promo makes no request at all.
class GetHomePromo {
  const GetHomePromo({
    required GetWalletSummary wallet,
    required GetCoinPackages packages,
    required GetCurrentHostPlan currentPlan,
    required this.checkoutEnabled,
  }) : _wallet = wallet,
       _packages = packages,
       _currentPlan = currentPlan;

  /// The build's in-app checkout switch (the wallet page's gate).
  final bool checkoutEnabled;

  final GetWalletSummary _wallet;
  final GetCoinPackages _packages;
  final GetCurrentHostPlan _currentPlan;

  /// How many packs show when none carries a promotional label.
  static const fallbackPacks = 3;

  Future<HomePromo> call({required bool girl}) async {
    try {
      return girl ? await _girl() : await _boy();
    } on Failure catch (failure) {
      if (failure.kind == FailureKind.forbidden ||
          failure.kind == FailureKind.notFound) {
        return const HomeNoPromo();
      }
      rethrow;
    }
  }

  Future<HomePromo> _girl() async {
    final current = await _currentPlan();
    final plan = current.plan;
    final earnings = plan?.earnings;
    if (plan == null || earnings == null) return const HomeNoPromo();
    return HomePlanRatesPromo(
      planName: plan.name,
      earnings: earnings,
      chatMessageLimit: plan.chatMessageLimit,
    );
  }

  Future<HomePromo> _boy() async {
    if (!checkoutEnabled) return const HomeNoPromo();
    // Both reads start together, so the card waits for one round trip, not
    // two. The packs' result (or failure) only counts when payments are on.
    final packsRead = _packages();
    packsRead.ignore();
    final summary = await _wallet();
    if (!summary.payments.enabled) return const HomeNoPromo();
    final packs = await packsRead;
    if (packs.isEmpty) return const HomeNoPromo();
    // Badged packs (the admin's promotional label) in the server's order;
    // none badged: the first few.
    final badged = [
      for (final pack in packs)
        if (pack.label?.trim().isNotEmpty ?? false) pack,
    ];
    return HomeCoinPacksPromo(
      badged.isNotEmpty ? badged : packs.take(fallbackPacks).toList(),
      platform: summary.payments.platform,
      testMode: summary.payments.isTestMode,
    );
  }
}
