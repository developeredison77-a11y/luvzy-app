import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/glass/glass_card.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/busy_spinner.dart';
import '../../../../../shared/widgets/confirm_dialog.dart';
import '../../../../../shared/widgets/error_note.dart';
import '../../../../../shared/widgets/entrance_animation.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/luvzy_tabs.dart';
import '../../../../../shared/widgets/network_unavailable_view.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../../../shared/widgets/page_sliver_scroll.dart';
import '../../../../../shared/widgets/pagination/load_more_trigger.dart';
import '../../../../../shared/widgets/pagination/pagination_footer.dart';
import '../../../../../shared/widgets/page_skeleton.dart';
import '../../../../safety/safety_module.dart';
import '../../../domain/entities/call_record.dart';
import '../../../domain/entities/call_target.dart';
import '../../../live_call/presentation/start_call.dart';
import '../../../../auth/gate/presentation/bloc/viewer_role.dart';
import '../../../random/presentation/random_call_action.dart';
import '../../../call_alerts/presentation/widgets/call_alerts_banner.dart';
import '../bloc/calls_bloc.dart';
import '../bloc/calls_event.dart';
import '../bloc/calls_state.dart';
import '../widgets/call_history_tile.dart';
import '../widgets/call_peer_safety.dart';
import '../widgets/calls_placeholders.dart';

/// Calls: the random-call card (callers), the receive-calls note (hosts) and
/// the call log with filters, swipe-to-remove and infinite scroll.
class CallsPage extends StatefulWidget {
  const CallsPage({
    this.reportSheet = SafetySheets.report,
    this.blockSheet = SafetySheets.block,
    super.key,
  });

  /// The report and block sheets (tests pass fakes).
  final CallReportSheet reportSheet;
  final CallBlockSheet blockSheet;

  @override
  State<CallsPage> createState() => _CallsPageState();
}

class _CallsPageState extends State<CallsPage> {
  /// Which calls the log shows (a view choice only).
  CallKindFilter _filter = CallKindFilter.all;

  final ScrollController _scroll = ScrollController();

  /// A report or block sheet is open: ignores further taps.
  bool _safetyOpen = false;

  Future<void> _safety(Future<void> Function() open) async {
    if (_safetyOpen) return;
    _safetyOpen = true;
    try {
      await open();
    } finally {
      _safetyOpen = false;
    }
  }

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
  Widget build(BuildContext context) => MultiBlocListener(
    listeners: [
      BlocListener<CallsBloc, CallsState>(
        // The server confirmed a removal.
        listenWhen: (previous, next) =>
            previous is CallsLoaded &&
            next is CallsLoaded &&
            previous.hiddenCount != next.hiddenCount,
        listener: (context, state) =>
            AppToast.success(context, appText.callsToastRemoved),
      ),
      BlocListener<CallsBloc, CallsState>(
        // The server cleared the history.
        listenWhen: (previous, next) =>
            previous is CallsLoaded &&
            next is CallsLoaded &&
            previous.clearedCount != next.clearedCount,
        listener: (context, state) =>
            AppToast.success(context, appText.callsToastCleared),
      ),
      BlocListener<CallsBloc, CallsState>(
        // The server refused to clear it.
        listenWhen: (previous, next) =>
            next is CallsLoaded &&
            next.clearFailure != null &&
            (previous is! CallsLoaded ||
                previous.clearFailure != next.clearFailure),
        listener: (context, state) {
          final failure = (state as CallsLoaded).clearFailure?.failure;
          if (failure != null) {
            AppToast.error(context, appText.failureMessage(failure));
          }
        },
      ),
    ],
    child: _consumer(context),
  );

  /// Asks before clearing the whole log; only a confirmed answer sends it.
  Future<void> _confirmClear(BuildContext context) async {
    final l10n = appText;
    final bloc = context.read<CallsBloc>();
    final confirmed = await showConfirmDialog(
      context,
      title: l10n.callsClearConfirmTitle,
      message: l10n.callsClearConfirmMessage,
      confirm: l10n.callsClearConfirm,
    );
    if (confirmed == true) bloc.add(const CallHistoryClearRequested());
  }

  /// "Clear history" beside the activity heading: only while the log has
  /// calls; busy while the server answers.
  Widget? _clearAction(BuildContext context, CallsLoaded state) {
    if (state.history is! CallsSectionReady || state.visibleHistory.isEmpty) {
      return null;
    }
    return TextButton.icon(
      key: const ValueKey('calls-clear-history'),
      onPressed: state.clearing ? null : () => _confirmClear(context),
      icon: state.clearing
          ? const BusySpinner(size: 16, strokeWidth: 2)
          : const Icon(Icons.delete_sweep_outlined, size: 18),
      label: Text(appText.callsClearAction),
    );
  }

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
          CallsInitial() => _loading(context),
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

  /// The top of the page: the card, the activity heading and the filter
  /// tabs. Loaded, it carries the alerts [banner] and the unavailable note.
  Widget _top(
    BuildContext context, {
    required bool receivesCalls,
    required bool unavailable,
    required Widget card,
    Widget? banner,
    Widget? clearAction,
  }) {
    final l10n = appText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?banner,
        if (unavailable) ...[
          StateNote(
            icon: Icons.phone_disabled,
            title: l10n.callsUnavailableTitle,
            message: l10n.callsUnavailableMessage,
          ),
          const SizedBox(height: 15),
        ],
        card,
        const SizedBox(height: 26),
        // The button drops under the heading when large text leaves no room.
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              l10n.callsListActivityHeading,
              style: Styles.quicksandDynamic(size: 20, weight: FontWeight.w800),
            ),
            ?clearAction,
          ],
        ),
        const SizedBox(height: 14),
        _CallFilterBar(
          filters: CallKindFilter.forRole(receivesCalls: receivesCalls),
          selected: _filter,
          onSelected: (filter) => setState(() => _filter = filter),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _receiveCard() {
    final l10n = appText;
    return _LoungeCard(
      key: const ValueKey('calls-receive-card'),
      eyebrow: l10n.callsListReceiveEyebrow,
      title: l10n.callsListReceiveTitle,
      subtitle: l10n.callsListReceiveMessage,
    );
  }

  /// The first load: the page as it will look, the card and the log rows
  /// painted as bones. The role is read from the session (the bloc has not
  /// answered yet).
  List<Widget> _loading(BuildContext context) {
    final receives = isGirlMember(context);
    return [
      SliverToBoxAdapter(
        child: _top(
          context,
          receivesCalls: receives,
          unavailable: false,
          // Silent: the rows below announce Loading once for the page.
          card: PageSkeleton(
            label: '',
            child: receives
                ? _receiveCard()
                : const _RandomCardView(enabled: false, busy: false),
          ),
        ),
      ),
      SliverToBoxAdapter(child: _rows(5, receivesCalls: receives)),
    ];
  }

  /// [count] real log rows of placeholder calls, painted as bones.
  Widget _rows(int count, {required bool receivesCalls}) => PageSkeleton(
    child: Column(
      children: [
        for (var i = 0; i < count; i++)
          CallHistoryTile(
            call: CallsPlaceholders.call(i, receives: receivesCalls),
            onRemove: () {},
            callTypes: CallType.values,
            onCall: (_) {},
          ),
      ],
    ),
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
        child: _top(
          context,
          receivesCalls: state.receivesCalls,
          unavailable: unavailable,
          card: state.receivesCalls
              ? _receiveCard()
              : _RandomCallCard(
                  enabled: !unavailable,
                  receivesCalls: state.receivesCalls,
                ),
          banner: const CallAlertsBanner(),
          clearAction: _clearAction(context, state),
        ),
      ),
      ...switch (state.history) {
        CallsSectionLoading() => [
          SliverToBoxAdapter(
            child: _rows(5, receivesCalls: state.receivesCalls),
          ),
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
            findChildIndexCallback: _indexFinder({
              for (var i = 0; i < records.length; i++) records[i].id: i,
            }),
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
                  onReport: canReportCallPeer(record)
                      ? () => _safety(
                          () => reportCallPeer(
                            context,
                            record,
                            sheet: widget.reportSheet,
                          ),
                        )
                      : null,
                  onBlock: canReportCallPeer(record)
                      ? () => _safety(
                          () => blockCallPeer(
                            context,
                            record,
                            sheet: widget.blockSheet,
                          ),
                        )
                      : null,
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
          skeleton: _rows(2, receivesCalls: state.receivesCalls),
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
    glow: !inPageSkeleton(context),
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
  Widget build(BuildContext context) =>
      // The whole card starts the call through the same shared action as the
      // Find button, so one tap path and one duplicate-tap guard.
      RandomCallAction(
        // The page already knows the role (hosts never see this card).
        readRole: () => receivesCalls ? 'girl' : 'boy',
        builder: (context, view) => _RandomCardView(
          enabled: enabled,
          busy: view.busy,
          onTap: view.start,
        ),
      );
}

/// The random-call card itself: also drawn as the loading skeleton.
class _RandomCardView extends StatelessWidget {
  const _RandomCardView({
    required this.enabled,
    required this.busy,
    this.onTap,
  });

  final bool enabled;
  final bool busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    return _LoungeCard(
      key: const ValueKey('calls-random-card'),
      onTap: enabled ? onTap : null,
      eyebrow: l10n.callsListRandomEyebrow,
      title: l10n.callsListRandomTitle,
      subtitle: l10n.callsListRandomSubtitle,
      trailing: SkeletonBone(
        child: GradientButton(
          compact: true,
          label: l10n.callsListFind,
          icon: Icons.videocam,
          busy: busy,
          onPressed: enabled ? onTap : null,
        ),
      ),
    );
  }
}

/// Maps a row key (an [EntranceAnimation] keyed by item id) to the row's new
/// index, so a moved row keeps its element instead of being rebuilt.
int? Function(Key) _indexFinder(Map<int, int> indexById) => (key) {
  if (key is! ValueKey<Object>) return null;
  final value = key.value;
  return value is int ? indexById[value] : null;
};
