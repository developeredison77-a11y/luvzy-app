import 'package:flutter/material.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../bloc/spotlight_state.dart';
import '../format/spotlight_formats.dart';

/// Whether the chosen dates can be booked now, and if not, why (shown under
/// the total in the bottom bar). Nothing here computes a price.
class SpotlightReadiness {
  SpotlightReadiness(this.state);

  final SpotlightLoaded state;

  QuoteStatus get _quoteStatus => state.draft.quote;

  QuoteReady? get _ready {
    final status = _quoteStatus;
    return status is QuoteReady ? status : null;
  }

  bool get short => !(_ready?.quote.affordable ?? true);

  /// The line reports a problem (shown in red).
  bool get problem => short || _quoteStatus is QuoteFailed;

  bool get canActivate {
    final settings = state.catalog.settings;
    return _ready != null &&
        !short &&
        settings.enabled &&
        settings.visible &&
        state.draft.dates.length >= settings.minimumDays &&
        !state.submission.sending;
  }

  /// One short line for the bottom bar.
  String line() {
    final text = appText;
    final locale = text.localeName;
    final settings = state.catalog.settings;
    final dates = state.draft.dates;
    final ready = _ready;
    if (!settings.enabled) return text.spotlightBookingsDisabled;
    if (dates.length < settings.minimumDays) {
      return text.spotlightBarPick(settings.minimumDays);
    }
    final status = _quoteStatus;
    if (status is QuoteFailed) return text.failureMessage(status.failure);
    if (ready == null) return text.spotlightCalculating;
    if (short) return text.spotlightNotEnoughCoins;
    return text.spotlightBarTotal(
      ready.quote.dayCount,
      formatCoins(locale, ready.quote.coins),
    );
  }
}

/// The chosen dates (removable), the server's total, the balance before
/// and after, and any problem. Shown once a day is chosen.
class SpotlightSummary extends StatelessWidget {
  const SpotlightSummary({
    required this.state,
    required this.onRemove,
    required this.onClear,
    required this.onGetCoins,
    super.key,
  });

  final SpotlightLoaded state;
  final ValueChanged<String> onRemove;
  final VoidCallback onClear;
  final VoidCallback onGetCoins;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final locale = l10n.localeName;
    final dates = state.draft.dates;
    final quoteStatus = state.draft.quote;
    final quote = quoteStatus is QuoteReady ? quoteStatus.quote : null;
    final short = quote != null && !quote.affordable;
    final sending = state.submission.sending;
    final bookingFailure = state.submission.failure;
    final settings = state.catalog.settings;
    final balance = state.catalog.balance;

    Widget line(String label, String value, {bool strong = false}) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: (strong ? Styles.quicksand15Bold : Styles.quicksand13)
                  .copyWith(
                    color: strong ? colors.textPrimary : colors.textMuted,
                  ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: (strong ? Styles.quicksand18Bold : Styles.quicksand13Bold)
                  .copyWith(color: strong ? Palette.gold : colors.textPrimary),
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
          // Wraps (Clear all under the title) at large text sizes.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Semantics(
                header: true,
                child: Text(
                  l10n.spotlightSummaryTitle,
                  style: Styles.quicksand17Bold.copyWith(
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
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final date in dates)
                _DateChip(
                  label: formatCalendarDay(locale, date),
                  removeLabel: l10n.spotlightRemoveDate(
                    formatCalendarDate(locale, date),
                  ),
                  onRemove: sending ? null : () => onRemove(date),
                ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(height: 1, color: Glass.hairline),
          const SizedBox(height: 12),
          line(
            l10n.spotlightLineTotal,
            quote == null
                ? '—'
                : l10n.spotlightCoinsAmount(formatCoins(locale, quote.coins)),
            strong: true,
          ),
          if (quote != null && quote.discountCoins > 0)
            line(
              l10n.spotlightLineDiscount,
              l10n.spotlightCoinsAmount(
                formatCoins(locale, quote.discountCoins),
              ),
            ),
          line(
            l10n.spotlightLineBalance,
            balance == null
                ? '—'
                : l10n.spotlightCoinsAmount(formatCoins(locale, balance)),
          ),
          if (quote != null && !short)
            line(
              l10n.spotlightLineRemaining,
              l10n.spotlightCoinsAmount(
                formatCoins(locale, quote.remainingBalance),
              ),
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

/// The bar fixed at the bottom of the booking page: what is chosen and its
/// total, and Activate.
class SpotlightActionBar extends StatelessWidget {
  const SpotlightActionBar({
    required this.state,
    required this.onActivate,
    super.key,
  });

  final SpotlightLoaded state;
  final VoidCallback onActivate;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final readiness = SpotlightReadiness(state);
    final sending = state.submission.sending;
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Glass.barFill,
        border: Border(top: BorderSide(color: Glass.hairline)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          // A column, so the line and the button both fit on narrow phones
          // and at large text sizes.
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                liveRegion: true,
                child: Text(
                  readiness.line(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: Styles.quicksand14Bold.copyWith(
                    color: readiness.problem
                        ? Palette.danger
                        : colors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              GradientButton(
                label: sending
                    ? l10n.spotlightActivating
                    : l10n.spotlightActivate,
                icon: Icons.auto_awesome_rounded,
                busy: sending,
                onPressed: readiness.canActivate ? onActivate : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A chosen date with a remove button; the text shrinks on narrow screens.
class _DateChip extends StatelessWidget {
  const _DateChip({
    required this.label,
    required this.removeLabel,
    required this.onRemove,
  });

  final String label;
  final String removeLabel;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsetsDirectional.only(start: 10),
    decoration: const ShapeDecoration(
      color: Glass.pillFill,
      shape: StadiumBorder(side: BorderSide(color: Glass.border)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          Icons.event_available_rounded,
          size: 16,
          color: Palette.violet,
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Styles.quicksand13Bold.copyWith(
              color: AppColors.of(context).textPrimary,
            ),
          ),
        ),
        IconButton(
          tooltip: removeLabel,
          onPressed: onRemove,
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.close_rounded, size: 16),
        ),
      ],
    ),
  );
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
            color: Palette.danger.withValues(alpha: .08),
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
