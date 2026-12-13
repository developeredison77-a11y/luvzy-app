import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../../../shared/widgets/error_note.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../domain/entities/chat_conversation.dart';

/// The low-message warning, and the purchase prompt once the allowance is
/// used up. Prices and the balance are the server's.
class AllowanceBanner extends StatelessWidget {
  const AllowanceBanner({
    required this.conversation,
    required this.buying,
    required this.shortfall,
    required this.onBuy,
    required this.onTopUp,
    super.key,
  });

  final ChatConversation conversation;
  final bool buying;

  /// The last purchase failed because the balance is too low.
  final bool shortfall;
  final VoidCallback onBuy;
  final VoidCallback onTopUp;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final allowance = conversation.messaging;
    final name = conversation.participant.name;
    final charge = allowance.nextChargeCoins;
    if (allowance.startBlocked ||
        (allowance.chargePaused && allowance.extension == null)) {
      // Coins cannot help while spending is paused: say so, no top-up button.
      return StateNote(
        icon: Icons.pause_circle_outline_rounded,
        title: l10n.chatBannerPausedTitle,
        message: l10n.chatBannerPausedMessage,
        color: Palette.gold,
      );
    }
    if (allowance.needsRecharge &&
        charge != null &&
        allowance.extension == null) {
      // The pack is charged when its last message is sent; the balance does
      // not cover it, so only that message is blocked until coins are added.
      final left = allowance.messagesUntilCharge ?? 0;
      return AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.monetization_on_outlined, color: Palette.gold),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.chatBannerRechargeTitle,
                    style: Styles.quicksand15Bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              left > 0
                  ? l10n.chatBannerRechargeMessage(
                      left,
                      charge,
                      allowance.walletBalance,
                      name,
                    )
                  : l10n.chatBannerRechargeNowMessage(
                      charge,
                      allowance.walletBalance,
                      name,
                    ),
              style: Styles.quicksand12.copyWith(color: colors.textMuted),
            ),
            const SizedBox(height: 10),
            GradientButton(
              compact: true,
              label: l10n.chatBannerAddCoins,
              icon: Icons.monetization_on_outlined,
              onPressed: onTopUp,
            ),
          ],
        ),
      );
    }
    if (!allowance.limitReached) {
      return StateNote(
        icon: Icons.chat_bubble_outline_rounded,
        title: l10n.chatBannerLowTitle,
        message: l10n.chatBannerLowMessage(allowance.remaining ?? 0, name),
        color: Palette.gold,
      );
    }
    final offer = allowance.extension;
    if (offer == null) {
      return StateNote(
        icon: Icons.lock_outline_rounded,
        title: l10n.chatBannerLimitTitle,
        message: l10n.chatBannerLimitMessage(name),
        color: Palette.gold,
      );
    }
    final short = shortfall || !offer.affordable;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.chat_bubble_outline_rounded,
                color: Palette.gold,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  short ? l10n.chatThreadLimitReached : l10n.chatBannerContinue,
                  style: Styles.quicksand15Bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            short
                ? l10n.chatBannerShortMessage(
                    offer.walletBalance,
                    offer.coins,
                    offer.messages,
                    name,
                  )
                : l10n.chatBannerOfferMessage(
                    offer.walletBalance,
                    offer.coins,
                    offer.messages,
                    name,
                  ),
            style: Styles.quicksand12.copyWith(color: colors.textMuted),
          ),
          const SizedBox(height: 10),
          if (short)
            GradientButton(
              compact: true,
              label: l10n.chatBannerAddCoins,
              icon: Icons.monetization_on_outlined,
              onPressed: onTopUp,
            )
          else
            GradientButton(
              compact: true,
              label: buying
                  ? l10n.chatBannerBuying
                  : l10n.chatBannerGetMessages(offer.messages),
              icon: Icons.add_comment_outlined,
              busy: buying,
              onPressed: buying ? null : onBuy,
            ),
        ],
      ),
    );
  }
}
