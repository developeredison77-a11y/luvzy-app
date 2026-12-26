import '../services/play_billing.dart';

/// The Play products (with their localized prices) for [productIds], keyed by
/// product id. Throws [PlayBillingException] when Play cannot be reached.
class QueryPlayProducts {
  const QueryPlayProducts(
    this._play, {
    required bool Function() userChoiceEnabled,
  }) : _userChoiceEnabled = userChoiceEnabled;

  final PlayBilling _play;

  /// Same connection setting as the purchase flow (see `RecoverPlayPurchases`).
  final bool Function() _userChoiceEnabled;

  Future<Map<String, PlayProduct>> call(List<String> productIds) async {
    if (productIds.isEmpty) return const {};
    await _play.connect(userChoice: _userChoiceEnabled());
    final products = await _play.queryProducts(productIds);
    return {for (final product in products) product.productId: product};
  }
}
