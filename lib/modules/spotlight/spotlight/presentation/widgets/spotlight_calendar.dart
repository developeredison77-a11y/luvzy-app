import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../domain/entities/spotlight_availability.dart';
import '../bloc/spotlight_state.dart';
import '../format/spotlight_formats.dart';

/// One quick plan: how many days, the server's price for it and its
/// package code (as the quote names it).
typedef _Plan = ({int days, int coins, String code});

/// Quick plans (1, 3 and 7 days in a row, as the server prices them). A tap
/// picks the earliest free days for the plan.
class SpotlightPlans extends StatelessWidget {
  const SpotlightPlans({
    required this.state,
    required this.enabled,
    required this.onPick,
    super.key,
  });

  final SpotlightLoaded state;
  final bool enabled;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final settings = state.catalog.settings;
    final pricing = settings.pricing;
    final quote = state.draft.quote;
    final chosenCode = quote is QuoteReady ? quote.quote.packageCode : null;
    final plans =
        <_Plan>[
          (days: 1, coins: pricing.oneDay, code: 'one_day'),
          (days: 3, coins: pricing.threeDay, code: 'three_day'),
          (days: 7, coins: pricing.sevenDay, code: 'seven_day'),
        ].where(
          (plan) =>
              plan.coins > 0 &&
              plan.days >= settings.minimumDays &&
              plan.days <= settings.maximumDays,
        );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final plan in plans) ...[
          if (plan != plans.first) const SizedBox(width: 10),
          Expanded(
            child: _PlanCard(
              plan: plan,
              selected: chosenCode == plan.code,
              available: state.catalog.firstRun(plan.days) != null,
              onTap: enabled ? () => onPick(plan.days) : null,
            ),
          ),
        ],
      ],
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.plan,
    required this.selected,
    required this.available,
    required this.onTap,
  });

  final _Plan plan;
  final bool selected;
  final bool available;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = appText;
    final colors = AppColors.of(context);
    final locale = text.localeName;
    final tap = available ? onTap : null;
    final note = !available
        ? text.spotlightPlanUnavailable
        : plan.days == 1
        ? text.spotlightPlanSingle
        : text.spotlightPlanInARow;
    final radius = BorderRadius.circular(18);
    return Semantics(
      button: true,
      selected: selected,
      enabled: tap != null,
      onTap: tap,
      label:
          '${text.spotlightDurationDays(plan.days)}, '
          '${text.spotlightCoinsAmount(formatCoins(locale, plan.coins))}, '
          '$note',
      excludeSemantics: true,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 180),
        opacity: available ? 1 : .45,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            boxShadow: selected ? Glass.glow(alpha: .45, blur: 16) : null,
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: radius,
            child: InkWell(
              borderRadius: radius,
              onTap: tap,
              child: Ink(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 14,
                ),
                decoration: Glass.decoration(
                  radius: 18,
                  gradient: selected
                      ? LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Palette.purple.withValues(alpha: .55),
                            Palette.pink.withValues(alpha: .35),
                          ],
                        )
                      : Glass.fill,
                  borderColor: selected ? Palette.violet : Glass.border,
                ),
                child: Column(
                  children: [
                    Text(
                      '${plan.days}',
                      style: Styles.quicksand24Bold.copyWith(
                        color: colors.textPrimary,
                        height: 1,
                      ),
                    ),
                    Text(
                      text.spotlightPlanUnit(plan.days),
                      style: Styles.quicksand12.copyWith(
                        color: colors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        text.spotlightCoinsAmount(
                          formatCoins(locale, plan.coins),
                        ),
                        maxLines: 1,
                        style: Styles.quicksand14Bold.copyWith(
                          color: Palette.gold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      note,
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      style: Styles.quicksand11.copyWith(color: colors.textDim),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The booking window as month calendars: free days can be tapped, the
/// member's picks are filled, days another member booked are struck
/// through. A legend explains the three looks.
class SpotlightMonthCalendar extends StatelessWidget {
  const SpotlightMonthCalendar({
    required this.days,
    required this.today,
    required this.selected,
    required this.enabled,
    required this.onToggle,
    required this.onBookedTap,
    super.key,
  });

  /// The server's calendar (from yesterday to past the window).
  final List<SpotlightDay> days;

  /// Today (`YYYY-MM-DD`) in the Spotlight timezone.
  final String today;
  final List<String> selected;

  /// False while a booking is being sent or bookings are off.
  final bool enabled;
  final ValueChanged<String> onToggle;

  /// A reserved day was tapped (shows who booked it; never selects it).
  final ValueChanged<SpotlightDay> onBookedTap;

  @override
  Widget build(BuildContext context) {
    final locale = appText.localeName;
    // Today to the last day of the window; past and out-of-window days are
    // left out.
    final shown = [
      for (final day in days)
        if (day.date.compareTo(today) >= 0 &&
            day.status != SpotlightDayStatus.outsideWindow)
          day,
    ];
    final months = <String, List<SpotlightDay>>{};
    for (final day in shown) {
      months.putIfAbsent(day.date.substring(0, 7), () => []).add(day);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final entry in months.entries) ...[
          if (entry.key != months.keys.first) const SizedBox(height: 16),
          _Month(
            title: DateFormat.yMMMM(
              locale,
            ).format(parseCalendarDate('${entry.key}-01')!),
            days: entry.value,
            today: today,
            selected: selected,
            enabled: enabled,
            onToggle: onToggle,
            onBookedTap: onBookedTap,
          ),
        ],
        const SizedBox(height: 12),
        const _Legend(),
      ],
    );
  }
}

class _Month extends StatelessWidget {
  const _Month({
    required this.title,
    required this.days,
    required this.today,
    required this.selected,
    required this.enabled,
    required this.onToggle,
    required this.onBookedTap,
  });

  final String title;
  final List<SpotlightDay> days;
  final String today;
  final List<String> selected;
  final bool enabled;
  final ValueChanged<String> onToggle;
  final ValueChanged<SpotlightDay> onBookedTap;

  static const _gap = 6.0;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final locale = appText.localeName;
    final first = parseCalendarDate(days.first.date)!;
    // Monday first; blanks before the first shown day of the month.
    final lead = first.weekday - DateTime.monday;
    final cells = <SpotlightDay?>[for (var i = 0; i < lead; i++) null, ...days];
    while (cells.length % 7 != 0) {
      cells.add(null);
    }
    final monday = DateTime.utc(2024, 1, 1);
    final weekdays = [
      for (var i = 0; i < 7; i++)
        DateFormat.E(locale).format(monday.add(Duration(days: i))),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: Styles.quicksand15Bold.copyWith(color: colors.textPrimary),
        ),
        const SizedBox(height: 8),
        ExcludeSemantics(
          child: Row(
            children: [
              for (final name in weekdays)
                Expanded(
                  child: Text(
                    name,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.clip,
                    style: Styles.quicksand11Bold.copyWith(
                      color: colors.textDim,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        for (var row = 0; row < cells.length; row += 7)
          Padding(
            padding: const EdgeInsets.only(bottom: _gap),
            child: Row(
              children: [
                for (var i = row; i < row + 7; i++) ...[
                  if (i != row) const SizedBox(width: _gap),
                  Expanded(
                    child: cells[i] == null
                        ? const SizedBox(height: 44)
                        : _DayCell(
                            day: cells[i]!,
                            isToday: cells[i]!.date == today,
                            chosen: selected.contains(cells[i]!.date),
                            enabled: enabled,
                            onTap: () => onToggle(cells[i]!.date),
                            onBookedTap: () => onBookedTap(cells[i]!),
                          ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.isToday,
    required this.chosen,
    required this.enabled,
    required this.onTap,
    required this.onBookedTap,
  });

  final SpotlightDay day;
  final bool isToday;
  final bool chosen;
  final bool enabled;
  final VoidCallback onTap;
  final VoidCallback onBookedTap;

  @override
  Widget build(BuildContext context) {
    final text = appText;
    final colors = AppColors.of(context);
    final locale = text.localeName;
    final free = day.bookable;
    // Booked by someone else or closed by the team: struck through.
    final taken = !free;
    final tappable = enabled && (free || chosen);
    // A day someone booked opens who booked it; it is never selected.
    final showBooker = !chosen && day.status == SpotlightDayStatus.reserved;
    final VoidCallback? tapAction = tappable
        ? onTap
        : showBooker
        ? onBookedTap
        : null;
    final status = chosen
        ? text.spotlightDaySelected
        : switch (day.status) {
            SpotlightDayStatus.available => text.spotlightDayAvailable,
            SpotlightDayStatus.past => text.spotlightDayPast,
            SpotlightDayStatus.blocked => text.spotlightDayBlocked,
            SpotlightDayStatus.reserved => text.spotlightDayBooked,
            SpotlightDayStatus.outsideWindow ||
            SpotlightDayStatus.other => text.spotlightDayUnavailable,
          };
    final number = parseCalendarDate(day.date)?.day.toString() ?? day.date;
    final radius = BorderRadius.circular(12);
    final BoxDecoration decoration;
    final Color ink;
    if (chosen) {
      decoration = BoxDecoration(
        gradient: Palette.gradient,
        borderRadius: radius,
        boxShadow: Glass.glow(alpha: .4, blur: 10),
      );
      ink = Palette.white;
    } else if (free) {
      decoration = Glass.decoration(
        radius: 12,
        borderColor: isToday ? Palette.violet : Glass.border,
      );
      ink = colors.textPrimary;
    } else {
      decoration = BoxDecoration(
        color: colors.surfaceHigh.withValues(alpha: .35),
        borderRadius: radius,
      );
      ink = colors.textDim;
    }
    return Semantics(
      button: true,
      enabled: tapAction != null,
      selected: chosen,
      onTap: tapAction,
      hint: showBooker ? text.spotlightDayBookedHint : null,
      label:
          '${formatCalendarDay(locale, day.date)}'
          '${isToday ? ', ${text.spotlightToday}' : ''}, $status',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: tapAction,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: 44,
          alignment: Alignment.center,
          padding: const EdgeInsets.all(4),
          decoration: decoration,
          // Shrinks (rather than overflows) at large text sizes.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  number,
                  style: Styles.quicksand14Bold.copyWith(
                    color: ink,
                    decoration: taken ? TextDecoration.lineThrough : null,
                    decorationColor: ink,
                  ),
                ),
                if (isToday)
                  Container(
                    width: 4,
                    height: 4,
                    margin: const EdgeInsets.only(top: 2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: chosen ? Palette.white : Palette.violet,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final text = appText;
    final colors = AppColors.of(context);
    Widget item(Widget swatch, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        swatch,
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            style: Styles.quicksand12.copyWith(color: colors.textMuted),
          ),
        ),
      ],
    );
    Widget swatch(BoxDecoration decoration) =>
        Container(width: 16, height: 16, decoration: decoration);
    return Wrap(
      spacing: 16,
      runSpacing: 6,
      children: [
        item(swatch(Glass.decoration(radius: 5)), text.spotlightLegendFree),
        item(
          swatch(
            BoxDecoration(
              gradient: Palette.gradient,
              borderRadius: BorderRadius.circular(5),
            ),
          ),
          text.spotlightLegendPicked,
        ),
        item(
          Text(
            '12',
            style: Styles.quicksand12Bold.copyWith(
              color: colors.textDim,
              decoration: TextDecoration.lineThrough,
              decorationColor: colors.textDim,
            ),
          ),
          text.spotlightLegendTaken,
        ),
      ],
    );
  }
}
