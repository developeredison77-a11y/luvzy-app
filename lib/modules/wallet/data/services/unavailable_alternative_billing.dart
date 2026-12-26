import '../../domain/entities/coin_package.dart';
import '../../domain/entities/play_order.dart';
import '../../domain/services/alternative_billing.dart';

/// Default: the choice flow is not available, so no purchase can start on
/// Android until Play user choice billing is wired.
class UnavailableAlternativeBilling implements AlternativeBillingChoice {
  const UnavailableAlternativeBilling();

  @override
  Future<AlternativeBillingResult> chooseBilling(
    CoinPackage pack, {
    PlayOrder? playOrder,
  }) async => const AlternativeBillingUnavailable();
}
