import 'package:flutter/material.dart';

import '../../../../../../core/text/text.dart';
import '../../../../../../shared/style/text_styles.dart';
import '../../../../../wallet/domain/entities/coin_package.dart';
import '../../../../../wallet/domain/entities/play_checkout.dart';
import '../../../../../wallet/wallet/presentation/format/coin_formats.dart';
import 'boy_home_parts.dart';
import 'boy_home_tokens.dart';

/// The boy's Home promo: coin packs in a row he swipes by hand (coins, the
/// server's price and the pack's badge), with a "View all packs" link. Static:
/// no auto-scroll, timer or animation. A pack buys it ([onBuy]); the link
/// opens the wallet.
/// The packs are the server's; nothing is computed here.
class BoyHomeCoinPacksCard extends StatelessWidget {
  const BoyHomeCoinPacksCard({
    required this.packs,
    required this.onOpenWallet,
    required this.onBuy,
    this.busyId,
    this.play,
    super.key,
  });

  final List<CoinPackage> packs;

  /// Opens the wallet ("View all packs"); null while a purchase runs.
  final VoidCallback? onOpenWallet;

  /// Buys the tapped pack; null while a purchase runs (no pack responds).
  final ValueChanged<CoinPackage>? onBuy;

  /// The pack being bought, shown with a spinner.
  final int? busyId;

  /// Set when Google Play sells the packs: its prices replace the server's.
  final PlayCheckout? play;

  static const _cardWidth = 150.0;
  static const _rowHeight = 90.0;
  static const _inset = EdgeInsetsDirectional.symmetric(
    horizontal: BoyHomeTokens.gapM,
  );

  @override
  Widget build(BuildContext context) {
    final text = appText;
    // Large text makes the cards taller, never clipped.
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    // The row runs edge to edge inside the card so the next pack peeks in,
    // which shows the row can be swiped.
    return Container(
      padding: const EdgeInsets.fromLTRB(0, 14, 0, 6),
      decoration: BoyHomeTokens.cardDecoration(glow: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: _inset,
            child: Row(
              children: [
                const Icon(
                  Icons.toll_rounded,
                  size: 20,
                  color: BoyHomeTokens.coin,
                ),
                const SizedBox(width: 8),
                Expanded(child: BoyTitle(text.homePromoPacksTitle, size: 18)),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: _rowHeight * (scale < 1 ? 1 : scale),
            child: ListView.separated(
              key: const ValueKey('home-promo-packs-list'),
              scrollDirection: Axis.horizontal,
              padding: _inset,
              itemCount: packs.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) => _PackTile(
                pack: packs[index],
                playPrice: play?.priceOf(packs[index]),
                onPlay: play != null,
                busy: packs[index].id == busyId,
                onTap: onBuy == null ? null : () => onBuy!(packs[index]),
              ),
            ),
          ),
          Padding(
            padding: _inset,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: BoyLink(
                label: text.homePromoPacksViewAll,
                onPressed: onOpenWallet,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PackTile extends StatelessWidget {
  const _PackTile({
    required this.pack,
    required this.busy,
    required this.onTap,
    this.playPrice,
    this.onPlay = false,
  });

  final CoinPackage pack;
  final bool busy;
  final VoidCallback? onTap;
  final String? playPrice;

  /// Google Play sells the pack: never show the server's price.
  final bool onPlay;

  @override
  Widget build(BuildContext context) {
    final text = appText;
    final badge = pack.label?.trim();
    final coins = formatCoins(text.localeName, pack.totalCoins);
    final noPlayPrice = onPlay && playPrice == null;
    return SizedBox(
      width: BoyHomeCoinPacksCard._cardWidth,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: ValueKey('home-promo-pack-${pack.id}'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(BoyHomeTokens.radiusSmall),
          child: Ink(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(BoyHomeTokens.radiusSmall),
              border: Border.all(color: BoyHomeTokens.border),
            ),
            child: busy
                ? const Center(
                    child: SizedBox.square(
                      dimension: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.4),
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (badge != null && badge.isNotEmpty) ...[
                        Text(
                          badge,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Styles.quicksand12Medium.copyWith(
                            color: BoyHomeTokens.coin,
                          ),
                        ),
                        const SizedBox(height: 4),
                      ],
                      Text(
                        text.homePromoPackLine(
                          coins,
                          playPrice ??
                              (onPlay
                                  ? text.walletPlayPricePlaceholder
                                  : formatMoneyMinor(
                                      text.localeName,
                                      pack.priceMinor,
                                      pack.currency,
                                    )),
                        ),
                        semanticsLabel: noPlayPrice
                            ? text.homePromoPackLine(
                                coins,
                                text.walletPlayPriceUnknown,
                              )
                            : null,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Styles.quicksand14SemiBold.copyWith(
                          color: BoyHomeTokens.text,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
