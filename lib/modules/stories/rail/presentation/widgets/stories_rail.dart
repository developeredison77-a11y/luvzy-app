import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/navigation/app_routes.dart';
import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/error_note.dart';
import '../../../../../shared/widgets/luvzy_tabs.dart';
import '../../../../../shared/widgets/page_skeleton.dart';
import '../../../domain/entities/stories_page.dart';
import '../../../domain/entities/story_group.dart';
import '../bloc/stories_rail_bloc.dart';
import '../bloc/stories_rail_event.dart';
import '../bloc/stories_rail_state.dart';
import 'stories_empty_view.dart';
import 'story_ring_tile.dart';

/// How the rail looks. Logic, states and events are the same in both.
enum StoriesRailLook {
  /// Chips and a ring list (girl home, default).
  standard,

  /// Large title, two-segment control and a compact empty row (boy home).
  segmented,
}

/// Stories strip of the home page, the Facebook / Instagram way: Add story
/// (straight to the gallery), the member's own live story, then everyone
/// else's. Needs a [StoriesRailBloc] above it. Website: home stories strip.
class StoriesRail extends StatefulWidget {
  const StoriesRail({
    required this.ownName,
    this.ownPhotoUrl,
    this.look = StoriesRailLook.standard,
    this.placeholder = false,
    this.boneColor,
    super.key,
  });

  /// Draws the loading rail whatever the Bloc holds, without reading it: for
  /// a page skeleton that draws the whole page (the rail then draws as bones
  /// with the page).
  final bool placeholder;

  /// The bone color of the rail's own loading view (see [PageSkeleton]).
  final Color? boneColor;

  final StoriesRailLook look;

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

  /// Add story: straight to the gallery (the create page opens it).
  Future<void> _onAdd(StoriesRailLoaded state) async {
    if (!state.settings.usable) {
      AppToast.info(context, appText.storiesAddUnavailable);
      return;
    }
    await context.push(AppRoutes.createStory);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final segmented = widget.look == StoriesRailLook.segmented;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          appText.storiesSectionTitle,
          style: segmented ? Styles.quicksand24Bold : Styles.quicksand18Bold,
        ),
        Text(
          appText.storiesSectionSubtitle,
          style: (segmented ? Styles.quicksand13 : Styles.quicksand11).copyWith(
            color: colors.textMuted,
          ),
        ),
        SizedBox(height: segmented ? 12 : 11),
        if (widget.placeholder) ...[
          _chipRow(context, StoryFilter.all),
          _loadingStrip(context),
        ] else ...[
          BlocBuilder<StoriesRailBloc, StoriesRailState>(
            buildWhen: (a, b) => _filterOf(a) != _filterOf(b),
            builder: (context, state) {
              // Initial is the loading view before the first load.
              final selected =
                  _filterOf(state) ??
                  (state is StoriesRailInitial ? StoryFilter.all : null);
              return selected == null
                  ? const SizedBox.shrink()
                  : _chipRow(context, selected);
            },
          ),
          BlocBuilder<StoriesRailBloc, StoriesRailState>(
            builder: (context, state) => switch (state) {
              StoriesRailInitial() ||
              StoriesRailLoading() => _loadingStrip(context),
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
      ],
    );
  }

  /// The strip while it loads: the real strip with placeholder members and
  /// the real note line, drawn as bones (as tall as the loaded rail, so the
  /// page does not jump when the stories arrive).
  Widget _loadingStrip(BuildContext context) {
    final colors = AppColors.of(context);
    final strip = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 100,
          child: ListView(
            scrollDirection: Axis.horizontal,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              StoryRingTile(
                label: appText.storiesTileAdd,
                memberName: widget.ownName,
                viewed: true,
                addBadge: true,
                onTap: _none,
              ),
              for (final name in _placeholderNames)
                StoryRingTile(
                  label: name,
                  memberName: name,
                  segments: 1,
                  onTap: _none,
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Text(
          appText.storiesSectionReviewNote,
          style: Styles.quicksand11.copyWith(color: colors.textDim),
        ),
      ],
    );
    if (inPageSkeleton(context)) return strip;
    return PageSkeleton(boneColor: widget.boneColor, child: strip);
  }

  static void _none() {}

  /// Layout-only names for the loading strip's tiles.
  static const _placeholderNames = [
    'Ananya',
    'Mira',
    'Zoya',
    'Diya',
    'Kavya',
    'Naina',
  ];

  static StoryFilter? _filterOf(StoriesRailState state) => switch (state) {
    StoriesRailLoading(:final filter) => filter,
    StoriesRailLoaded(:final filter) => filter,
    _ => null,
  };

  Widget _chipRow(BuildContext context, StoryFilter selected) => Padding(
    padding: EdgeInsets.only(
      bottom: widget.look == StoriesRailLook.segmented ? 12 : 10,
    ),
    child: LuvzyTabs<StoryFilter>(
      items: [
        LuvzyTab(value: StoryFilter.all, label: appText.storiesFilterAll),
        LuvzyTab(
          value: StoryFilter.following,
          label: appText.storiesFilterFavourites,
        ),
      ],
      selected: selected,
      onSelected: (filter) =>
          context.read<StoriesRailBloc>().add(StoriesRailFilterChanged(filter)),
    ),
  );

  /// The member's own live stories as the rail shows them: under All only.
  /// Favourites lists favourite members, never the member themself.
  static StoryGroup? _shownOwn(StoriesRailLoaded state) =>
      state.filter == StoryFilter.following ? null : state.own;

  /// Add story first (only while today's upload cap has room), then the
  /// member's own live story when there is one.
  List<Widget> _ownTiles(StoriesRailLoaded state) {
    final own = _shownOwn(state);
    return [
      if (state.settings.canAddToday)
        StoryRingTile(
          label: appText.storiesTileAdd,
          memberName: widget.ownName,
          photoUrl: widget.ownPhotoUrl,
          viewed: true,
          addBadge: true,
          onTap: () => _onAdd(state),
        ),
      if (own != null)
        StoryRingTile(
          label: appText.storiesTileYours,
          memberName: widget.ownName,
          photoUrl: widget.ownPhotoUrl,
          segments: own.stories.length,
          // Played oldest first, like everyone else's stories.
          onTap: () =>
              context.push(AppRoutes.storyViewerFor(own.stories.first.id)),
        ),
    ];
  }

  /// No stories to show (All or Favourites): the folder illustration with
  /// "No Stories Yet", next to Add story when the member can still add one.
  Widget _emptyResult(BuildContext context, StoriesRailLoaded state) {
    final tiles = _ownTiles(state);
    final view = StoriesEmptyView(message: appText.storiesSectionEmpty);
    if (tiles.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Center(child: view),
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...tiles,
          Container(
            width: 1,
            margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
            color: AppColors.of(context).divider,
          ),
          Expanded(child: Center(child: view)),
        ],
      ),
    );
  }

  /// Segmented look with no stories: own tile, a divider and the note.
  Widget _compactEmpty(
    BuildContext context,
    StoriesRailLoaded state,
    String note,
  ) {
    final colors = AppColors.of(context);
    final tiles = _ownTiles(state);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...tiles,
          // No divider when there is no tile (today's upload cap used up).
          if (tiles.isNotEmpty)
            Container(
              width: 1,
              margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
              color: colors.divider,
            ),
          Expanded(
            child: Center(
              child: Text(
                note,
                textAlign: TextAlign.center,
                style: Styles.quicksand14.copyWith(color: colors.textPrimary),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _loaded(BuildContext context, StoriesRailLoaded state) {
    final colors = AppColors.of(context);
    final groups = state.groups;
    final failure = state.feedFailure;
    // The member's own story counts as a story: no "No Stories Yet" then.
    final empty = groups.isEmpty && _shownOwn(state) == null;
    // An empty result (not a refusal or an error): the illustrated state.
    if (empty && !state.profileIncomplete && failure == null) {
      return _emptyResult(context, state);
    }
    final note = state.profileIncomplete
        ? appText.storiesSectionProfileIncomplete
        : failure != null
        ? appText.failureMessage(failure)
        : appText.storiesSectionReviewNote;
    if (widget.look == StoriesRailLook.segmented && empty) {
      return _compactEmpty(context, state, note);
    }
    final ownTiles = _ownTiles(state);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 100,
          child: ListView.builder(
            controller: _scroll,
            scrollDirection: Axis.horizontal,
            itemCount: groups.length + ownTiles.length,
            itemBuilder: (context, index) {
              if (index < ownTiles.length) {
                return ownTiles[index];
              }
              final group = groups[index - ownTiles.length];
              return StoryRingTile(
                label: group.author.name,
                memberName: group.author.name,
                photoUrl: group.author.photoUrl,
                viewed: group.viewed,
                segments: group.stories.length,
                // Like Instagram: carry on from the first story not seen.
                onTap: () => context.push(
                  AppRoutes.storyViewerFor(group.firstUnseen.id),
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
