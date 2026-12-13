import 'package:flutter/material.dart';

import '../../../core/errors/failure.dart';
import '../../../core/text/text.dart';
import '../../style/app_colors.dart';
import '../../style/palette.dart';
import '../../style/text_styles.dart';
import '../gradient_button.dart';

/// What sits under a paged list: a skeleton while the next page loads, the
/// reason it failed with a retry, "Showing X of Y" while more remain, and
/// nothing at the end.
///
/// A failure wins over loading; loading wins over the idle state. Use
/// [SliverPaginationFooter] inside a [CustomScrollView].
class PaginationFooter extends StatelessWidget {
  const PaginationFooter({
    required this.hasMore,
    this.loading = false,
    this.failure,
    this.onRetry,
    this.skeleton,
    this.shown,
    this.total,
    super.key,
  });

  /// Whether more pages remain on the server.
  final bool hasMore;

  /// The next page is on its way.
  final bool loading;

  /// Why the last page failed, if it did.
  final Failure? failure;
  final VoidCallback? onRetry;

  /// Placeholder rows shown while loading; a small spinner when null.
  final Widget? skeleton;

  /// "Showing [shown] of [total]" appears only when both are given.
  final int? shown;
  final int? total;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final failure = this.failure;
    final shown = this.shown;
    final total = this.total;
    final Widget content;
    if (failure != null) {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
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
          AppOutlineButton(
            label: l10n.discoveryListTryAgain,
            onPressed: onRetry,
          ),
        ],
      );
    } else if (loading) {
      content = Semantics(
        label: l10n.commonLoading,
        container: true,
        child: ExcludeSemantics(
          child: IgnorePointer(
            child:
                skeleton ??
                const Center(
                  child: SizedBox.square(
                    dimension: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
          ),
        ),
      );
    } else if (hasMore && shown != null && total != null) {
      content = Text(
        l10n.discoveryListShowing(shown, total),
        textAlign: TextAlign.center,
        style: Styles.quicksand12.copyWith(
          color: AppColors.of(context).textMuted,
        ),
      );
    } else {
      return const SizedBox.shrink();
    }
    return Padding(padding: const EdgeInsets.only(top: 12), child: content);
  }
}

/// [PaginationFooter] as a sliver.
class SliverPaginationFooter extends StatelessWidget {
  const SliverPaginationFooter({
    required this.hasMore,
    this.loading = false,
    this.failure,
    this.onRetry,
    this.skeleton,
    this.shown,
    this.total,
    super.key,
  });

  final bool hasMore;
  final bool loading;
  final Failure? failure;
  final VoidCallback? onRetry;
  final Widget? skeleton;
  final int? shown;
  final int? total;

  @override
  Widget build(BuildContext context) => SliverToBoxAdapter(
    child: PaginationFooter(
      hasMore: hasMore,
      loading: loading,
      failure: failure,
      onRetry: onRetry,
      skeleton: skeleton,
      shown: shown,
      total: total,
    ),
  );
}
