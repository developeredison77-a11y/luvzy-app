import 'package:flutter/material.dart';

import '../../../../core/errors/failure.dart';
import '../../../../core/text/text.dart';
import '../../../../shared/style/app_colors.dart';
import '../../../../shared/style/palette.dart';
import '../../../../shared/style/text_styles.dart';
import '../../../../shared/widgets/gradient_button.dart';

/// "Showing 24 of 60", Load more, and the reason the last page failed with a
/// retry.
class LoadMoreFooter extends StatelessWidget {
  const LoadMoreFooter({
    required this.shown,
    required this.total,
    required this.hasMore,
    required this.loadingMore,
    required this.failure,
    required this.onLoadMore,
    super.key,
  });

  final int shown;
  final int total;
  final bool hasMore;
  final bool loadingMore;
  final Failure? failure;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final failure = this.failure;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
        if (hasMore) ...[
          Text(
            l10n.discoveryListShowing(shown, total),
            textAlign: TextAlign.center,
            style: Styles.quicksand12.copyWith(
              color: AppColors.of(context).textMuted,
            ),
          ),
          const SizedBox(height: 8),
          AppOutlineButton(
            label: loadingMore
                ? l10n.commonLoading
                : failure != null
                ? l10n.discoveryListTryAgain
                : l10n.commonLoadMore,
            onPressed: loadingMore ? null : onLoadMore,
          ),
        ],
      ],
    );
  }
}
