import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../domain/entities/spotlight_booking.dart';
import '../format/spotlight_formats.dart';

/// The member's Spotlight bookings with their state.
class SpotlightHistory extends StatelessWidget {
  const SpotlightHistory({
    required this.bookings,
    required this.today,
    super.key,
  });

  final List<SpotlightBooking> bookings;

  /// Today (`YYYY-MM-DD`) in the Spotlight timezone.
  final String today;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.spotlightHistoryEyebrow,
          style: Styles.quicksand11Bold.copyWith(color: Palette.eyebrow),
        ),
        const SizedBox(height: 4),
        Semantics(
          header: true,
          child: Text(
            l10n.spotlightHistoryTitle,
            style: Styles.quicksand18Bold.copyWith(color: colors.textPrimary),
          ),
        ),
        const SizedBox(height: 10),
        if (bookings.isEmpty)
          Text(
            l10n.spotlightHistoryEmpty,
            style: Styles.quicksand13.copyWith(color: colors.textMuted),
          ),
        for (final booking in bookings)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _BookingTile(booking: booking, today: today),
          ),
      ],
    );
  }
}

class _BookingTile extends StatelessWidget {
  const _BookingTile({required this.booking, required this.today});

  final SpotlightBooking booking;
  final String today;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final locale = l10n.localeName;
    final (state, color) = _state(l10n);
    final charge = switch (booking.paymentStatus) {
      SpotlightPaymentStatus.complimentary => l10n.spotlightHistoryFree,
      SpotlightPaymentStatus.paid => l10n.spotlightHistoryCharge(
        formatCoins(locale, booking.coinsCharged),
        l10n.spotlightPaymentPaid,
      ),
      SpotlightPaymentStatus.refunded => l10n.spotlightHistoryCharge(
        formatCoins(locale, booking.coinsCharged),
        l10n.spotlightPaymentRefunded,
      ),
      SpotlightPaymentStatus.other => l10n.spotlightCoinsAmount(
        formatCoins(locale, booking.coinsCharged),
      ),
    };
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  booking.reference,
                  style: Styles.quicksand14Bold.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  state,
                  textAlign: TextAlign.end,
                  style: Styles.quicksand12Bold.copyWith(color: color),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            booking.dates
                .map((date) => formatCalendarDate(locale, date))
                .join(', '),
            style: Styles.quicksand12.copyWith(color: colors.textMuted),
          ),
          Text(
            charge,
            style: Styles.quicksand12.copyWith(color: colors.textMuted),
          ),
        ],
      ),
    );
  }

  (String, Color) _state(AppText l10n) {
    if (booking.status == SpotlightBookingStatus.cancelled) {
      return (l10n.spotlightStateCancelled, Palette.danger);
    }
    if (booking.dates.contains(today)) {
      return (l10n.spotlightStateActive, Palette.good);
    }
    if (booking.dates.any((date) => date.compareTo(today) > 0)) {
      return (l10n.spotlightStateScheduled, Palette.gold);
    }
    return (l10n.spotlightStateCompleted, Palette.violet);
  }
}
