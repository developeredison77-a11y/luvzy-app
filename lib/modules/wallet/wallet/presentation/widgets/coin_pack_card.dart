import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/glass/glass_card.dart';
import '../../../../../shared/widgets/page_skeleton.dart';
import '../../../domain/entities/coin_package.dart';
import '../format/coin_formats.dart';

/// The picture tier (1..6) of each pack, in the order of [packages]: packs are
/// ranked by total coins (stable) and spread over the six pictures.
List<int> coinPackTiers(List<CoinPackage> packages) {
  final count = packages.length;
  final order = List<int>.generate(count, (i) => i)
    ..sort((a, b) {
      final byCoins = packages[a].totalCoins.compareTo(packages[b].totalCoins);
      return byCoins != 0 ? byCoins : a.compareTo(b);
    });
  final tiers = List<int>.filled(count, 1);
  for (var rank = 0; rank < count; rank++) {
    tiers[order[rank]] = count <= 1
        ? 1
        : 1 + ((rank * 5) / (count - 1)).round();
  }
  return tiers;
}

/// The "N% More" line, or null when the pack has no bonus.
String? coinPackBonusText(CoinPackage package, String locale) {
  final l10n = appText;
  if (package.bonusCoins <= 0) return null;
  final percent = package.coins > 0
      ? (package.bonusCoins * 100) ~/ package.coins
      : 0;
  return percent >= 1
      ? l10n.walletPackBonusPercent(formatCoins(locale, percent))
      : l10n.walletPackBonusFlat(formatCoins(locale, package.bonusCoins));
}

/// The icon of a promotional badge label.
IconData coinPackBadgeIcon(String label) {
  final lower = label.toLowerCase();
  if (lower.contains('hot') || lower.contains('trending')) {
    return Icons.local_fire_department_rounded;
  }
  if (lower.contains('popular')) return Icons.star_rounded;
  return Icons.auto_awesome_rounded;
}

/// One coin pack as a compact tile (coins, bonus, picture, price). The whole
/// tile is one button that calls [onBuy].
class CoinPackCard extends StatelessWidget {
  const CoinPackCard({
    required this.package,
    required this.onBuy,
    this.tier = 1,
    this.busy = false,
    this.playPrice,
    this.onPlay = false,
    super.key,
  });

  final CoinPackage package;

  /// 1..6: which coin picture the tile shows.
  final int tier;

  /// Null while purchases are unavailable or another one is running.
  final VoidCallback? onBuy;
  final bool busy;

  /// The localized price Google Play shows for this pack; it replaces the
  /// server price when set.
  final String? playPrice;

  /// Google Play sells this pack: without [playPrice] the tile shows no price,
  /// never the server's.
  final bool onPlay;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final locale = l10n.localeName;
    final bonus = coinPackBonusText(package, locale);
    final playPrice = this.playPrice;
    final noPlayPrice = onPlay && (playPrice == null || playPrice.isEmpty);
    final price = noPlayPrice
        ? l10n.walletPlayPricePlaceholder
        : playPrice != null && playPrice.isNotEmpty
        ? playPrice
        : formatMoneyMinor(locale, package.priceMinor, package.currency);
    final total = formatCoins(locale, package.totalCoins);
    final label = [
      l10n.walletPackTotalCoins(total),
      if (bonus != null) bonus,
      noPlayPrice ? l10n.walletPlayPriceUnknown : price,
    ].join(', ');
    final badge = package.label?.trim();
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: Semantics(
            container: true,
            button: true,
            enabled: onBuy != null,
            label: label,
            hint: l10n.walletPackBuyHint,
            onTap: onBuy,
            child: ExcludeSemantics(
              child: GlassCard(
                radius: 16,
                padding: const EdgeInsets.fromLTRB(8, 14, 8, 8),
                onTap: onBuy,
                child: Column(
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.monetization_on_rounded,
                            color: Palette.gold,
                            size: 18,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            total,
                            style: Styles.quicksand18Bold.copyWith(
                              color: colors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      height: 16,
                      child: bonus == null
                          ? null
                          : Text(
                              bonus,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Styles.quicksand11Bold.copyWith(
                                color: colors.textMuted,
                              ),
                            ),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: _CoinPicture(
                          imageUrl: package.imageUrl,
                          tier: tier,
                        ),
                      ),
                    ),
                    // Only the price dims while buying is off (the app's
                    // checkout lock), so the packs stay readable.
                    Opacity(
                      opacity: onBuy == null && !busy ? .5 : 1,
                      child: _PriceButton(price: price, busy: busy),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (badge != null && badge.isNotEmpty)
          Positioned(
            top: -10,
            // The pill may overhang the tile a little so labels like
            // "Most popular" fit on phones.
            left: -4,
            right: -4,
            child: Center(child: _Badge(label: badge)),
          ),
      ],
    );
  }
}

class _PriceButton extends StatelessWidget {
  const _PriceButton({required this.price, required this.busy});

  final String price;
  final bool busy;

  @override
  Widget build(BuildContext context) => SkeletonBone(
    radius: 12,
    child: Container(
      height: 34,
      width: double.infinity,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: Palette.gold.withValues(alpha: .18),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Palette.gold.withValues(alpha: .35)),
      ),
      child: busy
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Palette.gold,
              ),
            )
          : FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                price,
                style: Styles.quicksand14Bold.copyWith(color: Palette.gold),
              ),
            ),
    ),
  );
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => SkeletonBone(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: Palette.pink,
        borderRadius: BorderRadius.circular(Glass.pillRadius),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(coinPackBadgeIcon(label), size: 12, color: Palette.white),
          const SizedBox(width: 3),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Styles.quicksand10Bold.copyWith(color: Palette.white),
            ),
          ),
        ],
      ),
    ),
  );
}

/// The tile picture: the admin-uploaded coin when [imageUrl] is set, else the
/// built-in tier art. The tier art also shows while the upload loads and when
/// it fails, so the tile never shows a broken box.
///
/// The upload is public and versioned, so a plain `Image.network` is used with
/// no auth headers (the bearer token must not go to a CDN host). Decoding is
/// capped to the tile size so big uploads stay small in memory.
class _CoinPicture extends StatelessWidget {
  const _CoinPicture({required this.imageUrl, required this.tier});

  final String? imageUrl;
  final int tier;

  /// Widest a tile gets, in logical pixels (tablet grids included).
  static const _maxTileWidth = 160.0;

  Widget _tierArt() => Image.asset(
    'assets/images/coin_packs/tier_$tier.webp',
    fit: BoxFit.contain,
    excludeFromSemantics: true,
    errorBuilder: (_, _, _) => const Center(
      child: Icon(Icons.monetization_on_rounded, color: Palette.gold, size: 40),
    ),
  );

  @override
  Widget build(BuildContext context) {
    // The coin art is not painted by a skeleton: draw a round bone for it.
    if (inPageSkeleton(context)) {
      return const Center(
        child: AspectRatio(
          aspectRatio: 1,
          child: SkeletonBone(child: ColoredBox(color: Palette.gold)),
        ),
      );
    }
    final url = imageUrl;
    if (url == null) return _tierArt();
    final side = (_maxTileWidth * MediaQuery.devicePixelRatioOf(context))
        .round();
    return Image(
      // Fit inside a square of the tile size: a very tall or wide upload never
      // decodes larger than the tile, and small ones are not scaled up.
      image: ResizeImage(
        NetworkImage(url),
        width: side,
        height: side,
        policy: ResizeImagePolicy.fit,
      ),
      fit: BoxFit.contain,
      excludeFromSemantics: true,
      // No frame yet (still loading): keep the tier art on screen.
      frameBuilder: (_, child, frame, sync) =>
          frame == null && !sync ? _tierArt() : child,
      errorBuilder: (_, _, _) => _tierArt(),
    );
  }
}
