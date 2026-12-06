import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/navigation/app_routes.dart';
import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/error_note.dart';
import '../../../../../shared/widgets/skeletons.dart';
import '../../../domain/entities/stories_page.dart';
import '../bloc/stories_rail_bloc.dart';
import '../bloc/stories_rail_event.dart';
import '../bloc/stories_rail_state.dart';
import 'story_ring_tile.dart';

enum _OwnChoice { view, add }

/// Stories strip of the home page: the member's own tile, then everyone
/// else's. Needs a [StoriesRailBloc] above it. Website: home stories strip.
class StoriesRail extends StatefulWidget {
  const StoriesRail({required this.ownName, this.ownPhotoUrl, super.key});

  /// The signed-in member's name (initial when there is no photo).
  final String ownName;
  final String? ownPhotoUrl;

  /// The strip loads the next page this close to its end.
  static const loadMoreExtent = 160.0;

  @override
  State<StoriesRail> createState() => _StoriesRailState();
}

class _StoriesRailState extends State<StoriesRail> {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scroll.hasClients &&
        _scroll.position.extentAfter < StoriesRail.loadMoreExtent) {
      context.read<StoriesRailBloc>().add(const StoriesRailMoreRequested());
    }
  }

  Future<void> _onOwnTap(StoriesRailLoaded state) async {
    if (!state.settings.usable) {
      AppToast.info(context, appText.storiesAddUnavailable);
      return;
    }
    final own = state.own;
    if (own == null) {
      await context.push(AppRoutes.createStory);
      return;
    }
    final choice = await showModalBottomSheet<_OwnChoice>(
      context: context,
      backgroundColor: AppColors.of(context).surface,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.play_circle_outline),
              title: Text(appText.storiesOwnView),
              onTap: () => Navigator.pop(context, _OwnChoice.view),
            ),
            ListTile(
              leading: const Icon(Icons.add_photo_alternate_outlined),
              title: Text(appText.storiesOwnAddAnother),
              onTap: () => Navigator.pop(context, _OwnChoice.add),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    switch (choice) {
      case _OwnChoice.view:
        // Played oldest first, like everyone else's stories.
        await context.push(AppRoutes.storyViewerFor(own.stories.first.id));
      case _OwnChoice.add:
        await context.push(AppRoutes.createStory);
      case null:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(appText.storiesSectionTitle, style: Styles.quicksand18Bold),
        Text(
          appText.storiesSectionSubtitle,
          style: Styles.quicksand11.copyWith(color: colors.textMuted),
        ),
        const SizedBox(height: 11),
        BlocBuilder<StoriesRailBloc, StoriesRailState>(
          buildWhen: (a, b) => _filterOf(a) != _filterOf(b),
          builder: (context, state) => _chips(context, state),
        ),
        BlocBuilder<StoriesRailBloc, StoriesRailState>(
          builder: (context, state) => switch (state) {
            StoriesRailInitial() || StoriesRailLoading() => Semantics(
              label: appText.commonLoading,
              child: const LoadingSkeleton(height: 100, radius: 22),
            ),
            StoriesRailFailure(:final failure) => ErrorNote(
              title: appText.storiesSectionUnavailableTitle,
              message: appText.failureMessage(failure),
              onRetry: () => context.read<StoriesRailBloc>().add(
                const StoriesRailRetried(),
              ),
            ),
            final StoriesRailLoaded loaded => _loaded(context, loaded),
          },
        ),
      ],
    );
  }

  static StoryFilter? _filterOf(StoriesRailState state) => switch (state) {
    StoriesRailLoading(:final filter) => filter,
    StoriesRailLoaded(:final filter) => filter,
    _ => null,
  };

  Widget _chips(BuildContext context, StoriesRailState state) {
    final selected = _filterOf(state);
    if (selected == null) return const SizedBox.shrink();
    Widget chip(StoryFilter filter, String label) => Semantics(
      button: true,
      selected: selected == filter,
      child: ChoiceChip(
        label: Text(label),
        selected: selected == filter,
        onSelected: (_) => context.read<StoriesRailBloc>().add(
          StoriesRailFilterChanged(filter),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Wrap(
        spacing: 8,
        children: [
          chip(StoryFilter.all, appText.storiesFilterAll),
          chip(StoryFilter.following, appText.storiesFilterFollowing),
        ],
      ),
    );
  }

  Widget _loaded(BuildContext context, StoriesRailLoaded state) {
    final colors = AppColors.of(context);
    final groups = state.groups;
    final failure = state.feedFailure;
    final note = state.profileIncomplete
        ? appText.storiesSectionProfileIncomplete
        : failure != null
        ? appText.failureMessage(failure)
        : groups.isEmpty
        ? (state.filter == StoryFilter.following
              ? appText.storiesSectionEmptyFollowing
              : appText.storiesSectionEmpty)
        : appText.storiesSectionReviewNote;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 100,
          child: ListView.builder(
            controller: _scroll,
            scrollDirection: Axis.horizontal,
            itemCount: groups.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return StoryRingTile(
                  label: state.own == null
                      ? appText.storiesTileAdd
                      : appText.storiesTileYours,
                  memberName: widget.ownName,
                  photoUrl: widget.ownPhotoUrl,
                  onTap: () => _onOwnTap(state),
                );
              }
              final group = groups[index - 1];
              return StoryRingTile(
                label: group.author.name,
                memberName: group.author.name,
                photoUrl: group.author.photoUrl,
                viewed: group.viewed,
                onTap: () => context.push(
                  AppRoutes.storyViewerFor(group.stories.first.id),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 6),
        Text(note, style: Styles.quicksand11.copyWith(color: colors.textDim)),
      ],
    );
  }
}
