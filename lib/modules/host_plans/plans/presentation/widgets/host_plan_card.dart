import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../domain/entities/host_plan.dart';
import '../format/plan_formats.dart';

/// One plan: what members pay in coins and what the host earns on it. The
/// numbers are the server's.
class HostPlanCard extends StatelessWidget {
  const HostPlanCard({
    required this.plan,
    required this.isCurrent,
    required this.onChoose,
    this.switchOn,
    super.key,
  });

  final HostPlan plan;
  final bool isCurrent;

  /// Null while a switch is running or her plan is not known yet.
  final VoidCallback? onChoose;

  /// When she can switch to this plan, while her change wait runs.
  final DateTime? switchOn;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final locale = l10n.localeName;
    final earnings = plan.earnings;
    final badge = isCurrent
        ? l10n.hostPlansYourPlan
        : plan.isDefault
        ? l10n.hostPlansBadgeDefault
        : l10n.hostPlansBadgePlan;
    final description = plan.description;
    return Semantics(
      container: true,
      label: isCurrent
          ? l10n.hostPlansCardAriaCurrent(plan.name)
          : l10n.hostPlansCardAria(plan.name),
      child: AppCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    badge,
                    style: Styles.quicksand11Bold.copyWith(
                      color: isCurrent ? Palette.good : Palette.eyebrow,
                    ),
                  ),
                ),
                if (isCurrent)
                  const Icon(Icons.check_circle, color: Palette.good, size: 20),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.workspace_premium, color: Palette.gold),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    plan.name,
                    style: Styles.quicksand20Bold.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            if (description != null) ...[
              const SizedBox(height: 4),
              Text(
                description,
                style: Styles.quicksand13.copyWith(color: colors.textMuted),
              ),
            ],
            const SizedBox(height: 12),
            _Rate(
              icon: Icons.chat_bubble_outline,
              label: l10n.hostPlansRateChat,
              value: l10n.hostPlansRateChatValue(
                formatCount(locale, plan.chatCoinsPerPackage),
                formatCount(locale, plan.chatMessageLimit),
              ),
              earn: earnings == null
                  ? null
                  : l10n.hostPlansRateYouEarn(
                      formatPaise(locale, earnings.chatPackage),
                    ),
            ),
            _Rate(
              icon: Icons.call_outlined,
              label: l10n.hostPlansRateAudio,
              value: l10n.hostPlansRateCoinsPerMin(
                formatCount(locale, plan.audioCoinsPerMinute),
              ),
              earn: earnings == null
                  ? null
                  : l10n.hostPlansRateYouEarnPerMin(
                      formatPaise(locale, earnings.audioMinute),
                    ),
            ),
            _Rate(
              icon: Icons.videocam_outlined,
              label: l10n.hostPlansRateVideo,
              value: l10n.hostPlansRateCoinsPerMin(
                formatCount(locale, plan.videoCoinsPerMinute),
              ),
              earn: earnings == null
                  ? null
                  : l10n.hostPlansRateYouEarnPerMin(
                      formatPaise(locale, earnings.videoMinute),
                    ),
            ),
            const SizedBox(height: 12),
            if (isCurrent)
              AppOutlineButton(
                label: l10n.hostPlansCurrentPlan,
                onPressed: null,
              )
            else if (!plan.eligible)
              AppOutlineButton(
                label: 'Locked',
                icon: Icons.lock_outline_rounded,
                onPressed: null,
              )
            else
              GradientButton(
                label: l10n.hostPlansChoose(plan.name),
                icon: Icons.arrow_forward_rounded,
                onPressed: onChoose,
              ),
            if (!isCurrent && !plan.eligible)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Unlocks after ${formatRupeesThreshold(locale, plan.minimumLifetimeWithdrawalMinor)} withdrawn',
                  style: Styles.quicksand12.copyWith(color: colors.textMuted),
                ),
              ),
            if (!isCurrent && plan.eligible && switchOn != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  l10n.hostPlansSwitchOn(formatPlanDate(locale, switchOn!)),
                  style: Styles.quicksand12.copyWith(color: colors.textMuted),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Rate extends StatelessWidget {
  const _Rate({
    required this.icon,
    required this.label,
    required this.value,
    required this.earn,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? earn;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: Palette.violet),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: Styles.quicksand12.copyWith(color: colors.textMuted),
                ),
                Text(
                  value,
                  style: Styles.quicksand14SemiBold.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
                if (earn != null)
                  Text(
                    earn!,
                    style: Styles.quicksand12.copyWith(color: Palette.good),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
