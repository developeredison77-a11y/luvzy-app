import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../domain/entities/spotlight_availability.dart';
import '../../../domain/entities/spotlight_settings.dart';
import '../format/spotlight_formats.dart';

/// The Spotlight prices, as the server's settings list them.
class PricingCard extends StatelessWidget {
  const PricingCard({required this.settings, super.key});

  final SpotlightSettings settings;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final locale = l10n.localeName;
    final pricing = settings.pricing;
    Widget line(String label, String value) => Padding(
      padding: const EdgeInsets.only(bottom: 4),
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
              style: Styles.quicksand13Bold.copyWith(color: colors.textPrimary),
            ),
          ),
        ],
      ),
    );
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.spotlightPricingTitle,
              style: Styles.quicksand14Bold.copyWith(color: colors.textPrimary),
            ),
          ),
          const SizedBox(height: 8),
          line(
            l10n.spotlightPackageOneDay,
            l10n.spotlightCoinsAmount(formatCoins(locale, pricing.oneDay)),
          ),
          line(
            l10n.spotlightPackageThreeDays,
            l10n.spotlightCoinsAmount(formatCoins(locale, pricing.threeDay)),
          ),
          line(
            l10n.spotlightPackageSevenDays,
            l10n.spotlightCoinsAmount(formatCoins(locale, pricing.sevenDay)),
          ),
          line(
            l10n.spotlightPackageCustom,
            l10n.spotlightRatePerDay(formatCoins(locale, pricing.customPerDay)),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.spotlightBookRange(settings.minimumDays, settings.maximumDays),
            style: Styles.quicksand12.copyWith(color: colors.textMuted),
          ),
        ],
      ),
    );
  }
}

/// A week of days to pick from: one tappable row per day (large targets,
/// room for long translations).
class WeekPicker extends StatelessWidget {
  const WeekPicker({
    required this.days,
    required this.today,
    required this.selected,
    required this.canGoBack,
    required this.canGoForward,
    required this.onPrevious,
    required this.onNext,
    required this.onToggle,
    this.enabled = true,
    super.key,
  });

  /// The seven dates (`YYYY-MM-DD`) of the shown week with their status.
  final List<SpotlightDay> days;
  final String? today;
  final List<String> selected;
  final bool canGoBack;
  final bool canGoForward;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final ValueChanged<String> onToggle;

  /// False while a booking is being sent.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final locale = l10n.localeName;
    final label = days.isEmpty
        ? ''
        : '${formatDayMonth(locale, days.first.date)} – '
              '${formatCalendarDate(locale, days.last.date)}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: l10n.spotlightPreviousWeek,
              onPressed: canGoBack ? onPrevious : null,
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: Styles.quicksand13Bold.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: l10n.spotlightNextWeek,
              onPressed: canGoForward ? onNext : null,
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ],
        ),
        for (final day in days)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: _DayRow(
              day: day,
              isToday: day.date == today,
              chosen: selected.contains(day.date),
              enabled: enabled,
              onTap: () => onToggle(day.date),
            ),
          ),
      ],
    );
  }
}

class _DayRow extends StatelessWidget {
  const _DayRow({
    required this.day,
    required this.isToday,
    required this.chosen,
    required this.enabled,
    required this.onTap,
  });

  final SpotlightDay day;
  final bool isToday;
  final bool chosen;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final locale = l10n.localeName;
    final tappable = enabled && (day.bookable || chosen);
    final status = chosen
        ? l10n.spotlightDaySelected
        : switch (day.status) {
            SpotlightDayStatus.available => l10n.spotlightDayAvailable,
            SpotlightDayStatus.past => l10n.spotlightDayPast,
            SpotlightDayStatus.blocked => l10n.spotlightDayBlocked,
            SpotlightDayStatus.reserved => l10n.spotlightDayBooked,
            SpotlightDayStatus.outsideWindow ||
            SpotlightDayStatus.other => l10n.spotlightDayUnavailable,
          };
    final date = formatCalendarDay(locale, day.date);
    return Semantics(
      button: true,
      enabled: tappable,
      selected: chosen,
      label: '$date, $status',
      child: ExcludeSemantics(
        child: Material(
          color: chosen
              ? Palette.purple.withValues(alpha: .35)
              : colors.surface,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: tappable ? onTap : null,
            child: Container(
              constraints: const BoxConstraints(minHeight: 52),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: chosen ? Palette.violet : colors.divider,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          date,
                          style: Styles.quicksand14Bold.copyWith(
                            color: tappable
                                ? colors.textPrimary
                                : colors.textDim,
                          ),
                        ),
                        if (isToday)
                          Text(
                            l10n.spotlightToday,
                            style: Styles.quicksand11Bold.copyWith(
                              color: Palette.eyebrow,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (chosen)
                    const Padding(
                      padding: EdgeInsetsDirectional.only(end: 4),
                      child: Icon(
                        Icons.check_circle,
                        size: 18,
                        color: Palette.good,
                      ),
                    ),
                  Flexible(
                    child: Text(
                      status,
                      textAlign: TextAlign.end,
                      style: Styles.quicksand12.copyWith(
                        color: tappable ? colors.textMuted : colors.textDim,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
