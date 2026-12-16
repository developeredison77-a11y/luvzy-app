import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/navigation/app_routes.dart';
import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/empty_state.dart';
import '../../../../../shared/widgets/entrance_animation.dart';
import '../../../../../shared/widgets/error_note.dart';
import '../../../../../shared/widgets/page_failure.dart';
import '../../../../../shared/widgets/page_skeleton.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../../../shared/widgets/page_sliver_scroll.dart';
import '../../../../../shared/widgets/pagination/load_more_trigger.dart';
import '../../../../../shared/widgets/pagination/pagination_footer.dart';
import '../bloc/ratings_bloc.dart';
import '../bloc/ratings_event.dart';
import '../../../domain/entities/host_rating.dart';
import '../bloc/ratings_state.dart';
import '../widgets/rating_tile.dart';
import '../widgets/ratings_placeholders.dart';
import '../widgets/ratings_summary_card.dart';

/// The ratings members gave a host: the average, how many ratings and how
/// they spread over 1-5 stars, then every rating newest first. Hosts only.
class RatingsPage extends StatefulWidget {
  const RatingsPage({super.key});

  @override
  State<RatingsPage> createState() => _RatingsPageState();
}

class _RatingsPageState extends State<RatingsPage> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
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
        title: Text(l10n.ratingsTitle),
      ),
      body: SafeArea(
        top: false,
        child: BlocBuilder<RatingsBloc, RatingsState>(
          builder: (context, state) {
            final bloc = context.read<RatingsBloc>();
            final loaded = state is RatingsLoaded ? state : null;
            return LoadMoreTrigger(
              controller: _scroll,
              enabled: loaded?.canLoadMore ?? false,
              itemCount: loaded?.items.length ?? 0,
              onLoadMore: () => bloc.add(const RatingsMoreRequested()),
              child: PageSliverScroll(
                controller: _scroll,
                onRefresh: () {
                  final done = Completer<void>();
                  bloc.add(RatingsRefreshRequested(done: done));
                  return done.future;
                },
                header: [
                  PageHeading(
                    eyebrow: l10n.ratingsEyebrow,
                    title: l10n.ratingsTitle,
                    subtitle: l10n.ratingsSubtitle,
                  ),
                  ..._header(context, state),
                ],
                body: (context, width) =>
                    loaded == null ? const [] : _list(context, loaded),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _historyHeading(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Semantics(
      header: true,
      child: Text(
        appText.ratingsHistoryHeading,
        style: Styles.quicksand17Bold.copyWith(
          color: AppColors.of(context).textPrimary,
        ),
      ),
    ),
  );

  /// One rating row: what the loaded list and the skeleton both draw.
  Widget _row(HostRating rating, {Key? key}) => Padding(
    key: key,
    padding: const EdgeInsets.only(bottom: 8),
    child: RatingTile(rating: rating),
  );

  /// [count] real rows of placeholder ratings, painted as bones.
  Widget _rows(int count) => PageSkeleton(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < count; i++) _row(RatingsPlaceholders.rating(i)),
      ],
    ),
  );

  List<Widget> _header(BuildContext context, RatingsState state) {
    final l10n = appText;
    switch (state) {
      case RatingsInitial() || RatingsLoading():
        return [
          PageSkeleton(
            child: RatingsSummaryCard(summary: RatingsPlaceholders.summary),
          ),
          const SizedBox(height: 20),
          _historyHeading(context),
          _rows(4),
        ];
      case final RatingsFailure failed:
        if (failed.notHost) {
          return [
            StateNote(
              icon: Icons.info_outline,
              title: l10n.ratingsHostsOnlyTitle,
              message: l10n.ratingsHostsOnlyMessage,
            ),
          ];
        }
        return [
          PageFailure(
            title: l10n.ratingsUnavailableTitle,
            failure: failed.failure,
            onRetry: () =>
                context.read<RatingsBloc>().add(const RatingsRetried()),
          ),
        ];
      case final RatingsLoaded loaded:
        return [
          RatingsSummaryCard(summary: loaded.summary),
          if (loaded.items.isNotEmpty) ...[
            const SizedBox(height: 20),
            _historyHeading(context),
          ] else
            const SizedBox(height: 4),
        ];
    }
  }

  List<Widget> _list(BuildContext context, RatingsLoaded state) {
    final l10n = appText;
    final bloc = context.read<RatingsBloc>();
    if (state.items.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: EmptyState(
            icon: Icons.star_outline_rounded,
            title: l10n.ratingsEmptyTitle,
            message: l10n.ratingsEmptyMessage,
          ),
        ),
      ];
    }
    return [
      SliverList.builder(
        itemCount: state.items.length,
        itemBuilder: (context, i) {
          final rating = state.items[i];
          return EntranceAnimation(
            id: rating.callId,
            index: i,
            child: _row(rating, key: ValueKey('rating-${rating.callId}')),
          );
        },
      ),
      SliverPaginationFooter(
        hasMore: state.hasMore,
        loading: state.loadingMore,
        failure: state.moreFailure,
        onRetry: () => bloc.add(const RatingsMoreRetried()),
        skeleton: _rows(2),
      ),
    ];
  }
}
