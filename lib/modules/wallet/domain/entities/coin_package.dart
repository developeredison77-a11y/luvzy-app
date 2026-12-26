import 'package:equatable/equatable.dart';

/// A coin pack for sale, exactly as the server lists it. The price is the
/// server's [priceMinor] (paise); the app only formats it.
class CoinPackage extends Equatable {
  const CoinPackage({
    required this.id,
    required this.code,
    required this.name,
    required this.coins,
    required this.bonusCoins,
    required this.totalCoins,
    required this.priceMinor,
    required this.currency,
    this.label,
    this.imageUrl,
    this.playProductId,
  });

  final int id;
  final String code;
  final String name;
  final int coins;
  final int bonusCoins;
  final int totalCoins;
  final int priceMinor;
  final String currency;
  final String? label;

  /// Admin-uploaded coin picture (public, versioned http(s) URL), or null to
  /// show the built-in tier art.
  final String? imageUrl;

  /// Google Play in-app product id of the pack, or null when it is not sold
  /// through Play.
  final String? playProductId;

  @override
  List<Object?> get props => [
    id,
    code,
    name,
    coins,
    bonusCoins,
    totalCoins,
    priceMinor,
    currency,
    label,
    imageUrl,
    playProductId,
  ];
}
