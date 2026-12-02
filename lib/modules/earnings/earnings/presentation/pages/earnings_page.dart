import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/empty_state.dart';
import '../../../../../shared/widgets/error_note.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../../../shared/widgets/skeletons.dart';
import '../bloc/earnings_bloc.dart';
import '../bloc/earnings_event.dart';
import '../bloc/earnings_state.dart';
import '../widgets/activity_tiles.dart';
import '../widgets/earnings_balance_card.dart';
import '../widgets/earnings_chart_card.dart';
import '../widgets/earnings_metric_row.dart';
import '../widgets/payout_card.dart';

/// A host's earnings: balance, summary, chart, payout account, activity and
/// withdrawal requests. Website: `EarningsPage` in `App.tsx`. Also open to a
/// host who has not accepted the current Host Terms yet.
class EarningsPage extends StatelessWidget {
  const EarningsPage({super.key});

  Future<void> _open(BuildContext context, String location) async {
    final bloc = context.read<EarningsBloc>();
    await context.push(location);
    if (!bloc.isClosed) bloc.add(const EarningsRefreshRequested());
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
        child: BlocBuilder<EarningsBloc, EarningsState>(
          builder: (context, state) {
            final bloc = context.read<EarningsBloc>();
            return PageScroll(
              onRefresh: () {
                final done = Completer<void>();
                bloc.add(EarningsRefreshRequested(done: done));
                return done.future;
              },
              children: [
                PageHeading(
                  eyebrow: l10n.earningsScreenEyebrow,
                  title: l10n.commonNavEarnings,
                  subtitle: l10n.earningsScreenSubtitle,
                ),
                ..._body(context, state),
              ],
            );
          },
        ),
      ),
    );
  }

  List<Widget> _body(BuildContext context, EarningsState state) {
    final l10n = appText;
    final bloc = context.read<EarningsBloc>();
    switch (state) {
      case EarningsInitial() || EarningsLoading():
        return const [SkeletonList(count: 2, itemHeight: 130)];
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
          ErrorNote(
            title: l10n.earningsUnavailableTitle,
            message: l10n.failureMessage(failed.failure),
            onRetry: () => bloc.add(const EarningsRetried()),
          ),
        ];
      case final EarningsLoaded loaded:
        return _content(context, loaded);
    }
  }

  List<Widget> _content(BuildContext context, EarningsLoaded state) {
    final l10n = appText;
    final bloc = context.read<EarningsBloc>();
    final colors = AppColors.of(context);
    final data = state.data;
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
      heading(l10n.earningsActivityHeading),
      if (state.transactions.items.isEmpty)
        EmptyState(
          icon: Icons.receipt_long_outlined,
          title: l10n.earningsActivityEmptyTitle,
          message: l10n.earningsActivityEmptyMessage,
        ),
      for (final item in state.transactions.items)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: EarningsTransactionTile(item: item),
        ),
      if (state.transactionsFailure case final failure?)
        _inlineError(l10n.failureMessage(failure)),
      if (state.transactions.page.hasMore)
        AppOutlineButton(
          label: state.loadingMoreTransactions
              ? l10n.commonLoading
              : l10n.commonLoadMore,
          onPressed: state.loadingMoreTransactions
              ? null
              : () => bloc.add(const EarningsMoreTransactionsRequested()),
        ),
      if (state.withdrawals.items.isNotEmpty) ...[
        const SizedBox(height: 16),
        heading(l10n.earningsWithdrawalsHeading),
        for (final record in state.withdrawals.items)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: WithdrawalTile(record: record),
          ),
        if (state.withdrawalsFailure case final failure?)
          _inlineError(l10n.failureMessage(failure)),
        if (state.withdrawals.page.hasMore)
          AppOutlineButton(
            label: state.loadingMoreWithdrawals
                ? l10n.commonLoading
                : l10n.commonLoadMore,
            onPressed: state.loadingMoreWithdrawals
                ? null
                : () => bloc.add(const EarningsMoreWithdrawalsRequested()),
          ),
      ],
    ];
  }

  Widget _inlineError(String message) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Semantics(
      liveRegion: true,
      child: Text(
        message,
        style: Styles.quicksand12.copyWith(color: Palette.danger),
      ),
    ),
  );
}
