import 'package:flutter/material.dart';

import '../../../../../shared/widgets/entrance_animation.dart';
import '../../../../../shared/widgets/page_skeleton.dart';
import '../../../domain/services/play_billing.dart';
import '../../../domain/entities/coin_package.dart';
import 'coin_pack_card.dart';
import 'wallet_placeholders.dart';

const _gap = 10.0;
const _aspect = .66;

/// Columns for [width]: 3 on phones, 4-6 from 600 logical pixels up.
int coinPackColumns(double width) {
  if (width < 600) return 3;
  return ((width + _gap) / (150 + _gap)).floor().clamp(4, 6);
}

/// Coin packs as rows of equal tiles. Not scrollable: it sits inside the
/// page's header list.
class CoinPackGrid extends StatelessWidget {
  const CoinPackGrid({
    required this.packages,
    required this.onBuy,
    this.busyId,
    this.playProducts,
    this.disableUnsold = true,
    super.key,
  });

  final List<CoinPackage> packages;

  /// Null while purchases are unavailable or one is running.
  final void Function(CoinPackage package)? onBuy;

  /// The pack whose purchase is running, if any.
  final int? busyId;

  /// The Play products by id when Play sells the packs and answered: a pack
  /// shows its Play price, and one Play does not know cannot be bought
  /// (unless [disableUnsold] is off: [onBuy] then says why).
  /// Null (Razorpay): show the server price and leave buying to [onBuy].
  final Map<String, PlayProduct>? playProducts;
  final bool disableUnsold;

  @override
  Widget build(BuildContext context) {
    WalletPlaceholders.remember(packages);
    final tiers = coinPackTiers(packages);
    return _Rows(
      count: packages.length,
      itemBuilder: (context, i) {
        final package = packages[i];
        final buy = onBuy;
        final products = playProducts;
        final product = products?[package.playProductId];
        final unsold = disableUnsold && products != null && product == null;
        return EntranceAnimation(
          id: 'pack-${package.id}',
          index: i,
          child: CoinPackCard(
            package: package,
            tier: tiers[i],
            busy: busyId == package.id,
            playPrice: product?.formattedPrice,
            onPlay: products != null,
            onBuy: buy == null || unsold ? null : () => buy(package),
          ),
        );
      },
    );
  }
}

/// The real pack tiles of placeholder packs, painted as bones, while the
/// packs load.
class CoinPackGridSkeleton extends StatelessWidget {
  const CoinPackGridSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final packs = WalletPlaceholders.packs;
    final tiers = coinPackTiers(packs);
    return PageSkeleton(
      child: _Rows(
        count: packs.length,
        itemBuilder: (context, i) =>
            CoinPackCard(package: packs[i], tier: tiers[i], onBuy: null),
      ),
    );
  }
}

class _Rows extends StatelessWidget {
  const _Rows({required this.count, required this.itemBuilder});

  final int count;
  final Widget Function(BuildContext context, int index) itemBuilder;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = coinPackColumns(constraints.maxWidth);
      final rows = (count / columns).ceil();
      return Padding(
        // Room for the badges that overlap the top edge of the first row.
        padding: const EdgeInsets.only(top: 10),
        child: Column(
          children: [
            for (var r = 0; r < rows; r++) ...[
              if (r > 0) const SizedBox(height: _gap + 6),
              Row(
                children: [
                  for (var c = 0; c < columns; c++) ...[
                    if (c > 0) const SizedBox(width: _gap),
                    Expanded(
                      child: r * columns + c < count
                          ? AspectRatio(
                              aspectRatio: _aspect,
                              child: itemBuilder(context, r * columns + c),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
      );
    },
  );
}
