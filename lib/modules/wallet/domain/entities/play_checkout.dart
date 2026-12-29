import 'package:equatable/equatable.dart';

import '../services/play_billing.dart';
import 'coin_package.dart';

/// Coins are bought through Google Play: the Play products (with their
/// prices) known so far, by product id. A screen on the Razorpay path has no
/// [PlayCheckout].
class PlayCheckout extends Equatable {
  const PlayCheckout([this.products = const {}]);

  final Map<String, PlayProduct> products;

  /// The price Google Play asks for [package]; null while it is not known.
  String? priceOf(CoinPackage package) {
    final price = products[package.playProductId]?.formattedPrice;
    return price == null || price.isEmpty ? null : price;
  }

  @override
  List<Object?> get props => [products];
}
