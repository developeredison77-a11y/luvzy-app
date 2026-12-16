import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/widgets/empty_state.dart';
import '../../../../../shared/widgets/entrance_animation.dart';
import '../../../../../shared/widgets/error_note.dart';
import '../../../../../shared/widgets/pagination/pagination_footer.dart';
import '../../../../../shared/widgets/page_skeleton.dart';
import '../bloc/wallet_state.dart';

/// The slivers of one paged list (coin ledger or purchase history) with
/// loading, empty, error-with-retry and infinite-scroll states. The page
/// puts them in its scroll view; asking for the next page is the page's
/// `LoadMoreTrigger`, so there is no button here.
class HistorySection<T> {
  const HistorySection({
    required this.history,
    required this.itemBuilder,
    required this.idOf,
    required this.emptyIcon,
    required this.emptyTitle,
    required this.emptyMessage,
    required this.unavailableTitle,
    required this.placeholders,
    required this.onRetry,
    required this.onRetryMore,
  });

  final HistoryView<T> history;
  final Widget Function(BuildContext context, T item) itemBuilder;

  /// Stable id of an item, so a row animates in only the first time.
  final Object Function(T item) idOf;
  final IconData emptyIcon;
  final String emptyTitle;
  final String emptyMessage;
  final String unavailableTitle;

  /// Layout-only items the loading skeleton draws with [itemBuilder].
  final List<T> placeholders;

  /// Try the first page again.
  final VoidCallback onRetry;

  /// Try the next page again.
  final VoidCallback onRetryMore;

  /// The real rows of placeholder items, painted as bones.
  Widget _skeleton(BuildContext context, int count) => PageSkeleton(
    child: Column(
      children: [
        for (final item in placeholders.take(count))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: itemBuilder(context, item),
          ),
      ],
    ),
  );

  List<Widget> slivers(BuildContext context) {
    final l10n = appText;
    final failure = history.failure;
    Widget box(Widget child) => SliverToBoxAdapter(child: child);
    if (history.loading) {
      return [box(_skeleton(context, 4))];
    }
    if (failure != null) {
      return [
        box(
          ErrorNote(
            title: unavailableTitle,
            message: l10n.failureMessage(failure),
            onRetry: onRetry,
          ),
        ),
      ];
    }
    if (history.isEmpty) {
      return [
        box(
          EmptyState(icon: emptyIcon, title: emptyTitle, message: emptyMessage),
        ),
      ];
    }
    final items = history.items;
    final indexById = <Object, int>{
      for (var i = 0; i < items.length; i++) idOf(items[i]): i,
    };
    return [
      SliverList.builder(
        itemCount: items.length,
        findChildIndexCallback: (key) =>
            key is ValueKey<Object> ? indexById[key.value] : null,
        itemBuilder: (context, index) => EntranceAnimation(
          id: idOf(items[index]),
          index: index,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: itemBuilder(context, items[index]),
          ),
        ),
      ),
      SliverPaginationFooter(
        hasMore: history.hasMore,
        loading: history.loadingMore,
        failure: history.moreFailure,
        onRetry: onRetryMore,
        skeleton: _skeleton(context, 2),
      ),
    ];
  }
}
