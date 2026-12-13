import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../format/rupee_format.dart';

/// Earnings still on hold: "₹X pending · available from the date" and how long
/// new earnings are held. Figures and dates are the server's; nothing is
/// shown when nothing is pending and no hold period is known.
class PendingEarningsNote extends StatelessWidget {
  const PendingEarningsNote({
    required this.pending,
    required this.nextReleaseAt,
    required this.holdDays,
    required this.color,
    super.key,
  });

  final String? pending;
  final DateTime? nextReleaseAt;
  final int? holdDays;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final locale = l10n.localeName;
    final amount = double.tryParse(pending ?? '');
    final hasPending = amount != null && amount > 0;
    final days = holdDays;
    if (!hasPending && (days == null || days <= 0)) {
      return const SizedBox.shrink();
    }
    final release = nextReleaseAt;
    final line = !hasPending
        ? null
        : release == null
        ? l10n.earningsPendingLine(formatRupees(locale, pending))
        : l10n.earningsPendingAvailableFrom(
            formatRupees(locale, pending),
            formatDay(locale, release),
          );
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (line != null)
            Text(
              line,
              key: const ValueKey('pending-earnings'),
              style: Styles.quicksand12.copyWith(
                color: Palette.gold,
                fontWeight: FontWeight.w700,
              ),
            ),
          if (days != null && days > 0)
            Text(
              l10n.earningsHoldNote(days),
              key: const ValueKey('earnings-hold-note'),
              style: Styles.quicksand11.copyWith(color: color),
            ),
        ],
      ),
    );
  }
}
