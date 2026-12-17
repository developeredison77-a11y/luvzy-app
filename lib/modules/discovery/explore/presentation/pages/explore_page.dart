import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/empty_state.dart';
import '../../../../../shared/widgets/page_failure.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../../../shared/widgets/page_sliver_scroll.dart';
import '../../../../../shared/widgets/pagination/load_more_trigger.dart';
import '../../../../../shared/widgets/pagination/pagination_footer.dart';
import '../../../../../shared/widgets/profile_card/profile_card_grid.dart';
import '../../../../../shared/widgets/profile_card/profile_card_skeleton.dart';
import '../../../../../shared/widgets/widget_memo.dart';
import '../../../domain/entities/explore.dart';
import '../../../domain/entities/profile_incomplete.dart';
import '../../../presentation/widgets/complete_profile_note.dart';
import '../../../online/presentation/widgets/online_card.dart';
import '../../../presentation/widgets/discovery_placeholders.dart';
import '../../../../auth/gate/presentation/bloc/viewer_role.dart';
import '../../../presentation/widgets/member_actions.dart';
import '../bloc/explore_bloc.dart';
import '../bloc/explore_event.dart';
import '../bloc/explore_state.dart';
import '../widgets/interest_changed_toast.dart';
import '../widgets/explore_filter_bar.dart';

/// Explore: search profiles, filter by city and interest, and switch to the
/// members who are online now.
class ExplorePage extends StatefulWidget {
  const ExplorePage({super.key});

  @override
  State<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends State<ExplorePage> {
  static const _searchDelay = Duration(milliseconds: 400);

  final _search = TextEditingController();
  final _scroll = ScrollController();
  Timer? _debounce;
  // Reuses unchanged profile cards across rebuilds.
  final _cards = WidgetMemo();

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  ExploreBloc get _bloc => context.read<ExploreBloc>();

  void _filters(ExploreFilters Function(ExploreFilters) change) =>
      _bloc.add(ExploreFiltersChanged(change(_bloc.state.filters)));

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(_searchDelay, () {
      if (mounted) _filters((f) => exploreFiltersWith(f, query: value));
    });
  }

  /// Resets search, filters and "Online now" in one request; the sort stays.
  void _clearAll() {
    _debounce?.cancel();
    _search.clear();
    _bloc.add(const ExploreFiltersCleared());
  }

  Future<void> _refresh() {
    final done = Completer<void>();
    _bloc.add(ExploreRefreshRequested(done: done));
    return done.future;
  }

  /// "All" is the filter's "no filter" value, never sent to the API.
  List<String> _options(List<String> available, String selected) => [
    ExploreFilters.none,
    ...available,
    if (selected != ExploreFilters.none && !available.contains(selected))
      selected,
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    return BlocConsumer<ExploreBloc, ExploreState>(
      listenWhen: (previous, current) =>
          current is ExploreActionFailed ||
          current is ExploreInterestChanged ||
          previous.filters != current.filters ||
          previous.scope != current.scope,
      listener: (context, state) {
        if (state is ExploreActionFailed) {
          AppToast.error(context, l10n.failureMessage(state.failure));
        } else if (state is ExploreInterestChanged) {
          showInterestChangedToast(context, state);
        } else if (_scroll.hasClients) {
          // A new search, filter or scope starts a new list at the top.
          _cards.clear();
          _scroll.jumpTo(0);
        }
      },
      builder: (context, state) {
        final loaded = state is ExploreLoaded ? state : null;
        final cities = _options(loaded?.cities ?? const [], state.filters.city);
        final interests = _options(
          loaded?.interests ?? const [],
          state.filters.interest,
        );
        final onlineOnly = state.scope == ExploreScope.online;
        return LoadMoreTrigger(
          controller: _scroll,
          enabled: loaded?.canLoadMore ?? false,
          itemCount: loaded?.items.length ?? 0,
          onLoadMore: () => _bloc.add(const ExploreLoadMoreRequested()),
          child: PageSliverScroll(
            controller: _scroll,
            onRefresh: _refresh,
            header: [
              PageHeading(
                eyebrow: l10n.discoveryExploreEyebrow,
                title: l10n.commonNavExplorePeople,
                subtitle: l10n.discoveryExploreSubtitle,
              ),
              ExploreFilterBar(
                searchController: _search,
                onSearchChanged: _onSearch,
                filters: state.filters,
                onlineOnly: onlineOnly,
                cities: cities,
                interests: interests,
                total: loaded?.total,
                countLoading:
                    state is ExploreInitial || state is ExploreLoading,
                onFiltersChanged: (f) => _bloc.add(ExploreFiltersChanged(f)),
                onOnlineChanged: (value) => _bloc.add(
                  ExploreScopeChanged(
                    value ? ExploreScope.online : ExploreScope.all,
                  ),
                ),
                onClearAll: _clearAll,
                showMoreFilters: !state.viewerIsGirl,
              ),
              if (loaded?.refreshing ?? false)
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: LinearProgressIndicator(minHeight: 2),
                ),
              const SizedBox(height: 7),
            ],
            body: (context, width) => _body(context, state, onlineOnly, width),
          ),
        );
      },
    );
  }

  List<Widget> _body(
    BuildContext context,
    ExploreState state,
    bool onlineOnly,
    double contentWidth,
  ) {
    final l10n = appText;
    final columns = ProfileCardGrid.columnsFor(contentWidth);
    Widget box(List<Widget> children) => SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
    return switch (state) {
      ExploreInitial() || ExploreLoading() => [
        box([
          ProfileCardGridSkeleton(
            columns: columns,
            rows: 2,
            itemBuilder: (context, i) => DiscoveryPlaceholders.onlineCard(
              i,
              girl: !isGirlMember(context),
            ),
          ),
        ]),
      ],
      ExploreFailure(:final failure) when failure.profileIncomplete => [
        box(const [CompleteProfileNote()]),
      ],
      ExploreFailure(:final failure) => [
        box([
          PageFailure(
            title: l10n.discoveryDiscoverProfilesUnavailable,
            failure: failure,
            onRetry: () => _bloc.add(const ExploreRetried()),
          ),
        ]),
      ],
      ExploreLoaded(:final items) when items.isEmpty => [
        box([
          if (onlineOnly && state.filters.query.trim().isEmpty)
            EmptyState(
              icon: Icons.bolt,
              title: l10n.discoveryExploreOnlineEmptyTitle,
              message: l10n.discoveryExploreOnlineEmptyMessage,
            )
          else
            EmptyState(
              icon: Icons.search_off,
              title: l10n.discoveryExploreEmptyTitle,
              message: l10n.discoveryExploreEmptyMessage,
            ),
        ]),
      ],
      ExploreLoaded() => [
        SliverProfileCardGrid(
          columns: columns,
          count: state.items.length,
          builder: (context, i) {
            final member = state.items[i];
            return _cards(
              member.id,
              (member, state.pending.contains(member.id), context),
              () => OnlineCard(
                key: ValueKey('explore-${member.id}'),
                member: member,
                online: member.online,
                busy: state.pending.contains(member.id),
                onOpen: () => openMemberProfile(
                  context,
                  member,
                  onBlocked: () => _bloc.add(ExploreMemberRemoved(member.id)),
                ),
                onToggleInterest: () =>
                    _bloc.add(ExploreInterestToggled(member)),
              ),
            );
          },
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 12)),
        SliverPaginationFooter(
          hasMore: state.hasMore,
          loading: state.loadingMore,
          failure: state.loadMoreFailure,
          onRetry: () => _bloc.add(const ExploreLoadMoreRetried()),
          skeleton: ProfileCardGridSkeleton(
            columns: columns,
            rows: 1,
            itemBuilder: (context, i) => DiscoveryPlaceholders.onlineCard(
              i,
              girl: !isGirlMember(context),
            ),
          ),
          shown: state.items.length,
          total: state.total,
        ),
      ],
    };
  }
}
