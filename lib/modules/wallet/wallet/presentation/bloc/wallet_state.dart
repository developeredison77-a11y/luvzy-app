import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/coin_order.dart';
import '../../../domain/entities/coin_package.dart';
import '../../../domain/entities/wallet_summary.dart';
import '../../../domain/entities/wallet_transaction.dart';
import '../../../domain/services/play_billing.dart';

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
    this.loading = false,
    this.loadingMore = false,
    this.hasMore = false,
    this.failure,
    this.moreFailure,
  });

  final List<T> items;

  /// The first page is loading (or not asked for yet) and there is nothing
  /// to show.
  final bool loading;
  final bool loadingMore;
  final bool hasMore;

  /// The first page failed; there are no rows.
  final Failure? failure;

  /// The next page failed; the rows already shown stay.
  final Failure? moreFailure;

  bool get isEmpty => !loading && failure == null && items.isEmpty;

  /// Whether scrolling near the end may ask for the next page.
  bool get canLoadMore =>
      !loading && hasMore && !loadingMore && moreFailure == null;

  @override
  List<Object?> get props => [
    items,
    loading,
    loadingMore,
    hasMore,
    failure,
    moreFailure,
  ];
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
    this.playProducts,
  });

  const WalletReady.loading()
    : summary = const SectionLoading(),
      packages = const SectionLoading(),
      transactions = const HistoryView(loading: true),
      orders = const HistoryView(loading: true),
      playProducts = null;

  final WalletSection<WalletSummary> summary;
  final WalletSection<List<CoinPackage>> packages;
  final HistoryView<WalletTransaction> transactions;
  final HistoryView<CoinOrder> orders;

  /// The Play products (localized prices) of the packs, by product id, once
  /// asked from Play. Null: not known (not asked, not on Android, Play did
  /// not answer), so the packs show their server price. A pack whose product
  /// is missing from a known map cannot be bought through Play.
  final Map<String, PlayProduct>? playProducts;

  @override
  List<Object?> get props => [
    summary,
    packages,
    transactions,
    orders,
    playProducts,
  ];
}
