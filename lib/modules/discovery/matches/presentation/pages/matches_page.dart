import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/empty_state.dart';
import '../../../../../shared/widgets/page_failure.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/luvzy_tabs.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../../../shared/widgets/page_sliver_scroll.dart';
import '../../../../../shared/widgets/pagination/load_more_trigger.dart';
import '../../../../../shared/widgets/pagination/pagination_footer.dart';
import '../../../../../shared/widgets/profile_card/profile_card.dart';
import '../../../../../shared/widgets/profile_card/profile_card_grid.dart';
import '../../../../../shared/widgets/profile_card/profile_card_skeleton.dart';
import '../../../../../shared/widgets/widget_memo.dart';
import '../../../domain/entities/explore.dart';
import '../../../domain/entities/member_profile.dart';
import '../../../domain/entities/profile_incomplete.dart';
import '../../../explore/presentation/bloc/explore_bloc.dart';
import '../../../explore/presentation/bloc/explore_event.dart';
import '../../../explore/presentation/bloc/explore_state.dart';
import '../../../explore/presentation/widgets/interest_changed_toast.dart';
import '../../../presentation/widgets/complete_profile_note.dart';
import '../../../presentation/widgets/discovery_placeholders.dart';
import '../../../../auth/gate/presentation/bloc/viewer_role.dart';
import '../../../presentation/widgets/member_actions.dart';
import '../../../presentation/widgets/member_title.dart';

/// Builds the list bloc for a scope; the page owns and closes what it
/// builds.
typedef ExploreBlocFactory = ExploreBloc Function(ExploreScope scope);

enum _Tab { mutual, liked }

/// Matches (the website's /matches): "Matches" lists members who like the
/// signed-in member back (`mutual_only`), "You liked" everyone they liked or
/// showed interest in (`favorites_only`).
class MatchesPage extends StatefulWidget {
  const MatchesPage({required this.createBloc, super.key});

  final ExploreBlocFactory createBloc;

  @override
  State<MatchesPage> createState() => _MatchesPageState();
}

class _MatchesPageState extends State<MatchesPage> {
  static const _searchDelay = Duration(milliseconds: 350);

  final _search = TextEditingController();
  Timer? _debounce;
  // Reuses unchanged match cards across rebuilds.
  final _cards = WidgetMemo();
  late final ExploreBloc _mutual;
  late final ExploreBloc _liked;

  /// One scroll position per tab; the key keeps it while the other is shown.
  final _mutualScroll = ScrollController();
  final _likedScroll = ScrollController();
  bool _likedStarted = false;
  _Tab _tab = _Tab.mutual;

  ExploreBloc get _bloc => _tab == _Tab.mutual ? _mutual : _liked;
  ScrollController get _scroll =>
      _tab == _Tab.mutual ? _mutualScroll : _likedScroll;

  @override
  void initState() {
    super.initState();
    _mutual = widget.createBloc(ExploreScope.mutual)
      ..add(const ExploreStarted());
    _liked = widget.createBloc(ExploreScope.liked);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _mutual.close();
    _liked.close();
    _mutualScroll.dispose();
    _likedScroll.dispose();
    super.dispose();
  }

  void _applySearch() {
    final filters = _bloc.state.filters;
    if (filters.query != _search.text) {
      _bloc.add(
        ExploreFiltersChanged(
          ExploreFilters(
            query: _search.text,
            city: filters.city,
            interest: filters.interest,
            ageRange: filters.ageRange,
            actions: filters.actions,
            sort: filters.sort,
          ),
        ),
      );
    }
  }

  void _onSearch(String value) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(_searchDelay, () {
      if (mounted) _applySearch();
    });
  }

  void _clearSearch() {
    _debounce?.cancel();
    _search.clear();
    setState(() {});
    _applySearch();
  }

  void _selectTab(_Tab tab) {
    if (tab == _tab) return;
    _debounce?.cancel();
    setState(() => _tab = tab);
    if (tab == _Tab.liked && !_likedStarted) {
      _likedStarted = true;
      _liked.add(const ExploreStarted());
    }
    // Each tab keeps its own list; bring its search in line with the field.
    _applySearch();
  }

  Future<void> _refresh() {
    final done = Completer<void>();
    _bloc.add(ExploreRefreshRequested(done: done));
    return done.future;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final mutual = _tab == _Tab.mutual;
    return BlocConsumer<ExploreBloc, ExploreState>(
      bloc: _bloc,
      listenWhen: (previous, current) =>
          current is ExploreActionFailed ||
          current is ExploreInterestChanged ||
          previous.filters != current.filters,
      listener: (context, state) {
        if (state is ExploreActionFailed) {
          AppToast.error(context, l10n.failureMessage(state.failure));
        } else if (state is ExploreInterestChanged) {
          showInterestChangedToast(context, state);
        } else if (_scroll.hasClients) {
          // A new search starts the tab's list at the top.
          _cards.clear();
          _scroll.jumpTo(0);
        }
      },
      builder: (context, state) {
        final loaded = state is ExploreLoaded ? state : null;
        return LoadMoreTrigger(
          controller: _scroll,
          enabled: loaded?.canLoadMore ?? false,
          itemCount: loaded?.items.length ?? 0,
          onLoadMore: () => _bloc.add(const ExploreLoadMoreRequested()),
          child: PageSliverScroll(
            controller: _scroll,
            storageKey: PageStorageKey<String>(
              mutual ? 'matches-mutual' : 'matches-liked',
            ),
            onRefresh: _refresh,
            header: [
              PageHeading(
                eyebrow: l10n.discoveryMatchesEyebrow,
                title: l10n.commonNavMatches,
                subtitle: mutual
                    ? l10n.discoveryMatchesSubtitle
                    : l10n.discoveryMatchesLikedSubtitle,
              ),
              LuvzyTabs<_Tab>(
                items: [
                  LuvzyTab(
                    value: _Tab.mutual,
                    icon: Icons.handshake_outlined,
                    label: l10n.commonNavMatches,
                  ),
                  LuvzyTab(
                    value: _Tab.liked,
                    icon: Icons.favorite_border,
                    label: l10n.discoveryMatchesTabLiked,
                  ),
                ],
                selected: _tab,
                onSelected: _selectTab,
              ),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton.icon(
                  onPressed: () => context.go(AppRoutes.likes),
                  icon: const Icon(Icons.arrow_forward, size: 16),
                  label: Text(l10n.discoveryMatchesSeeLikedYou),
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                ),
              ),
              TextField(
                controller: _search,
                onChanged: _onSearch,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: l10n.discoveryMatchesSearchHint,
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: l10n.discoveryListClearSearch,
                          icon: const Icon(Icons.close),
                          onPressed: _clearSearch,
                        ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            body: (context, width) => _body(context, state, mutual),
          ),
        );
      },
    );
  }

  List<Widget> _body(BuildContext context, ExploreState state, bool mutual) {
    final l10n = appText;
    final query = state.filters.query.trim();
    Widget box(Widget child) => SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [child],
      ),
    );
    return switch (state) {
      ExploreInitial() ||
      ExploreLoading() => [box(_skeleton(context, mutual, rows: 3))],
      ExploreFailure(:final failure) when failure.profileIncomplete => [
        box(const CompleteProfileNote()),
      ],
      ExploreFailure(:final failure) => [
        box(
          PageFailure(
            title: l10n.discoveryMatchesUnavailable,
            failure: failure,
            onRetry: () => _bloc.add(const ExploreRetried()),
          ),
        ),
      ],
      ExploreLoaded(:final items) when items.isEmpty && query.isNotEmpty => [
        box(
          EmptyState(
            icon: Icons.search_off,
            title: l10n.discoveryMatchesSearchEmptyTitle,
            message: l10n.discoveryMatchesSearchEmptyMessage(query),
            action: AppOutlineButton(
              label: l10n.discoveryListClearSearch,
              icon: Icons.close,
              onPressed: _clearSearch,
            ),
          ),
        ),
      ],
      ExploreLoaded(:final items) when items.isEmpty => [
        box(
          EmptyState(
            icon: mutual ? Icons.handshake_outlined : Icons.favorite_border,
            title: mutual
                ? l10n.discoveryMatchesEmptyTitle
                : l10n.discoveryMatchesLikedEmptyTitle,
            message: mutual
                ? l10n.discoveryMatchesEmptyMessage
                : l10n.discoveryMatchesLikedEmptyMessage,
            action: mutual
                ? AppOutlineButton(
                    label: l10n.discoveryMatchesSeeLikedYou,
                    icon: Icons.favorite_border,
                    onPressed: () => context.go(AppRoutes.likes),
                  )
                : isGirlMember(context)
                ? null
                : AppOutlineButton(
                    label: l10n.commonNavExplorePeople,
                    icon: Icons.explore_outlined,
                    onPressed: () => context.go(AppRoutes.explore),
                  ),
          ),
        ),
      ],
      ExploreLoaded() => [
        SliverProfileCardGrid(
          columns: 2,
          count: state.items.length,
          builder: (context, i) {
            final member = state.items[i];
            final pending = state.pending.contains(member.id);
            return _cards(member.id, (
              member,
              mutual,
              pending,
              context,
            ), () => _card(context, member, mutual: mutual, pending: pending));
          },
        ),
        SliverPaginationFooter(
          hasMore: state.hasMore,
          loading: state.loadingMore,
          failure: state.loadMoreFailure,
          onRetry: () => _bloc.add(const ExploreLoadMoreRetried()),
          skeleton: _skeleton(context, mutual, rows: 1),
          shown: state.items.length,
          total: state.total,
        ),
      ],
    };
  }

  /// The real cards of placeholder members, painted as bones.
  Widget _skeleton(BuildContext context, bool mutual, {required int rows}) =>
      ProfileCardGridSkeleton(
        columns: 2,
        rows: rows,
        itemBuilder: (context, i) => _card(
          context,
          DiscoveryPlaceholders.members(i + 1, girl: !isGirlMember(context))[i],
          mutual: mutual,
          pending: false,
          placeholder: true,
        ),
      );

  Widget _card(
    BuildContext context,
    MemberProfile member, {
    required bool mutual,
    required bool pending,
    bool placeholder = false,
  }) {
    final l10n = appText;
    return ProfileCard(
      key: placeholder ? null : ValueKey('match-${member.id}'),
      name: member.name,
      photoUrl: member.photoUrl,
      title: memberTitle(l10n, member.name, member.age),
      age: member.age,
      displayName: memberTitle(l10n, member.name, null),
      online: member.online,
      verified: member.verified,
      details: [
        if (member.city.isNotEmpty) ProfileCardDetail(member.city),
        ProfileCardDetail(
          mutual ? l10n.discoveryMatchesTagMatch : l10n.discoveryLikesRowLiked,
          color: Palette.violet,
          emphasis: true,
        ),
      ],
      onOpen: () => openMemberProfile(
        context,
        member,
        onBlocked: () => _bloc.add(ExploreMemberRemoved(member.id)),
      ),
      favourite: ProfileCardFavourite(
        key: ValueKey('match-withdraw-${member.id}'),
        active: true,
        tooltip: l10n.discoveryMatchesWithdraw(member.name),
        onPressed: pending
            ? null
            : () => _bloc.add(ExploreInterestWithdrawn(member)),
      ),
    );
  }
}
