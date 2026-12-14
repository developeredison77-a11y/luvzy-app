import 'package:flutter/material.dart';

import '../../../../../shared/widgets/entrance_animation.dart';
import '../../../../../shared/widgets/skeletons.dart';
import '../../../domain/entities/coin_package.dart';
import 'coin_pack_card.dart';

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
    super.key,
  });

  final List<CoinPackage> packages;

  /// Null while purchases are unavailable or one is running.
  final void Function(CoinPackage package)? onBuy;

  /// The pack whose purchase is running, if any.
  final int? busyId;

  @override
  Widget build(BuildContext context) {
    final tiers = coinPackTiers(packages);
    return _Rows(
      count: packages.length,
      itemBuilder: (context, i) {
        final package = packages[i];
        final buy = onBuy;
        return EntranceAnimation(
          id: 'pack-${package.id}',
          index: i,
          child: CoinPackCard(
            package: package,
            tier: tiers[i],
            busy: busyId == package.id,
            onBuy: buy == null ? null : () => buy(package),
          ),
        );
      },
    );
  }
}

/// Tile-shaped placeholders while the packs load.
class CoinPackGridSkeleton extends StatelessWidget {
  const CoinPackGridSkeleton({super.key});

  @override
  Widget build(BuildContext context) => SkeletonShimmer(
    child: _Rows(
      count: 6,
      itemBuilder: (context, i) =>
          const LoadingSkeleton(height: double.infinity, radius: 16),
    ),
  );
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
