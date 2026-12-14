import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/app_dimens.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/glass/glass_card.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/error_note.dart';
import '../../../../../shared/widgets/entrance_animation.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/luvzy_tabs.dart';
import '../../../../../shared/widgets/network_unavailable_view.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../../../shared/widgets/page_sliver_scroll.dart';
import '../../../../../shared/widgets/pagination/load_more_trigger.dart';
import '../../../../../shared/widgets/pagination/pagination_footer.dart';
import '../../../../../shared/widgets/skeletons.dart';
import '../../../domain/entities/call_record.dart';
import '../../../domain/entities/call_target.dart';
import '../../../live_call/presentation/start_call.dart';
import '../../../random/presentation/random_call_action.dart';
import '../../../call_alerts/presentation/widgets/call_alerts_banner.dart';
import '../bloc/calls_bloc.dart';
import '../bloc/calls_event.dart';
import '../bloc/calls_state.dart';
import '../widgets/call_history_tile.dart';

/// Calls: the random-call card (callers), the receive-calls note (hosts) and
/// the call log with filters, swipe-to-remove and infinite scroll.
class CallsPage extends StatefulWidget {
  const CallsPage({super.key});

  @override
  State<CallsPage> createState() => _CallsPageState();
}

class _CallsPageState extends State<CallsPage> {
  /// Which calls the log shows (a view choice only).
  CallKindFilter _filter = CallKindFilter.all;

  final ScrollController _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final bloc = context.read<CallsBloc>();
    bloc.add(const CallsRefreshRequested());
    await bloc.stream.firstWhere(
      (state) => state is CallsLoaded && state.history is! CallsSectionLoading,
    );
  }

  @override
  Widget build(BuildContext context) => BlocListener<CallsBloc, CallsState>(
    // The server confirmed a removal.
    listenWhen: (previous, next) =>
        previous is CallsLoaded &&
        next is CallsLoaded &&
        previous.hiddenCount != next.hiddenCount,
    listener: (context, state) =>
        AppToast.success(context, appText.callsToastRemoved),
    child: _consumer(context),
  );

  /// Only for finished calls: every call type the member currently accepts,
  /// whatever the type of that earlier call.
  List<CallType> _callTypes(CallRecord record) {
    final options = record.peer.callOptions;
    if (!record.status.isTerminal || options == null) return const [];
    return [
      for (final type in CallType.values)
        if (options.allows(type)) type,
    ];
  }

  Widget _consumer(BuildContext context) => BlocConsumer<CallsBloc, CallsState>(
    listenWhen: (previous, next) =>
        next is CallsLoaded &&
        next.hideFailure != null &&
        (previous is! CallsLoaded || previous.hideFailure != next.hideFailure),
    listener: (context, state) {
      final failure = (state as CallsLoaded).hideFailure?.failure;
      if (failure != null) {
        AppToast.error(context, appText.failureMessage(failure));
      }
    },
    builder: (context, state) {
      final l10n = appText;
      return PageSliverScroll(
        controller: _scroll,
        onRefresh: _refresh,
        header: [
          PageHeading(
            eyebrow: l10n.callsListEyebrow,
            title: l10n.commonNavCalls,
            subtitle: l10n.callsListSubtitle,
          ),
        ],
        body: (context, contentWidth) => switch (state) {
          CallsInitial() => const [
            SliverToBoxAdapter(child: SkeletonList(count: 3)),
          ],
          // No connection: the shared "Network Not Available" screen, like
          // the other tabs. Retry reloads the whole page.
          CallsLoaded(history: CallsSectionFailed(:final failure))
              when failure.isConnectionFailure =>
            [
              SliverToBoxAdapter(
                child: NetworkUnavailableView(
                  onRetry: () => context.read<CallsBloc>().add(
                    const CallsRefreshRequested(),
                  ),
                ),
              ),
            ],
          CallsLoaded() => _sections(context, state),
        },
      );
    },
  );

  List<Widget> _sections(BuildContext context, CallsLoaded state) {
    final l10n = appText;
    final bloc = context.read<CallsBloc>();
    final unavailable = state.callsUnavailable;
    final records = state.visibleHistory
        .where((call) => _filter.matches(call))
        .toList();
    return [
      SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const CallAlertsBanner(),
            if (unavailable) ...[
              StateNote(
                icon: Icons.phone_disabled,
                title: l10n.callsUnavailableTitle,
                message: l10n.callsUnavailableMessage,
              ),
              const SizedBox(height: 15),
            ],
            if (state.receivesCalls)
              _LoungeCard(
                key: const ValueKey('calls-receive-card'),
                eyebrow: l10n.callsListReceiveEyebrow,
                title: l10n.callsListReceiveTitle,
                subtitle: l10n.callsListReceiveMessage,
              )
            else
              _RandomCallCard(
                enabled: !unavailable,
                receivesCalls: state.receivesCalls,
              ),
            const SizedBox(height: 26),
            Text(
              l10n.callsListActivityHeading,
              style: Styles.quicksandDynamic(size: 20, weight: FontWeight.w800),
            ),
            const SizedBox(height: 14),
            _CallFilterBar(
              filters: CallKindFilter.forRole(
                receivesCalls: state.receivesCalls,
              ),
              selected: _filter,
              onSelected: (filter) => setState(() => _filter = filter),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
      ...switch (state.history) {
        CallsSectionLoading() => const [
          SliverToBoxAdapter(child: _HistoryRowsSkeleton()),
        ],
        CallsSectionFailed(:final failure) => [
          SliverToBoxAdapter(
            child: ErrorNote(
              title: l10n.callsListHistoryUnavailable,
              message: l10n.failureMessage(failure),
              onRetry: () => bloc.add(const CallHistoryRetried()),
            ),
          ),
        ],
        CallsSectionReady(:final value) when records.isEmpty => [
          SliverToBoxAdapter(
            child: StateNote(
              icon: Icons.history,
              title: l10n.callsListHistoryEmptyTitle,
              message: l10n.callsListHistoryEmptyMessage,
            ),
          ),
          _footer(state, bloc, value.length),
        ],
        CallsSectionReady(:final value) => [
          SliverList.builder(
            itemCount: records.length,
            itemBuilder: (context, index) {
              final record = records[index];
              return EntranceAnimation(
                id: record.id,
                index: index,
                child: CallHistoryTile(
                  key: ValueKey(
                    'call-${record.id}-${state.restores[record.id] ?? 0}',
                  ),
                  call: record,
                  onRemove: () => bloc.add(CallHideRequested(record)),
                  callTypes: _callTypes(record),
                  onCall: (type) => startCall(
                    context,
                    StartCallRequest.callee(
                      record.peer.id,
                      type: type,
                      peerName: record.peer.name,
                      peerPhoto: record.peer.photo,
                      peerAge: record.peer.age,
                    ),
                  ),
                ),
              );
            },
          ),
          _footer(state, bloc, value.length),
        ],
      },
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: StateNote(
            icon: Icons.shield_outlined,
            title: l10n.callsListLiveTitle,
            message: l10n.callsListLiveMessage,
          ),
        ),
      ),
    ];
  }

  /// Auto-loads the next page near the end and shows two skeleton rows or the
  /// retry while it does. Counts the loaded rows, not the filtered ones, so a
  /// sparse filter keeps loading until it fills the screen or the log ends.
  /// Keyed by the filter so a changed filter checks again.
  Widget _footer(CallsLoaded state, CallsBloc bloc, int loaded) =>
      LoadMoreTrigger(
        key: ValueKey(_filter),
        controller: _scroll,
        enabled:
            state.historyHasMore &&
            !state.historyLoadingMore &&
            state.historyMoreFailure == null,
        itemCount: loaded,
        onLoadMore: () => bloc.add(const CallHistoryMoreRequested()),
        child: SliverPaginationFooter(
          hasMore: state.historyHasMore,
          loading: state.historyLoadingMore,
          failure: state.historyMoreFailure,
          onRetry: () => bloc.add(const CallHistoryMoreRetried()),
          skeleton: const _HistoryRowsSkeleton(),
        ),
      );
}

/// Call log filter: everything or one kind of call.
enum CallKindFilter {
  all,
  incoming,
  outgoing,
  missed;

  /// The tabs a member sees: girls only receive calls (no Outgoing tab),
  /// boys only place them (no Incoming tab).
  static List<CallKindFilter> forRole({required bool receivesCalls}) =>
      receivesCalls
      ? const [all, incoming, missed]
      : const [all, outgoing, missed];

  bool matches(CallRecord call) =>
      this == all || callKindOf(call) == CallKind.values.byName(name);

  String label(AppText l10n) => switch (this) {
    all => l10n.callsFilterAll,
    incoming => l10n.callsFilterIncoming,
    outgoing => l10n.callsFilterOutgoing,
    missed => l10n.callsFilterMissed,
  };

  /// The tab's icon; All has none (the tabs show a check while selected).
  IconData? get icon => switch (this) {
    all => null,
    incoming => Icons.phone_callback_rounded,
    outgoing => Icons.phone_forwarded_rounded,
    missed => Icons.close_rounded,
  };
}

/// The call-log tabs (the shared [LuvzyTabs] look).
class _CallFilterBar extends StatelessWidget {
  const _CallFilterBar({
    required this.filters,
    required this.selected,
    required this.onSelected,
  });

  final List<CallKindFilter> filters;
  final CallKindFilter selected;
  final ValueChanged<CallKindFilter> onSelected;

  @override
  Widget build(BuildContext context) => LuvzyTabs<CallKindFilter>(
    items: [
      for (final filter in filters)
        LuvzyTab(
          value: filter,
          label: filter.label(appText),
          icon: filter.icon,
          key: ValueKey('calls-filter-${filter.name}'),
        ),
    ],
    selected: selected,
    onSelected: onSelected,
  );
}

/// Two call-log rows while the next page loads.
class _HistoryRowsSkeleton extends StatelessWidget {
  const _HistoryRowsSkeleton();

  @override
  Widget build(BuildContext context) => const Column(
    children: [
      LoadingSkeleton(height: 74, radius: AppDimens.radius),
      SizedBox(height: 10),
      LoadingSkeleton(height: 74, radius: AppDimens.radius),
    ],
  );
}

/// The purple card at the top of Calls: an eyebrow, a title, a line of
/// detail and an optional action on the right.
class _LoungeCard extends StatelessWidget {
  const _LoungeCard({
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.onTap,
    super.key,
  });

  final String eyebrow;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GlassCard(
    onTap: onTap,
    glow: true,
    borderColor: Glass.borderStrong,
    padding: const EdgeInsets.fromLTRB(18, 18, 16, 18),
    gradient: Glass.heroFill,
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Eyebrow(eyebrow),
              const SizedBox(height: 6),
              Text(
                title,
                style: Styles.quicksandDynamic(
                  size: 19,
                  weight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: Styles.quicksandDynamic(
                  size: 12,
                  color: AppColors.of(context).textMuted,
                ),
              ),
            ],
          ),
        ),
        if (trailing case final action?) ...[const SizedBox(width: 10), action],
      ],
    ),
  );
}

class _RandomCallCard extends StatelessWidget {
  const _RandomCallCard({required this.enabled, required this.receivesCalls});

  final bool enabled;
  final bool receivesCalls;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    // The whole card starts the call through the same shared action as the
    // Find button, so one tap path and one duplicate-tap guard.
    return RandomCallAction(
      // The page already knows the role (hosts never see this card).
      readRole: () => receivesCalls ? 'girl' : 'boy',
      builder: (context, view) => _LoungeCard(
        key: const ValueKey('calls-random-card'),
        onTap: enabled ? view.start : null,
        eyebrow: l10n.callsListRandomEyebrow,
        title: l10n.callsListRandomTitle,
        subtitle: l10n.callsListRandomSubtitle,
        trailing: GradientButton(
          compact: true,
          label: l10n.callsListFind,
          icon: Icons.videocam,
          busy: view.busy,
          onPressed: enabled ? view.start : null,
        ),
      ),
    );
  }
}
