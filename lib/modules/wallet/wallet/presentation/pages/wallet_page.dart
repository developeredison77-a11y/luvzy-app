import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/api/dio_api_client.dart' show clientPlatformName;
import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/busy_back_guard.dart';
import '../../../../../shared/widgets/empty_state.dart';
import '../../../../../shared/widgets/error_note.dart';
import '../../../../../shared/widgets/luvzy_tabs.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../../../shared/widgets/page_sliver_scroll.dart';
import '../../../../../shared/widgets/pagination/load_more_trigger.dart';
import '../../../../../shared/widgets/page_skeleton.dart';
import '../../../domain/entities/coin_order.dart';
import '../../../domain/entities/coin_package.dart';
import '../../../domain/entities/payments_info.dart';
import '../../../domain/entities/play_checkout.dart';
import '../../../domain/entities/wallet_transaction.dart';
import '../../../domain/entities/wallet_summary.dart';
import '../../../purchase/presentation/bloc/purchase_bloc.dart';
import '../../../purchase/presentation/bloc/purchase_event.dart';
import '../../../purchase/presentation/bloc/purchase_state.dart';
import '../../../purchase/presentation/widgets/confirm_coin_pack.dart';
import '../../../purchase/presentation/widgets/purchase_notice.dart';
import '../bloc/wallet_bloc.dart';
import '../bloc/wallet_event.dart';
import '../bloc/wallet_state.dart';
import '../widgets/balance_pill.dart';
import '../widgets/coin_pack_grid.dart';
import '../widgets/history_section.dart';
import '../widgets/order_tile.dart';
import '../widgets/transaction_tile.dart';
import '../widgets/wallet_placeholders.dart';

/// The coin wallet: balance, coin packs (server-driven), coin ledger and
/// coin purchase history. Website: `CoinPackagesPage` in `App.tsx`.
///
/// Buying stays off in the app: [checkoutEnabled] is the `.env` lock
/// (`LUVZY_RAZORPAY_CHECKOUT`, default off) and the server may withhold
/// purchases for this platform too.
class WalletPage extends StatefulWidget {
  const WalletPage({
    required this.checkoutEnabled,
    this.playSupported = true,
    this.playExpected = false,
    super.key,
  });

  final bool checkoutEnabled;

  /// False for a sideloaded Razorpay test build, which never buys through
  /// Play.
  final bool playSupported;

  /// The server last said it sells through Play: used while the wallet
  /// summary is not there.
  final bool playExpected;

  @override
  State<WalletPage> createState() => _WalletPageState();
}

enum _Tab { history, orders }

class _WalletPageState extends State<WalletPage> {
  bool get checkoutEnabled => widget.checkoutEnabled;

  /// One scroll position per tab; the key keeps it while the other is shown.
  final _historyScroll = ScrollController();
  ScrollController? _ordersScroll;
  _Tab _tab = _Tab.history;

  /// The pack whose purchase was last started, for its button's spinner.
  int? _buyingId;

  /// Background Play recovery found a purchase Google still holds as pending.
  StreamSubscription<void>? _pendingNotices;

  /// Background Play recovery met a purchase whose order is closed.
  StreamSubscription<void>? _closedNotices;

  /// Background Play recovery met a live purchase a test server refused.
  StreamSubscription<void>? _liveRefusedNotices;

  ScrollController get _scroll =>
      _tab == _Tab.history ? _historyScroll : _ordersScroll!;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _pendingNotices ??= context.read<WalletBloc>().pendingNotices.listen((_) {
      if (!mounted) return;
      AppToast.show(
        context,
        appText.walletPurchasePending,
        type: AppToastType.info,
      );
    });
    _closedNotices ??= context.read<WalletBloc>().closedNotices.listen((_) {
      if (!mounted) return;
      AppToast.show(
        context,
        appText.walletPurchasePlayOrderClosed,
        type: AppToastType.error,
      );
    });
    _liveRefusedNotices ??= context
        .read<WalletBloc>()
        .liveRefusedNotices
        .listen((_) {
          if (!mounted) return;
          AppToast.show(
            context,
            appText.walletPurchasePlayLiveRefused,
            type: AppToastType.error,
          );
        });
  }

  @override
  void dispose() {
    _pendingNotices?.cancel();
    _closedNotices?.cancel();
    _liveRefusedNotices?.cancel();
    _historyScroll.dispose();
    _ordersScroll?.dispose();
    super.dispose();
  }

  void _selectTab(_Tab tab) {
    if (tab == _tab) return;
    // Orders opened for the first time starts at the offset History is at, so
    // the tab switch stays where it was. Later it comes back at its own saved
    // offset (the page storage key).
    final offset = _historyScroll.hasClients ? _historyScroll.offset : 0.0;
    setState(() {
      _tab = tab;
      _ordersScroll ??= ScrollController(initialScrollOffset: offset);
    });
    // The first page of Orders loads on its first open.
    if (tab == _Tab.orders) {
      context.read<WalletBloc>().add(const WalletOrdersOpened());
    }
  }

  Future<void> _buy(
    BuildContext context,
    CoinPackage package,
    WalletSummary? summary,
    PlayCheckout? play,
  ) async {
    final purchase = context.read<PurchaseBloc>();
    // No Play price: the dialog says so below; ask Play again.
    if (play != null && play.priceOf(package) == null) {
      context.read<WalletBloc>().add(const WalletPlayPricesRequested());
    }
    final yes = await confirmCoinPack(
      context,
      package,
      testMode: summary?.payments.isTestMode ?? false,
      play: play,
    );
    if (yes) {
      _buyingId = package.id;
      purchase.add(
        PurchaseRequested(
          package,
          platform: summary?.payments.platform,
          playBilling: summary?.payments.playBillingEnabled ?? false,
          alternativeBilling: summary?.payments.alternativeBilling ?? false,
        ),
      );
    }
  }

  void _onPurchaseState(BuildContext context, PurchaseState state) {
    final notice = purchaseNotice(appText, state);
    if (notice == null) return;
    AppToast.show(context, notice.text, type: notice.type);
    final wallet = context.read<WalletBloc>();
    switch (state) {
      case PurchaseSucceeded(:final balance):
        if (balance != null) wallet.add(WalletBalanceApplied(balance));
        // Packages reload too: a first purchase removes the Welcome plan.
        wallet.add(
          WalletRefreshRequested(
            includeSummary: balance == null,
            includePackages: true,
          ),
        );
      case PurchasePending():
        wallet.add(const WalletRefreshRequested());
      // PurchaseRecovering: the purchase bloc already asked the app's Play
      // recovery to restore the purchase Play holds.
      default:
        break;
    }
    context.read<PurchaseBloc>().add(const PurchaseAcknowledged());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    // System Back waits while a purchase is running or being verified.
    return BlocSelector<PurchaseBloc, PurchaseState, bool>(
      selector: (state) => state is PurchaseInProgress,
      builder: (context, purchasing) => BusyBackGuard(
        busy: purchasing,
        child: Scaffold(
          appBar: AppBar(
            leading: IconButton(
              tooltip: l10n.commonActionBack,
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: () =>
                  context.canPop() ? context.pop() : context.go(AppRoutes.home),
            ),
            title: Text(l10n.walletScreenTitle),
          ),
          body: SafeArea(
            top: false,
            child: BlocListener<PurchaseBloc, PurchaseState>(
              listener: _onPurchaseState,
              child: BlocBuilder<WalletBloc, WalletState>(
                builder: (context, state) => _body(context, state),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, WalletState walletState) {
    final l10n = appText;
    final wallet = context.read<WalletBloc>();
    // Before the first load starts the page is the loading page.
    final state = walletState is WalletReady
        ? walletState
        : const WalletReady.loading();
    final summary = switch (state.summary) {
      SectionLoaded<WalletSummary>(:final data) => data,
      _ => null,
    };
    final history = _tab == _Tab.history;
    final view = history ? state.transactions : state.orders;
    final slivers = history
        ? HistorySection<WalletTransaction>(
            history: state.transactions,
            itemBuilder: (context, item) => TransactionTile(entry: item),
            idOf: (item) => 'tx-${item.id}',
            placeholders: WalletPlaceholders.transactions(4),
            emptyIcon: Icons.receipt_long_outlined,
            emptyTitle: l10n.walletHistoryEmptyTitle,
            emptyMessage: l10n.walletHistoryEmptyMessage,
            unavailableTitle: l10n.walletHistoryUnavailableTitle,
            onRetry: () => wallet.add(const WalletTransactionsRetried()),
            onRetryMore: () =>
                wallet.add(const WalletMoreTransactionsRetried()),
          ).slivers(context)
        : HistorySection<CoinOrder>(
            history: state.orders,
            itemBuilder: (context, item) => OrderTile(order: item),
            idOf: (item) => 'order-${item.id}',
            placeholders: WalletPlaceholders.orders(4),
            emptyIcon: Icons.payments_outlined,
            emptyTitle: l10n.walletOrdersEmptyTitle,
            emptyMessage: l10n.walletOrdersEmptyMessage,
            unavailableTitle: l10n.walletOrdersUnavailableTitle,
            onRetry: () => wallet.add(const WalletOrdersRetried()),
            onRetryMore: () => wallet.add(const WalletMoreOrdersRetried()),
          ).slivers(context);
    return LoadMoreTrigger(
      controller: _scroll,
      enabled: view.canLoadMore,
      itemCount: view.items.length,
      onLoadMore: () => wallet.add(
        history
            ? const WalletMoreTransactionsRequested()
            : const WalletMoreOrdersRequested(),
      ),
      child: PageSliverScroll(
        controller: _scroll,
        storageKey: PageStorageKey<String>(
          history ? 'wallet-history' : 'wallet-orders',
        ),
        onRefresh: () {
          final done = Completer<void>();
          wallet.add(WalletRefreshRequested(includePackages: true, done: done));
          return done.future;
        },
        header: [
          PageHeading(
            eyebrow: l10n.walletScreenEyebrow,
            title: l10n.walletScreenTitle,
            // No provider is named while purchases are unknown or closed.
            subtitle: summary == null || !_canBuy(summary)
                ? l10n.walletScreenSubtitleNeutral
                : _usesPlay(summary)
                ? l10n.walletScreenSubtitlePlay
                : l10n.walletScreenSubtitle,
          ),
          state.summary is SectionLoading<WalletSummary>
              ? const PageSkeleton(
                  child: BalancePill(balance: WalletPlaceholders.balance),
                )
              : BalancePill(balance: summary?.balance),
          ..._availability(context, state, summary),
          const SizedBox(height: 20),
          Semantics(
            header: true,
            child: Text(
              l10n.walletPacksHeading,
              style: Styles.quicksand18Bold.copyWith(
                color: AppColors.of(context).textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 10),
          ..._packs(context, state, summary),
          const SizedBox(height: 15),
          _checkoutNote(context, summary),
          const SizedBox(height: 18),
          LuvzyTabs<_Tab>(
            items: [
              LuvzyTab(
                value: _Tab.history,
                icon: Icons.receipt_long_outlined,
                label: l10n.walletHistoryHeading,
              ),
              LuvzyTab(
                value: _Tab.orders,
                icon: Icons.payments_outlined,
                label: l10n.walletOrdersHeading,
              ),
            ],
            selected: _tab,
            onSelected: _selectTab,
          ),
          const SizedBox(height: 12),
        ],
        body: (context, width) => [
          ...slivers,
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: 15),
              child: StateNote(
                icon: Icons.shield_outlined,
                title: l10n.walletCoinsInfoTitle,
                message: l10n.walletCoinsInfoMessage,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Coins are bought through Google Play here.
  bool _usesPlay(WalletSummary? summary) =>
      summary?.payments.usesPlay(
        clientPlatform: clientPlatformName(),
        playSupported: widget.playSupported,
      ) ??
      isPlayPurchase(
        platform: clientPlatformName(),
        playSupported: widget.playSupported,
        playBilling: widget.playExpected,
      );

  /// Purchases are open: Play on Android when the server sells through it,
  /// or the Razorpay lock and the server both allow it.
  bool _canBuy(WalletSummary? summary) =>
      summary != null &&
      summary.payments.canPurchase(
        checkoutEnabled: checkoutEnabled,
        clientPlatform: clientPlatformName(),
        playSupported: widget.playSupported,
      );

  /// The balance failed, or purchases are unavailable.
  List<Widget> _availability(
    BuildContext context,
    WalletReady state,
    WalletSummary? summary,
  ) {
    final l10n = appText;
    final loaded = state.summary;
    if (loaded is SectionFailed<WalletSummary>) {
      return [
        const SizedBox(height: 12),
        ErrorNote(
          title: l10n.walletUnavailableTitle,
          message: l10n.failureMessage(loaded.failure),
          onRetry: () =>
              context.read<WalletBloc>().add(const WalletSummaryRetried()),
        ),
      ];
    }
    if (summary == null) return const [];
    if (!_canBuy(summary)) {
      return [
        const SizedBox(height: 12),
        StateNote(
          icon: Icons.lock_outline,
          title: l10n.walletPurchasesUnavailableTitle,
          message: !checkoutEnabled || summary.payments.isPlatformBlocked
              ? l10n.walletPurchasesNotInAppMessage
              : l10n.walletPurchasesUnavailableMessage,
        ),
      ];
    }
    return const [];
  }

  List<Widget> _packs(
    BuildContext context,
    WalletReady state,
    WalletSummary? summary,
  ) {
    final l10n = appText;
    final wallet = context.read<WalletBloc>();
    final purchase = context.watch<PurchaseBloc>().state;
    final busy = purchase is PurchaseInProgress;
    final unavailable = !_canBuy(summary);
    switch (state.packages) {
      case SectionLoading():
        return const [CoinPackGridSkeleton()];
      case SectionFailed(:final failure):
        return [
          ErrorNote(
            title: l10n.walletPacksUnavailableTitle,
            message: l10n.failureMessage(failure),
            onRetry: () => wallet.add(const WalletPackagesRetried()),
          ),
        ];
      case SectionLoaded(:final data):
        if (data.isEmpty) {
          return [
            EmptyState(
              icon: Icons.monetization_on_outlined,
              title: l10n.walletPacksEmptyTitle,
              message: l10n.walletPacksEmptyMessage,
            ),
          ];
        }
        final play = _usesPlay(summary)
            ? PlayCheckout(state.playProducts ?? const {})
            : null;
        return [
          CoinPackGrid(
            packages: data,
            busyId: busy ? _buyingId : null,
            playProducts: play?.products,
            // Only a pack Play answered without is unsold; while the prices
            // are unknown a tap says so and asks again.
            disableUnsold: state.playProducts != null,
            onBuy: busy || unavailable
                ? null
                : (package) => _buy(context, package, summary, play),
          ),
        ];
    }
  }

  Widget _checkoutNote(BuildContext context, WalletSummary? summary) {
    final l10n = appText;
    final purchase = context.watch<PurchaseBloc>().state;
    if (purchase is PurchaseInProgress) {
      return Semantics(
        liveRegion: true,
        child: StateNote(
          icon: Icons.hourglass_top,
          title: l10n.walletConfirmingTitle,
          message: _usesPlay(summary)
              ? l10n.walletConfirmingMessagePlay
              : l10n.walletConfirmingMessage,
        ),
      );
    }
    // Who handles payments is not known yet, or purchases are closed (the
    // availability note explains): name no provider.
    if (summary == null || !_canBuy(summary)) return const SizedBox.shrink();
    if (_usesPlay(summary)) {
      return StateNote(
        icon: Icons.info_outline,
        title: l10n.walletCheckoutPlayTitle,
        message: l10n.walletCheckoutPlayMessage,
      );
    }
    final test = summary.payments.isTestMode;
    return StateNote(
      icon: Icons.info_outline,
      title: test
          ? l10n.walletCheckoutTestTitle
          : l10n.walletCheckoutSecureTitle,
      message: test
          ? l10n.walletCheckoutTestMessage
          : l10n.walletCheckoutSecureMessage,
    );
  }
}
