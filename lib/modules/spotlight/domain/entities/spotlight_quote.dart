import 'package:equatable/equatable.dart';

/// The server's price for the chosen dates (`POST /spotlight/quote`). The
/// app shows it exactly and never recomputes any figure.
class SpotlightQuote extends Equatable {
  const SpotlightQuote({
    required this.dates,
    required this.dayCount,
    required this.packageCode,
    required this.coins,
    required this.dailyRate,
    required this.discountCoins,
    required this.balance,
    required this.missingCoins,
    required this.remainingBalance,
  });

  final List<String> dates;
  final int dayCount;

  /// `one_day`, `three_day`, `seven_day` or a custom package.
  final String packageCode;
  final int coins;
  final int dailyRate;
  final int discountCoins;
  final int balance;

  /// Coins the member lacks; above zero the booking is not offered.
  final int missingCoins;
  final int remainingBalance;

  bool get affordable => missingCoins <= 0;

  @override
  List<Object?> get props => [
    dates,
    dayCount,
    packageCode,
    coins,
    dailyRate,
    discountCoins,
    balance,
    missingCoins,
    remainingBalance,
  ];
}
