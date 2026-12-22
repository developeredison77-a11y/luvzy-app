import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../format/rupee_format.dart';

/// Legacy earnings still on hold: "₹X pending · available from the date".
/// Figures and dates are the server's; nothing is shown when nothing is
/// pending (fresh earnings are withdrawable at once, so this stays hidden).
class PendingEarningsNote extends StatelessWidget {
  const PendingEarningsNote({
    required this.pending,
    required this.nextReleaseAt,
    required this.color,
    super.key,
  });

  final String? pending;
  final DateTime? nextReleaseAt;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final locale = l10n.localeName;
    final amount = double.tryParse(pending ?? '');
    final hasPending = amount != null && amount > 0;
    if (!hasPending) {
      return const SizedBox.shrink();
    }
    final release = nextReleaseAt;
    final line = release == null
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
          Text(
            line,
            key: const ValueKey('pending-earnings'),
            style: Styles.quicksand12.copyWith(
              color: Palette.gold,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
