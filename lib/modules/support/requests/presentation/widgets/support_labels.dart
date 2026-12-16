import 'package:flutter/material.dart';

import '../../../../../core/text/formats.dart';
import '../../../../../core/text/text.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/page_skeleton.dart';
import '../../../domain/entities/support_request.dart';

/// Label of a contact-request [topic].
String supportTopicLabel(AppText l10n, SupportTopic topic) => switch (topic) {
  SupportTopic.account => l10n.supportTopicAccount,
  SupportTopic.coins => l10n.supportTopicCoins,
  SupportTopic.earnings => l10n.supportTopicEarnings,
  SupportTopic.hostPlan => l10n.supportTopicHostPlan,
  SupportTopic.safety => l10n.supportTopicSafety,
  SupportTopic.technical => l10n.supportTopicTechnical,
};

IconData supportTopicIcon(SupportTopic topic) => switch (topic) {
  SupportTopic.account => Icons.person_outline_rounded,
  SupportTopic.coins => Icons.toll_outlined,
  SupportTopic.earnings => Icons.bar_chart_rounded,
  SupportTopic.hostPlan => Icons.star_outline_rounded,
  SupportTopic.safety => Icons.shield_outlined,
  SupportTopic.technical => Icons.build_outlined,
};

/// Open = waiting for the team; In progress = the team replied and it is
/// still open; Resolved = closed by the team (as on the website).
(String, Color) supportStatusLabel(
  AppText l10n, {
  required bool resolved,
  bool replied = false,
}) {
  if (resolved) return (l10n.supportStatusResolved, Palette.good);
  if (replied) return (l10n.supportStatusInProgress, Palette.gold);
  return (l10n.supportStatusOpen, Palette.violet);
}

/// Short date and time in the app language, or empty when unknown.
String supportTime(AppText l10n, DateTime? value) =>
    value == null ? '' : mmmdJmFormat(l10n.localeName).format(value.toLocal());

/// A small coloured status pill.
class SupportStatusPill extends StatelessWidget {
  const SupportStatusPill({
    required this.label,
    required this.color,
    super.key,
  });

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => SkeletonBone(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .16),
        borderRadius: BorderRadius.circular(Glass.pillRadius),
        border: Border.all(color: color.withValues(alpha: .45)),
      ),
      child: Text(label, style: Styles.quicksand11Bold.copyWith(color: color)),
    ),
  );
}
