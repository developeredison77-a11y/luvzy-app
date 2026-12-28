import '../../../domain/entities/coin_order.dart';
import '../../../domain/entities/coin_package.dart';
import '../../../domain/entities/wallet_transaction.dart';

/// Layout-only content for the wallet loading skeletons: the page draws its
/// real widgets with these values and a `PageSkeleton` paints them as bones.
/// Nothing here is ever shown as content; it gives text the length real text
/// has (coin counts, prices, ledger lines).
abstract final class WalletPlaceholders {
  /// A balance of the usual width.
  static const balance = 12500;

  /// The packs the page drew last: the next load's skeleton has their
  /// number, badges and bonus lines (the catalog rarely changes). Images are
  /// left out, so the skeleton makes no request.
  static List<CoinPackage>? _seen;

  /// Called with the loaded packs.
  static void remember(List<CoinPackage> packages) {
    if (packages.isEmpty) return;
    _seen = [
      for (final p in packages)
        CoinPackage(
          id: p.id,
          code: p.code,
          name: p.name,
          coins: p.coins,
          bonusCoins: p.bonusCoins,
          totalCoins: p.totalCoins,
          priceMinor: p.priceMinor,
          currency: p.currency,
          label: p.label,
        ),
    ];
  }

  /// The packs to draw as bones: the last loaded ones, else the launch
  /// catalog (backend `CoinPackageSeeder`).
  static List<CoinPackage> get packs => _seen ?? _launchCatalog;

  static List<CoinPackage> get _launchCatalog => [
    _pack(1, 99, 9, 'Welcome offer'),
    _pack(2, 200, 99),
    _pack(3, 300, 149),
    _pack(4, 400, 199),
    _pack(5, 600, 299),
    _pack(6, 1000, 499, 'Trending'),
    _pack(7, 2000, 899, 'Popular'),
    _pack(8, 4000, 1799),
    _pack(9, 10000, 4499, 'Best value'),
    _pack(10, 20000, 7999),
    _pack(11, 60000, 23999),
    _pack(12, 100000, 39999),
  ];

  static CoinPackage _pack(int n, int coins, int rupees, [String? label]) =>
      CoinPackage(
        id: -n,
        code: 'p$n',
        name: 'Pack $n',
        coins: coins,
        bonusCoins: 0,
        totalCoins: coins,
        priceMinor: rupees * 100,
        currency: 'INR',
        label: label,
      );

  /// [count] ledger lines, credits and debits alternating.
  static List<WalletTransaction> transactions(int count) => [
    for (var i = 0; i < count; i++)
      WalletTransaction(
        id: 'placeholder-$i',
        direction: i.isEven ? 'debit' : 'credit',
        coins: i.isEven ? 120 : 500,
        balanceAfter: 12500 - i * 120,
        type: 'placeholder',
        description: i.isEven ? 'Video call' : 'Coin purchase',
        createdAt: DateTime(2026, 12, 10 - i, 18, 30),
      ),
  ];

  /// [count] coin purchases.
  static List<CoinOrder> orders(int count) => [
    for (var i = 0; i < count; i++)
      CoinOrder(
        id: -(i + 1),
        status: CoinOrderStatus.paid,
        packageName: 'Popular pack',
        coins: 1200,
        amountMinor: 99900,
        createdAt: DateTime(2026, 12, 10 - i, 18, 30),
        paidAt: DateTime(2026, 12, 10 - i, 18, 31),
      ),
  ];
}
