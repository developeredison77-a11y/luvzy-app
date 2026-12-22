import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../domain/entities/referral_summary.dart';
import 'referral_qr.dart';

/// The member's code with copy actions, and the QR of the invite link.
class ReferralCodeCard extends StatelessWidget {
  const ReferralCodeCard({required this.summary, super.key});

  final ReferralSummary summary;

  Future<void> _copy(BuildContext context, String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) AppToast.success(context, appText.referralsCopied);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.referralsYourCode,
            style: Styles.quicksand12.copyWith(color: colors.textMuted),
          ),
          const SizedBox(height: 6),
          Semantics(
            container: true,
            label: '${l10n.referralsYourCode}: ${summary.code}',
            excludeSemantics: true,
            child: Text(
              summary.code,
              key: const ValueKey('referral-code'),
              textAlign: TextAlign.center,
              style: Styles.quicksand32Bold.copyWith(
                color: colors.textPrimary,
                letterSpacing: 4,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: GradientButton(
                  label: l10n.referralsCopyCode,
                  onPressed: () => _copy(context, summary.code),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AppOutlineButton(
                  label: l10n.referralsCopyLink,
                  icon: Icons.link_rounded,
                  onPressed: () => _copy(context, summary.shareUrl),
                ),
              ),
            ],
          ),
          if (summary.qr.isValid) ...[
            const SizedBox(height: 18),
            Center(child: ReferralQrCode(qr: summary.qr)),
            const SizedBox(height: 8),
            Text(
              l10n.referralsQrHint,
              textAlign: TextAlign.center,
              style: Styles.quicksand11.copyWith(color: colors.textMuted),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            l10n.referralsTotals(
              summary.invited,
              summary.qualified,
              summary.coinsEarned,
            ),
            key: const ValueKey('referral-totals'),
            textAlign: TextAlign.center,
            style: Styles.quicksand12.copyWith(color: colors.textMuted),
          ),
        ],
      ),
    );
  }
}
