import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/navigation/app_routes.dart';
import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/busy_spinner.dart';
import '../../../../../shared/widgets/member_avatar.dart';
import '../../../../../shared/widgets/page_failure.dart';
import '../../../../../shared/widgets/pagination/load_more_trigger.dart';
import '../../../../../shared/widgets/pagination/pagination_footer.dart';
import '../../../domain/entities/story_viewer.dart';
import '../../../presentation/story_labels.dart';
import '../bloc/story_viewers_bloc.dart';
import '../bloc/story_viewers_event.dart';
import '../bloc/story_viewers_state.dart';

/// Bottom sheet listing who viewed the member's own story. Its
/// [StoryViewersBloc] comes from the caller.
class StoryViewersSheet extends StatelessWidget {
  const StoryViewersSheet({super.key});

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SizedBox(
      height: MediaQuery.sizeOf(context).height * .65,
      child: BlocBuilder<StoryViewersBloc, StoryViewersState>(
        builder: (context, state) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    appText.storiesViewersTitle,
                    style: Styles.quicksand17Bold,
                  ),
                  if (state is StoryViewersLoaded) ...[
                    const SizedBox(width: 10),
                    Text(
                      appText.storiesViewersCount(state.total),
                      key: const ValueKey('story-viewers-total'),
                      style: Styles.quicksand13.copyWith(
                        color: AppColors.of(context).textMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(child: _body(context, state)),
          ],
        ),
      ),
    ),
  );

  Widget _body(BuildContext context, StoryViewersState state) {
    if (state is StoryViewersFailure) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: PageFailure(
            scrollable: true,
            title: appText.storiesSectionUnavailableTitle,
            failure: state.failure,
            onRetry: () => context.read<StoryViewersBloc>().add(
              const StoryViewersRetried(),
            ),
          ),
        ),
      );
    }
    if (state is! StoryViewersLoaded) {
      return const Center(child: BusySpinner(size: 28, strokeWidth: 3));
    }
    if (state.items.isEmpty) {
      return Center(
        child: Text(
          appText.storiesViewersEmpty,
          key: const ValueKey('story-viewers-empty'),
          style: Styles.quicksand14.copyWith(
            color: AppColors.of(context).textMuted,
          ),
        ),
      );
    }
    return LoadMoreTrigger(
      enabled:
          state.hasMore && !state.loadingMore && state.loadMoreFailure == null,
      itemCount: state.items.length,
      onLoadMore: () => context.read<StoryViewersBloc>().add(
        const StoryViewersLoadMoreRequested(),
      ),
      child: ListView.builder(
        itemCount: state.items.length + 1,
        itemBuilder: (context, index) {
          if (index == state.items.length) {
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: PaginationFooter(
                hasMore: state.hasMore,
                loading: state.loadingMore,
                failure: state.loadMoreFailure,
                onRetry: () => context.read<StoryViewersBloc>().add(
                  const StoryViewersLoadMoreRequested(retry: true),
                ),
              ),
            );
          }
          return _ViewerTile(viewer: state.items[index]);
        },
      ),
    );
  }
}

class _ViewerTile extends StatelessWidget {
  const _ViewerTile({required this.viewer});

  final StoryViewer viewer;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: appText.storiesOpenProfile(viewer.name),
    child: ListTile(
      onTap: () =>
          context.push(AppRoutes.memberProfileFullFor(viewer.memberId)),
      key: ValueKey('story-viewer-${viewer.id}'),
      leading: MemberAvatar(
        name: viewer.name,
        photoUrl: viewer.photoUrl,
        size: 40,
      ),
      title: Text(viewer.name, style: Styles.quicksand14Bold),
      subtitle: Text(
        storyAgo(appText, viewer.viewedAt),
        style: Styles.quicksand12.copyWith(
          color: AppColors.of(context).textDim,
        ),
      ),
      trailing: viewer.reaction == null
          ? null
          : Text(viewer.reaction!, style: Styles.quicksand20),
    ),
  );
}
