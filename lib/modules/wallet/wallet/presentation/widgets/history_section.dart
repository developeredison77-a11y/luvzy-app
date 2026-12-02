import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/empty_state.dart';
import '../../../../../shared/widgets/error_note.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/skeletons.dart';
import '../bloc/wallet_state.dart';

/// A heading and a paged list with loading, empty, error-with-retry and
/// load-more states, for the coin ledger and the purchase history.
class HistorySection<T> extends StatelessWidget {
  const HistorySection({
    required this.heading,
    required this.history,
    required this.itemBuilder,
    required this.emptyIcon,
    required this.emptyTitle,
    required this.emptyMessage,
    required this.unavailableTitle,
    required this.onRetry,
    required this.onLoadMore,
    super.key,
  });

  final String heading;
  final HistoryView<T> history;
  final Widget Function(BuildContext context, T item) itemBuilder;
  final IconData emptyIcon;
  final String emptyTitle;
  final String emptyMessage;
  final String unavailableTitle;
  final VoidCallback onRetry;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final failure = history.failure;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            heading,
            style: Styles.quicksand17Bold.copyWith(
              color: AppColors.of(context).textPrimary,
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (history.loading)
          const SkeletonList(count: 2, itemHeight: 56, radius: 18)
        else if (failure != null && history.items.isEmpty)
          ErrorNote(
            title: unavailableTitle,
            message: l10n.failureMessage(failure),
            onRetry: onRetry,
          )
        else if (history.isEmpty)
          EmptyState(icon: emptyIcon, title: emptyTitle, message: emptyMessage)
        else ...[
          for (final item in history.items)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: itemBuilder(context, item),
            ),
          if (failure != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  l10n.failureMessage(failure),
                  style: Styles.quicksand12.copyWith(color: Palette.danger),
                ),
              ),
            ),
          if (history.hasMore)
            AppOutlineButton(
              label: history.loadingMore
                  ? l10n.commonLoading
                  : l10n.commonLoadMore,
              onPressed: history.loadingMore ? null : onLoadMore,
            ),
        ],
      ],
    );
  }
}
