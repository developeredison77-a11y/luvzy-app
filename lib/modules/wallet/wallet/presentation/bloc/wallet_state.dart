import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/coin_order.dart';
import '../../../domain/entities/coin_package.dart';
import '../../../domain/entities/paged_result.dart';
import '../../../domain/entities/wallet_summary.dart';
import '../../../domain/entities/wallet_transaction.dart';

/// A part of the page that loads on its own: loading, loaded or failed.
sealed class WalletSection<T> extends Equatable {
  const WalletSection();

  @override
  List<Object?> get props => [];
}

final class SectionLoading<T> extends WalletSection<T> {
  const SectionLoading();
}

final class SectionLoaded<T> extends WalletSection<T> {
  const SectionLoaded(this.data);

  final T data;

  @override
  List<Object?> get props => [data];
}

final class SectionFailed<T> extends WalletSection<T> {
  const SectionFailed(this.failure);

  final Failure failure;

  @override
  List<Object?> get props => [failure];
}

/// A paged history (coin ledger, purchases).
class HistoryView<T> extends Equatable {
  const HistoryView({
    this.items = const [],
    this.page = const PageInfo(currentPage: 0, lastPage: 1),
    this.loading = false,
    this.loadingMore = false,
    this.failure,
  });

  final List<T> items;
  final PageInfo page;

  /// The first page is loading and there is nothing to show yet.
  final bool loading;
  final bool loadingMore;

  /// The latest failed load; the items already shown stay.
  final Failure? failure;

  bool get hasMore => page.hasMore;
  bool get isEmpty => !loading && failure == null && items.isEmpty;

  @override
  List<Object?> get props => [items, page, loading, loadingMore, failure];
}

sealed class WalletState extends Equatable {
  const WalletState();

  @override
  List<Object?> get props => [];
}

final class WalletInitial extends WalletState {
  const WalletInitial();
}

/// The wallet page: balance, packs, ledger and purchases, each loading on
/// its own.
final class WalletReady extends WalletState {
  const WalletReady({
    required this.summary,
    required this.packages,
    required this.transactions,
    required this.orders,
  });

  const WalletReady.loading()
    : summary = const SectionLoading(),
      packages = const SectionLoading(),
      transactions = const HistoryView(loading: true),
      orders = const HistoryView(loading: true);

  final WalletSection<WalletSummary> summary;
  final WalletSection<List<CoinPackage>> packages;
  final HistoryView<WalletTransaction> transactions;
  final HistoryView<CoinOrder> orders;

  @override
  List<Object?> get props => [summary, packages, transactions, orders];
}
