import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/confirm_dialog.dart';
import '../../../../../shared/widgets/empty_state.dart';
import '../../../../../shared/widgets/entrance_animation.dart';
import '../../../../../shared/widgets/error_note.dart';
import '../../../../../shared/widgets/page_failure.dart';
import '../../../../../shared/widgets/luvzy_tabs.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../../../shared/widgets/page_skeleton.dart';
import '../../../../../shared/widgets/page_sliver_scroll.dart';
import '../../../../../shared/widgets/pagination/load_more_trigger.dart';
import '../../../../../shared/widgets/pagination/pagination_footer.dart';
import '../../../domain/entities/earnings_transaction.dart';
import '../../../domain/entities/withdrawal.dart';
import '../bloc/earnings_bloc.dart';
import '../bloc/earnings_event.dart';
import '../bloc/earnings_state.dart';
import '../widgets/activity_tiles.dart';
import '../format/rupee_format.dart';
import '../widgets/earnings_balance_card.dart';
import '../widgets/earnings_chart_card.dart';
import '../widgets/earnings_metric_row.dart';
import '../widgets/earnings_placeholders.dart';
import '../widgets/payout_card.dart';

enum _Tab { transactions, withdrawals }

/// A host's earnings: balance, summary, chart, payout account, and below
/// them two tabs, the activity and the withdrawal requests, each scrolling
/// on its own. Website: `EarningsPage` in `App.tsx`. Also open to a host who
/// has not accepted the current Host Terms yet.
class EarningsPage extends StatefulWidget {
  const EarningsPage({super.key});

  @override
  State<EarningsPage> createState() => _EarningsPageState();
}

class _EarningsPageState extends State<EarningsPage> {
  /// One scroll position per tab; the storage key keeps it while the other
  /// tab is shown.
  final _transactionsScroll = ScrollController();
  ScrollController? _withdrawalsScroll;
  final _tabsKey = GlobalKey();
  _Tab _tab = _Tab.transactions;

  ScrollController get _scroll =>
      _tab == _Tab.transactions ? _transactionsScroll : _withdrawalsScroll!;

  @override
  void dispose() {
    _transactionsScroll.dispose();
    _withdrawalsScroll?.dispose();
    super.dispose();
  }

  Future<void> _open(BuildContext context, String location) async {
    final bloc = context.read<EarningsBloc>();
    await context.push(location);
    if (!bloc.isClosed) bloc.add(const EarningsChanged());
  }

  /// The scroll offset that puts the tab switch at the top of the page, so a
  /// tab opened for the first time starts with its rows in view. A tab shown
  /// before comes back at its own saved offset (the page storage key).
  double _tabsOffset() {
    final box = _tabsKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached) return 0;
    final viewport = RenderAbstractViewport.maybeOf(box);
    if (viewport == null) return 0;
    return viewport.getOffsetToReveal(box, 0).offset;
  }

  void _selectTab(_Tab tab) {
    if (tab == _tab) return;
    final offset = _tabsOffset();
    setState(() {
      _tab = tab;
      _withdrawalsScroll ??= ScrollController(initialScrollOffset: offset);
    });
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
        title: Text(l10n.commonNavEarnings),
      ),
      body: SafeArea(
        top: false,
        child: BlocConsumer<EarningsBloc, EarningsState>(
          listenWhen: (previous, current) =>
              current is EarningsLoaded &&
              current.cancelNotice != WithdrawalCancelNotice.idle &&
              (previous is! EarningsLoaded ||
                  previous.cancelNotice != current.cancelNotice),
          listener: _onCancelNotice,
          builder: (context, state) {
            final bloc = context.read<EarningsBloc>();
            final loaded = state is EarningsLoaded ? state : null;
            final withdrawals = _tab == _Tab.withdrawals;
            if (loaded != null &&
                withdrawals &&
                loaded.withdrawals.status == EarningsListStatus.idle) {
              // The tab is showing and its first page was never asked for.
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted && !bloc.isClosed) {
                  bloc.add(const EarningsWithdrawalsOpened());
                }
              });
            }
            final (canLoadMore, itemCount) = loaded == null
                ? (false, 0)
                : withdrawals
                ? (
                    loaded.withdrawals.canLoadMore,
                    loaded.withdrawals.items.length,
                  )
                : (
                    loaded.transactions.canLoadMore,
                    loaded.transactions.items.length,
                  );
            return LoadMoreTrigger(
              controller: _scroll,
              enabled: canLoadMore,
              itemCount: itemCount,
              onLoadMore: () => bloc.add(
                withdrawals
                    ? const EarningsMoreWithdrawalsRequested()
                    : const EarningsMoreTransactionsRequested(),
              ),
              child: PageSliverScroll(
                controller: _scroll,
                storageKey: PageStorageKey<String>('earnings-${_tab.name}'),
                onRefresh: () {
                  final done = Completer<void>();
                  bloc.add(EarningsRefreshRequested(done: done));
                  return done.future;
                },
                header: [
                  PageHeading(
                    eyebrow: l10n.earningsScreenEyebrow,
                    title: l10n.commonNavEarnings,
                    subtitle: l10n.earningsScreenSubtitle,
                  ),
                  ..._header(context, state),
                ],
                body: (context, width) => loaded != null
                    ? _list(context, loaded)
                    : state is EarningsInitial || state is EarningsLoading
                    ? [_box(_rowsSkeleton(3))]
                    : const [],
              ),
            );
          },
        ),
      ),
    );
  }

  /// Shows the result of a withdrawal cancel once, then clears it.
  void _onCancelNotice(BuildContext context, EarningsState state) {
    if (state is! EarningsLoaded) return;
    final l10n = appText;
    switch (state.cancelNotice) {
      case WithdrawalCancelNotice.cancelled:
        AppToast.success(context, l10n.earningsWithdrawalsCancelled);
      case WithdrawalCancelNotice.failed:
        // The server's reason (for example "can no longer be cancelled")
        // when it gave one; otherwise the generic retry text.
        final failure = state.cancelFailure;
        AppToast.error(
          context,
          failure?.fieldError('withdrawal') ??
              failure?.serverMessage ??
              l10n.earningsWithdrawalsCancelFailed,
        );
      case WithdrawalCancelNotice.idle:
        return;
    }
    context.read<EarningsBloc>().add(const EarningsCancelNoticeDismissed());
  }

  /// Asks before cancelling; one confirmed cancel sends one request.
  Future<void> _confirmCancel(
    BuildContext context,
    WithdrawalRecord record,
  ) async {
    final l10n = appText;
    final bloc = context.read<EarningsBloc>();
    final confirmed = await showConfirmDialog(
      context,
      title: l10n.earningsWithdrawalsCancelConfirmTitle,
      message: l10n.earningsWithdrawalsCancelConfirmMessage(
        formatRupees(l10n.localeName, record.amount),
      ),
      confirm: l10n.earningsWithdrawalsCancelAction,
    );
    if (confirmed != true || bloc.isClosed) return;
    bloc.add(EarningsWithdrawalCancelRequested(record.id));
  }

  /// Everything above the lists.
  List<Widget> _header(BuildContext context, EarningsState state) {
    final l10n = appText;
    final bloc = context.read<EarningsBloc>();
    switch (state) {
      case EarningsInitial() || EarningsLoading():
        return [
          PageSkeleton(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _summary(context, EarningsPlaceholders.data),
            ),
          ),
          ..._tabs(context),
        ];
      case final EarningsFailure failed:
        if (failed.notHost) {
          return [
            StateNote(
              icon: Icons.info_outline,
              title: l10n.earningsHostsOnlyTitle,
              message: l10n.earningsHostsOnlyMessage,
            ),
          ];
        }
        return [
          PageFailure(
            title: l10n.earningsUnavailableTitle,
            failure: failed.failure,
            onRetry: () => bloc.add(const EarningsRetried()),
          ),
        ];
      case final EarningsLoaded loaded:
        return [..._summary(context, loaded.data), ..._tabs(context)];
    }
  }

  List<Widget> _summary(BuildContext context, EarningsData data) {
    final l10n = appText;
    final colors = AppColors.of(context);
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: Styles.quicksand17Bold.copyWith(color: colors.textPrimary),
        ),
      ),
    );
    return [
      EarningsBalanceCard(
        overview: data.overview,
        eligibility: data.eligibility,
        canRequest: data.eligibility.eligible && data.payout != null,
        onWithdraw: () => _open(context, AppRoutes.withdraw),
      ),
      const SizedBox(height: 16),
      heading(l10n.earningsSummaryHeading),
      EarningsMetricRow(statistics: data.statistics),
      const SizedBox(height: 16),
      // The last 7 days only (the bloc's default chart period).
      EarningsChartCard(chart: data.chart),
      const SizedBox(height: 16),
      StateNote(
        icon: Icons.info_outline,
        title: l10n.earningsBalancesInfoTitle,
        message: l10n.earningsBalancesInfoMessage,
      ),
      const SizedBox(height: 16),
      heading(l10n.earningsPayoutHeading),
      PayoutCard(
        account: data.payout,
        onEdit: () => _open(context, AppRoutes.payoutAccount),
      ),
      const SizedBox(height: 16),
      _RatingsLink(onTap: () => context.push(AppRoutes.ratings)),
      const SizedBox(height: 16),
    ];
  }

  /// The switch between the two lists.
  List<Widget> _tabs(BuildContext context) {
    final l10n = appText;
    return [
      LuvzyTabs<_Tab>(
        key: _tabsKey,
        items: [
          LuvzyTab(
            value: _Tab.transactions,
            icon: Icons.receipt_long_outlined,
            label: l10n.earningsActivityHeading,
          ),
          LuvzyTab(
            value: _Tab.withdrawals,
            icon: Icons.account_balance_outlined,
            label: l10n.earningsWithdrawalsHeading,
          ),
        ],
        selected: _tab,
        onSelected: _selectTab,
      ),
      const SizedBox(height: 12),
    ];
  }

  /// The active tab's rows and footer.
  List<Widget> _list(BuildContext context, EarningsLoaded state) {
    final l10n = appText;
    final bloc = context.read<EarningsBloc>();
    if (_tab == _Tab.transactions) {
      final list = state.transactions;
      if (list.items.isEmpty) {
        return [
          _box(
            EmptyState(
              icon: Icons.receipt_long_outlined,
              title: l10n.earningsActivityEmptyTitle,
              message: l10n.earningsActivityEmptyMessage,
            ),
          ),
        ];
      }
      return [
        _rows<EarningsTransaction>(
          list.items,
          (item) => ValueKey('earning-${item.id}'),
          (item) => EarningsTransactionTile(item: item),
        ),
        SliverPaginationFooter(
          hasMore: list.hasMore,
          loading: list.loadingMore,
          failure: list.moreFailure,
          onRetry: () => bloc.add(const EarningsMoreTransactionsRetried()),
          skeleton: _rowsSkeleton(2),
        ),
      ];
    }
    final list = state.withdrawals;
    switch (list.status) {
      case EarningsListStatus.idle || EarningsListStatus.loading:
        return [_box(_rowsSkeleton(3))];
      case EarningsListStatus.failed:
        return [
          _box(
            ErrorNote(
              title: l10n.earningsWithdrawalsHeading,
              message: list.failure == null
                  ? ''
                  : l10n.failureMessage(list.failure!),
              onRetry: () => bloc.add(const EarningsWithdrawalsRetried()),
            ),
          ),
        ];
      case EarningsListStatus.ready:
        if (list.items.isEmpty) {
          return [
            _box(
              EmptyState(
                icon: Icons.account_balance_outlined,
                title: l10n.earningsWithdrawalsEmptyTitle,
                message: l10n.earningsWithdrawalsEmptyMessage,
              ),
            ),
          ];
        }
        return [
          _rows<WithdrawalRecord>(
            list.items,
            (record) => ValueKey('withdrawal-${record.id}'),
            (record) => WithdrawalTile(
              record: record,
              // One cancel at a time: every button waits for the running one.
              cancelling: state.cancellingId != null,
              onCancel: () => _confirmCancel(context, record),
            ),
          ),
          SliverPaginationFooter(
            hasMore: list.hasMore,
            loading: list.loadingMore,
            failure: list.moreFailure,
            onRetry: () => bloc.add(const EarningsMoreWithdrawalsRetried()),
            skeleton: _rowsSkeleton(2),
          ),
        ];
    }
  }

  /// The real rows of the active tab filled with placeholder items, painted
  /// as bones.
  Widget _rowsSkeleton(int count) => PageSkeleton(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_tab == _Tab.transactions)
          for (final item in EarningsPlaceholders.transactions(count))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: EarningsTransactionTile(item: item),
            )
        else
          for (final record in EarningsPlaceholders.withdrawals(count))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: WithdrawalTile(record: record),
            ),
      ],
    ),
  );

  Widget _box(Widget child) => SliverToBoxAdapter(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [child],
    ),
  );

  Widget _rows<T>(
    List<T> items,
    Key Function(T item) keyOf,
    Widget Function(T item) tile,
  ) {
    final indexByKey = <Key, int>{
      for (var i = 0; i < items.length; i++) keyOf(items[i]): i,
    };
    return SliverList.builder(
      itemCount: items.length,
      // EntranceAnimation's key is ValueKey<Object>(id) with id = keyOf(item).
      findChildIndexCallback: (key) =>
          key is ValueKey<Object> ? indexByKey[key.value] : null,
      itemBuilder: (context, i) => EntranceAnimation(
        id: keyOf(items[i]),
        index: i,
        child: Padding(
          key: keyOf(items[i]),
          padding: const EdgeInsets.only(bottom: 8),
          child: tile(items[i]),
        ),
      ),
    );
  }
}

/// A host's way to the ratings members gave her (the ratings module's page).
class _RatingsLink extends StatelessWidget {
  const _RatingsLink({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    return Semantics(
      button: true,
      label: '${l10n.ratingsTitle}. ${l10n.ratingsLinkSubtitle}',
      excludeSemantics: true,
      child: AppCard(
        key: const ValueKey('earnings-ratings-link'),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        onTap: onTap,
        child: Row(
          children: [
            const Icon(Icons.star_rounded, color: Palette.gold),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.ratingsTitle,
                    style: Styles.quicksand14Bold.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                  Text(
                    l10n.ratingsLinkSubtitle,
                    style: Styles.quicksand11.copyWith(color: colors.textMuted),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: colors.textDim),
          ],
        ),
      ),
    );
  }
}
