import 'package:flutter/material.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../bloc/spotlight_state.dart';
import '../format/spotlight_formats.dart';

/// The chosen dates, the server's quote exactly as received, and the
/// Activate button. Nothing here computes a price or a balance.
class SpotlightSummary extends StatelessWidget {
  const SpotlightSummary({
    required this.state,
    required this.onRemove,
    required this.onClear,
    required this.onActivate,
    required this.onGetCoins,
    super.key,
  });

  final SpotlightLoaded state;
  final ValueChanged<String> onRemove;
  final VoidCallback onClear;
  final VoidCallback onActivate;
  final VoidCallback onGetCoins;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final locale = l10n.localeName;
    final settings = state.catalog.settings;
    final dates = state.draft.dates;
    final quoteStatus = state.draft.quote;
    final quote = quoteStatus is QuoteReady ? quoteStatus.quote : null;
    final short = quote != null && !quote.affordable;
    final sending = state.submission.sending;
    final bookingFailure = state.submission.failure;
    final enabled = settings.enabled && settings.visible;
    final ready =
        quote != null &&
        quote.affordable &&
        enabled &&
        dates.length >= settings.minimumDays &&
        !sending;
    final reason = dates.length < settings.minimumDays
        ? l10n.spotlightSelectAtLeast(settings.minimumDays)
        : quote == null
        ? (quoteStatus is QuoteFailed ? null : l10n.spotlightCalculating)
        : short
        ? l10n.spotlightNotEnoughCoins
        : null;

    Widget line(String label, String value, {bool strong = false}) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: Styles.quicksand13.copyWith(color: colors.textMuted),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: (strong ? Styles.quicksand16Bold : Styles.quicksand13Bold)
                  .copyWith(color: colors.textPrimary),
            ),
          ),
        ],
      ),
    );

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.spotlightSummaryEyebrow,
            style: Styles.quicksand11Bold.copyWith(color: Palette.eyebrow),
          ),
          const SizedBox(height: 4),
          Semantics(
            header: true,
            child: Text(
              l10n.spotlightSummaryTitle,
              style: Styles.quicksand18Bold.copyWith(color: colors.textPrimary),
            ),
          ),
          const SizedBox(height: 10),
          if (dates.isEmpty)
            Text(
              l10n.spotlightSummaryEmpty,
              style: Styles.quicksand13.copyWith(color: colors.textMuted),
            )
          else ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.spotlightDatesSelected(dates.length),
                    style: Styles.quicksand13Bold.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: sending ? null : onClear,
                  child: Text(l10n.spotlightClearAll),
                ),
              ],
            ),
            for (final date in dates)
              Row(
                children: [
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 16,
                    color: Palette.violet,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      formatCalendarDate(locale, date),
                      style: Styles.quicksand13.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.spotlightRemoveDate(
                      formatCalendarDate(locale, date),
                    ),
                    onPressed: sending ? null : () => onRemove(date),
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
                ],
              ),
          ],
          const SizedBox(height: 8),
          line(
            l10n.spotlightLineDuration,
            l10n.spotlightDurationDays(quote?.dayCount ?? dates.length),
          ),
          line(
            l10n.spotlightLinePackage,
            quote == null ? '—' : _packageLabel(l10n, quote.packageCode),
          ),
          line(
            l10n.spotlightLineDailyRate,
            quote == null
                ? '—'
                : l10n.spotlightRatePerDay(
                    formatCoins(locale, quote.dailyRate),
                  ),
          ),
          if (quote != null && quote.discountCoins > 0)
            line(
              l10n.spotlightLineDiscount,
              l10n.spotlightDiscountAmount(
                formatCoins(locale, quote.discountCoins),
              ),
            ),
          line(
            l10n.spotlightLineBalance,
            state.catalog.balance == null
                ? '—'
                : formatCoins(locale, state.catalog.balance ?? 0),
          ),
          line(
            l10n.spotlightLineTotal,
            quote == null
                ? '—'
                : l10n.spotlightCoinsAmount(formatCoins(locale, quote.coins)),
            strong: true,
          ),
          line(
            l10n.spotlightLineRemaining,
            quote != null && !short
                ? formatCoins(locale, quote.remainingBalance)
                : '—',
          ),
          if (quoteStatus is QuoteFailed)
            _Alert(message: l10n.failureMessage(quoteStatus.failure)),
          if (short)
            _Insufficient(
              title: l10n.spotlightInsufficientTitle,
              detail: l10n.spotlightInsufficientDetail(
                formatCoins(locale, quote.coins),
                formatCoins(locale, quote.balance),
                formatCoins(locale, quote.missingCoins),
              ),
              coinTopUp: state.catalog.coinTopUp,
              onGetCoins: onGetCoins,
            )
          else if (bookingFailure != null && bookingFailure.statusCode == 402)
            _Insufficient(
              title: l10n.spotlightInsufficientTitle,
              detail: _serverDetail(l10n, bookingFailure),
              coinTopUp: state.catalog.coinTopUp,
              onGetCoins: onGetCoins,
            )
          else if (bookingFailure != null)
            _Alert(message: l10n.failureMessage(bookingFailure)),
          if (!settings.enabled)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                l10n.spotlightBookingsDisabled,
                style: Styles.quicksand12.copyWith(color: Palette.danger),
              ),
            ),
          const SizedBox(height: 12),
          GradientButton(
            label: sending ? l10n.spotlightActivating : l10n.spotlightActivate,
            icon: Icons.auto_awesome_rounded,
            busy: sending,
            onPressed: ready ? onActivate : null,
          ),
          if (reason != null && settings.enabled)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                reason,
                textAlign: TextAlign.center,
                style: Styles.quicksand12.copyWith(color: colors.textMuted),
              ),
            ),
          if (settings.cancellationPolicy.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                settings.cancellationPolicy,
                style: Styles.quicksand11.copyWith(color: colors.textDim),
              ),
            ),
        ],
      ),
    );
  }

  static String _packageLabel(AppText l10n, String code) => switch (code) {
    'one_day' => l10n.spotlightPackageOneDay,
    'three_day' => l10n.spotlightPackageThreeDays,
    'seven_day' => l10n.spotlightPackageSevenDays,
    _ => l10n.spotlightPackageCustom,
  };

  /// What a refused booking says about the coins, from the server's own
  /// numbers when it sent them; otherwise its message.
  static String _serverDetail(AppText l10n, Failure failure) {
    final required = failure.requiredCoins;
    final balance = failure.balance;
    if (required != null && balance != null) {
      return l10n.spotlightInsufficientRequired(
        formatCoins(l10n.localeName, required),
        formatCoins(l10n.localeName, balance),
      );
    }
    return l10n.failureMessage(failure);
  }
}

class _Alert extends StatelessWidget {
  const _Alert({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Semantics(
      liveRegion: true,
      child: Text(
        message,
        style: Styles.quicksand12.copyWith(color: Palette.danger),
      ),
    ),
  );
}

class _Insufficient extends StatelessWidget {
  const _Insufficient({
    required this.title,
    required this.detail,
    required this.coinTopUp,
    required this.onGetCoins,
  });

  final String title;
  final String detail;
  final bool coinTopUp;
  final VoidCallback onGetCoins;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Semantics(
        liveRegion: true,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Palette.danger.withValues(alpha: .5)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: Styles.quicksand13Bold.copyWith(color: Palette.danger),
              ),
              const SizedBox(height: 4),
              Text(
                detail,
                style: Styles.quicksand12.copyWith(color: colors.textMuted),
              ),
              const SizedBox(height: 6),
              if (coinTopUp)
                AppOutlineButton(
                  label: l10n.spotlightGetCoins,
                  icon: Icons.add_card_rounded,
                  onPressed: onGetCoins,
                )
              else
                Text(
                  l10n.spotlightTopUpUnavailable,
                  style: Styles.quicksand12.copyWith(color: colors.textMuted),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
