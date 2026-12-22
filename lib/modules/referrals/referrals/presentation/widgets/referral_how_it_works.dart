import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/widgets/error_note.dart';
import '../format/referral_format.dart';

/// One short explanation of the program, from the server's target and reward.
class ReferralHowItWorks extends StatelessWidget {
  const ReferralHowItWorks({
    required this.thresholdMinor,
    required this.rewardCoins,
    super.key,
  });

  final int thresholdMinor;
  final int rewardCoins;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    return StateNote(
      icon: Icons.card_giftcard_rounded,
      title: l10n.referralsHowTitle,
      message: l10n.referralsHowBody(
        referralMoney(thresholdMinor),
        rewardCoins,
      ),
    );
  }
}
