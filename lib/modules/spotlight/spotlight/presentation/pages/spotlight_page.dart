import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/error_note.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../../../shared/widgets/skeletons.dart';
import '../../../domain/entities/spotlight_availability.dart';
import '../bloc/spotlight_bloc.dart';
import '../bloc/spotlight_event.dart';
import '../bloc/spotlight_state.dart';
import '../format/spotlight_formats.dart';
import '../widgets/spotlight_calendar.dart';
import '../widgets/spotlight_history.dart';
import '../widgets/spotlight_summary.dart';

/// Featured Spotlight: boys pick days, see the server's quote and pay with
/// coins; girls see the bookings the team made for them. Website:
/// `FeaturedSpotlightPage.tsx`.
class SpotlightPage extends StatefulWidget {
  const SpotlightPage({this.now = DateTime.now, super.key});

  /// The device date, used only for the booking labels of members who have
  /// no calendar (the server's calendar gives "today" to everyone else).
  final DateTime Function() now;

  @override
  State<SpotlightPage> createState() => _SpotlightPageState();
}

class _SpotlightPageState extends State<SpotlightPage> {
  /// Which week of the calendar is shown (ephemeral view state).
  int _weekOffset = 0;

  Future<void> _activate(BuildContext context, SpotlightLoaded state) async {
    final quoteStatus = state.draft.quote;
    if (quoteStatus is! QuoteReady) return;
    final l10n = appText;
    final bloc = context.read<SpotlightBloc>();
    final locale = l10n.localeName;
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(l10n.spotlightConfirmTitle),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.spotlightConfirmText(state.draft.dates.length)),
              const SizedBox(height: 8),
              for (final date in state.draft.dates)
                Text(
                  formatCalendarDate(locale, date),
                  style: Styles.quicksand14Bold,
                ),
              const SizedBox(height: 10),
              Text(
                '${l10n.spotlightLineTotal}: '
                '${l10n.spotlightCoinsAmount(formatCoins(locale, quoteStatus.quote.coins))}',
                style: Styles.quicksand16Bold,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(l10n.commonActionCancel),
          ),
          GradientButton(
            compact: true,
            label: l10n.spotlightActivate,
            onPressed: () => Navigator.pop(dialog, true),
          ),
        ],
      ),
    );
    if (yes == true) bloc.add(const SpotlightBookRequested());
  }

  Future<void> _jumpToDate(BuildContext context, SpotlightLoaded state) async {
    final catalog = state.catalog;
    final today = catalog.today;
    final last = catalog.lastDate;
    final first = today == null ? null : parseCalendarDate(today);
    final end = last == null ? null : parseCalendarDate(last);
    if (first == null || end == null) return;
    final bloc = context.read<SpotlightBloc>();
    final picked = await showDatePicker(
      context: context,
      initialDate: first,
      firstDate: first,
      lastDate: end,
    );
    if (picked == null) return;
    final date = isoDate(DateTime.utc(picked.year, picked.month, picked.day));
    final offset = (parseCalendarDate(date)!.difference(first).inDays / 7)
        .floor();
    setState(() => _weekOffset = offset < 0 ? 0 : offset);
    bloc.add(SpotlightDateToggled(date));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: l10n.commonActionBack,
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.home),
        ),
        title: Text(l10n.spotlightTitle),
      ),
      body: SafeArea(
        top: false,
        child: BlocConsumer<SpotlightBloc, SpotlightState>(
          listenWhen: (previous, current) {
            if (current is! SpotlightLoaded) return false;
            final before = previous is SpotlightLoaded
                ? previous.submission
                : const SpotlightSubmission.idle();
            final now = current.submission;
            return (now.booked != null && now.booked != before.booked) ||
                (now.failure != null && now.failure != before.failure);
          },
          listener: (context, state) {
            if (state is! SpotlightLoaded) return;
            final l10n = appText;
            final booked = state.submission.booked;
            final failure = state.submission.failure;
            if (booked != null) {
              AppToast.success(context, booked.message ?? l10n.spotlightBooked);
            } else if (failure != null) {
              AppToast.error(context, l10n.failureMessage(failure));
            }
          },
          builder: (context, state) {
            final bloc = context.read<SpotlightBloc>();
            return PageScroll(
              onRefresh: () {
                final done = Completer<void>();
                bloc.add(SpotlightRefreshRequested(done: done));
                return done.future;
              },
              children: [
                PageHeading(
                  eyebrow: l10n.spotlightEyebrow,
                  title: l10n.spotlightTitle,
                  subtitle:
                      state is SpotlightLoaded &&
                          !state.catalog.settings.canBook
                      ? null
                      : l10n.spotlightTagline,
                ),
                ..._body(context, state),
              ],
            );
          },
        ),
      ),
    );
  }

  List<Widget> _body(BuildContext context, SpotlightState state) {
    final l10n = appText;
    switch (state) {
      case SpotlightInitial() || SpotlightLoading():
        return [
          Semantics(
            liveRegion: true,
            label: l10n.spotlightLoading,
            child: const SkeletonList(count: 3, itemHeight: 130),
          ),
        ];
      case SpotlightFailure(:final failure):
        return [
          ErrorNote(
            title: l10n.spotlightUnavailableTitle,
            message: l10n.failureMessage(failure),
            onRetry: () =>
                context.read<SpotlightBloc>().add(const SpotlightRetried()),
          ),
        ];
      case final SpotlightLoaded loaded:
        return loaded.catalog.settings.canBook
            ? _booking(context, loaded)
            : _viewOnly(context, loaded);
    }
  }

  /// Girls: the team picks the featured girls, so only information and the
  /// bookings made for them.
  List<Widget> _viewOnly(BuildContext context, SpotlightLoaded state) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final today = state.catalog.today ?? isoDate(widget.now());
    return [
      Text(
        l10n.spotlightGirlInfo,
        style: Styles.quicksand14.copyWith(color: colors.textMuted),
      ),
      const SizedBox(height: 12),
      GradientButton(
        label: l10n.spotlightBackHome,
        onPressed: () => context.go(AppRoutes.home),
      ),
      if (state.catalog.bookings.isNotEmpty) ...[
        const SizedBox(height: 20),
        SpotlightHistory(bookings: state.catalog.bookings, today: today),
      ],
    ];
  }

  List<Widget> _booking(BuildContext context, SpotlightLoaded state) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final bloc = context.read<SpotlightBloc>();
    final catalog = state.catalog;
    final settings = catalog.settings;
    final today = catalog.today ?? isoDate(widget.now());
    final last = catalog.lastDate;
    final weekDates = [
      for (var i = 0; i < 7; i++) addDays(today, _weekOffset * 7 + i),
    ];
    final week = [
      for (final date in weekDates)
        catalog.dayOf(date) ??
            SpotlightDay(date: date, status: SpotlightDayStatus.outsideWindow),
    ];
    return [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final benefit in [
            l10n.spotlightBenefitVisibility,
            l10n.spotlightBenefitPlacement,
            l10n.spotlightBenefitDates,
            l10n.spotlightBenefitBadge,
            l10n.spotlightBenefitCoins,
          ])
            Chip(label: Text(benefit)),
        ],
      ),
      const SizedBox(height: 16),
      if (settings.visible) ...[
        Text(
          l10n.spotlightBookEyebrow,
          style: Styles.quicksand11Bold.copyWith(color: Palette.eyebrow),
        ),
        const SizedBox(height: 4),
        Semantics(
          header: true,
          child: Text(
            l10n.spotlightBookTitle,
            style: Styles.quicksand18Bold.copyWith(color: colors.textPrimary),
          ),
        ),
        const SizedBox(height: 10),
        PricingCard(settings: settings),
        const SizedBox(height: 12),
        WeekPicker(
          days: week,
          today: today,
          selected: state.draft.dates,
          enabled: !state.submission.sending && settings.enabled,
          canGoBack: _weekOffset > 0,
          canGoForward: last != null && weekDates.last.compareTo(last) < 0,
          onPrevious: () => setState(
            () => _weekOffset = _weekOffset > 0 ? _weekOffset - 1 : 0,
          ),
          onNext: () => setState(() => _weekOffset++),
          onToggle: (date) => bloc.add(SpotlightDateToggled(date)),
        ),
        if (state.draft.limitReached)
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 4),
            child: Semantics(
              liveRegion: true,
              child: Text(
                l10n.spotlightLimitNote(settings.maximumDays),
                style: Styles.quicksand12.copyWith(color: Palette.gold),
              ),
            ),
          ),
        const SizedBox(height: 6),
        AppOutlineButton(
          label: l10n.spotlightJumpToDate,
          icon: Icons.event_outlined,
          onPressed: state.submission.sending
              ? null
              : () => _jumpToDate(context, state),
        ),
        const SizedBox(height: 6),
        Text(
          l10n.spotlightCalendarHint,
          style: Styles.quicksand12.copyWith(color: colors.textMuted),
        ),
        const SizedBox(height: 16),
        SpotlightSummary(
          state: state,
          onRemove: (date) => bloc.add(SpotlightDateRemoved(date)),
          onClear: () => bloc.add(const SpotlightDatesCleared()),
          onActivate: () => _activate(context, state),
          onGetCoins: () => context.push(AppRoutes.wallet),
        ),
      ] else
        Text(
          l10n.spotlightHidden,
          style: Styles.quicksand13.copyWith(color: colors.textMuted),
        ),
      const SizedBox(height: 20),
      SpotlightHistory(bookings: catalog.bookings, today: today),
    ];
  }
}
