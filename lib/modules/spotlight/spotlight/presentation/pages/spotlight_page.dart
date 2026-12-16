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
import '../../../../../shared/widgets/page_failure.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../../../shared/widgets/page_skeleton.dart';
import '../bloc/spotlight_bloc.dart';
import '../bloc/spotlight_event.dart';
import '../bloc/spotlight_state.dart';
import '../../../../auth/gate/presentation/bloc/viewer_role.dart';
import '../format/spotlight_formats.dart';
import '../widgets/spotlight_booker_dialog.dart';
import '../widgets/spotlight_calendar.dart';
import '../widgets/spotlight_history.dart';
import '../widgets/spotlight_intro.dart';
import '../widgets/spotlight_placeholders.dart';
import '../widgets/spotlight_summary.dart';

/// Featured Spotlight. Boys: what it is and how it works, quick plans, a
/// month calendar, the server's quote and Activate (fixed at the bottom).
/// Girls: the team picks the featured girl, with tips and their bookings.
/// Website: `FeaturedSpotlightPage.tsx`.
class SpotlightPage extends StatelessWidget {
  const SpotlightPage({this.now = DateTime.now, super.key});

  /// The device date, used only for the booking labels of members who have
  /// no calendar (the server's calendar gives "today" to everyone else).
  final DateTime Function() now;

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
                  formatCalendarDay(locale, date),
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

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    return BlocConsumer<SpotlightBloc, SpotlightState>(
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
        final loading = state is SpotlightInitial || state is SpotlightLoading;
        final girl = isGirlMember(context);
        // While loading, the page is the booking page of a boy (the bottom bar
        // included) or the information page of a girl.
        final SpotlightLoaded? shown = loading
            ? SpotlightPlaceholders.loaded(now(), girl: girl)
            : state is SpotlightLoaded
            ? state
            : null;
        final booking =
            shown != null &&
            shown.catalog.settings.canBook &&
            shown.catalog.settings.visible;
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
          bottomNavigationBar: booking
              ? loading
                    ? PageSkeleton(
                        // Silent: the body announces Loading once.
                        label: '',
                        child: SpotlightActionBar(
                          state: shown,
                          onActivate: () {},
                        ),
                      )
                    : SpotlightActionBar(
                        state: shown,
                        onActivate: () => _activate(context, shown),
                      )
              : null,
          body: SafeArea(
            top: false,
            bottom: !booking,
            child: PageScroll(
              onRefresh: () {
                final done = Completer<void>();
                bloc.add(SpotlightRefreshRequested(done: done));
                return done.future;
              },
              children: _body(context, state),
            ),
          ),
        );
      },
    );
  }

  List<Widget> _body(BuildContext context, SpotlightState state) {
    final l10n = appText;
    switch (state) {
      case SpotlightInitial() || SpotlightLoading():
        final placeholder = SpotlightPlaceholders.loaded(
          now(),
          girl: isGirlMember(context),
        );
        return [
          PageSkeleton(
            label: l10n.spotlightLoading,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: placeholder.catalog.settings.canBook
                  ? _booking(context, placeholder)
                  : _viewOnly(context, placeholder),
            ),
          ),
        ];
      case SpotlightFailure(:final failure):
        return [
          PageFailure(
            title: l10n.spotlightUnavailableTitle,
            failure: failure,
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
    final today = state.catalog.today ?? isoDate(now());
    return [
      const SpotlightGirlInfo(),
      const SizedBox(height: 16),
      GradientButton(
        label: l10n.spotlightBackHome,
        onPressed: () => context.go(AppRoutes.home),
      ),
      if (state.catalog.bookings.isNotEmpty) ...[
        const SizedBox(height: 24),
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
    final today = catalog.today ?? isoDate(now());
    final enabled = !state.submission.sending && settings.enabled;
    return [
      const SpotlightIntro(),
      const SizedBox(height: 24),
      if (settings.visible) ...[
        _SectionTitle(
          title: l10n.spotlightPlansTitle,
          hint: l10n.spotlightPlansHint,
        ),
        SpotlightPlans(
          state: state,
          enabled: enabled,
          onPick: (days) => bloc.add(SpotlightPlanPicked(days)),
        ),
        const SizedBox(height: 24),
        _SectionTitle(
          title: l10n.spotlightOwnDaysTitle,
          hint: settings.pricing.customPerDay > 0
              ? l10n.spotlightOwnDaysHintRate(
                  formatCoins(l10n.localeName, settings.pricing.customPerDay),
                )
              : l10n.spotlightOwnDaysHint,
        ),
        SpotlightMonthCalendar(
          days: catalog.days,
          today: today,
          selected: state.draft.dates,
          enabled: enabled,
          onToggle: (date) => bloc.add(SpotlightDateToggled(date)),
          onBookedTap: (day) => showSpotlightBookerDialog(context, day),
        ),
        if (state.draft.limitReached)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Semantics(
              liveRegion: true,
              child: Text(
                l10n.spotlightLimitNote(settings.maximumDays),
                style: Styles.quicksand12.copyWith(color: Palette.gold),
              ),
            ),
          ),
        if (state.draft.dates.isNotEmpty) ...[
          const SizedBox(height: 20),
          SpotlightSummary(
            state: state,
            onRemove: (date) => bloc.add(SpotlightDateRemoved(date)),
            onClear: () => bloc.add(const SpotlightDatesCleared()),
            onGetCoins: () => context.push(AppRoutes.wallet),
          ),
        ],
      ] else
        Text(
          l10n.spotlightHidden,
          style: Styles.quicksand13.copyWith(color: colors.textMuted),
        ),
      if (catalog.bookings.isNotEmpty) ...[
        const SizedBox(height: 28),
        SpotlightHistory(bookings: catalog.bookings, today: today),
      ],
    ];
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.hint});

  final String title;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              title,
              style: Styles.quicksand18Bold.copyWith(color: colors.textPrimary),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            hint,
            style: Styles.quicksand13.copyWith(color: colors.textMuted),
          ),
        ],
      ),
    );
  }
}
