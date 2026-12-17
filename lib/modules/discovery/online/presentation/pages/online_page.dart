import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/navigation/app_routes.dart';
import '../../../../../core/text/text.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/empty_state.dart';
import '../../../../../shared/widgets/page_failure.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../../../shared/widgets/page_sliver_scroll.dart';
import '../../../../../shared/widgets/pagination/load_more_trigger.dart';
import '../../../../../shared/widgets/pagination/pagination_footer.dart';
import '../../../../../shared/widgets/profile_card/profile_card_grid.dart';
import '../../../../../shared/widgets/profile_card/profile_card_skeleton.dart';
import '../../../../../shared/widgets/widget_memo.dart';
import '../../../domain/entities/explore.dart';
import '../../../domain/entities/member_profile.dart';
import '../../../explore/presentation/bloc/explore_bloc.dart';
import '../../../explore/presentation/bloc/explore_event.dart';
import '../../../explore/presentation/bloc/explore_state.dart';
import '../../../explore/presentation/widgets/interest_changed_toast.dart';
import '../../../../auth/gate/presentation/bloc/viewer_role.dart';
import '../../../presentation/widgets/discovery_placeholders.dart';
import '../../../presentation/widgets/member_actions.dart';
import '../widgets/online_card.dart';

/// Online now: the members who are online right now, with search, an age
/// filter and the actions they offer (video, audio, chat). Scrolls without
/// end (24 at a time); pull to refresh keeps the list on screen.
///
/// Needs an [ExploreBloc] scoped to [ExploreScope.onlineNow].
class OnlinePage extends StatefulWidget {
  const OnlinePage({super.key});

  @override
  State<OnlinePage> createState() => _OnlinePageState();
}

class _OnlinePageState extends State<OnlinePage> {
  static const _searchDelay = Duration(milliseconds: 400);
  static const _ageRanges = ['18-24', '25-29', '30+'];
  static const _actions = [
    MemberProfile.actionVideo,
    MemberProfile.actionAudio,
    MemberProfile.actionChat,
  ];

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

  void _filters({String? query, String? ageRange, List<String>? actions}) {
    final f = _bloc.state.filters;
    _bloc.add(
      ExploreFiltersChanged(
        ExploreFilters(
          query: query ?? f.query,
          ageRange: ageRange ?? f.ageRange,
          actions: actions ?? f.actions,
          sort: f.sort,
        ),
      ),
    );
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(_searchDelay, () {
      if (mounted) _filters(query: value);
    });
  }

  Future<void> _refresh() {
    final done = Completer<void>();
    _bloc.add(ExploreRefreshRequested(done: done));
    return done.future;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    return BlocConsumer<ExploreBloc, ExploreState>(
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
          // A new search or filter starts a new list at the top.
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
            onRefresh: _refresh,
            header: [
              ..._header(context, state, loaded),
              const SizedBox(height: 7),
            ],
            body: (context, width) => [
              _body(context, state, ProfileCardGrid.columnsFor(width)),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _header(
    BuildContext context,
    ExploreState state,
    ExploreLoaded? l,
  ) {
    final l10n = appText;
    final filters = state.filters;
    return [
      PageHeading(
        eyebrow: l10n.discoveryOnlineEyebrow,
        title: l10n.discoveryExploreOnlineNow,
        subtitle: l10n.discoveryOnlineSubtitle,
      ),
      TextField(
        controller: _search,
        onChanged: _onSearch,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.search),
          hintText: l10n.discoveryOnlineSearchHint,
        ),
      ),
      const SizedBox(height: 10),
      DropdownButtonFormField<String>(
        value: filters.ageRange,
        isExpanded: true,
        decoration: InputDecoration(labelText: l10n.discoveryOnlineAgeLabel),
        dropdownColor: Glass.sheetFill,
        iconEnabledColor: Palette.violet,
        items: [
          DropdownMenuItem(
            value: ExploreFilters.anyAge,
            child: Text(
              l10n.discoveryOnlineAgeAny,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          for (final range in _ageRanges)
            DropdownMenuItem(
              value: range,
              child: Text(range, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (v) => _filters(ageRange: v ?? ExploreFilters.anyAge),
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        children: [
          for (final action in _actions)
            FilterChip(
              label: Text(switch (action) {
                MemberProfile.actionVideo => l10n.discoveryOnlineActionVideo,
                MemberProfile.actionAudio => l10n.discoveryOnlineActionAudio,
                _ => l10n.discoveryOnlineActionChat,
              }),
              selected: filters.actions.contains(action),
              materialTapTargetSize: MaterialTapTargetSize.padded,
              onSelected: (on) => _filters(
                actions: [
                  for (final a in _actions)
                    if (a == action ? on : filters.actions.contains(a)) a,
                ],
              ),
            ),
        ],
      ),
      if (l?.refreshing ?? false)
        const Padding(
          padding: EdgeInsets.only(top: 4),
          child: LinearProgressIndicator(minHeight: 2),
        ),
    ];
  }

  bool _filtered(ExploreFilters f) =>
      f.query.trim().isNotEmpty ||
      f.ageRange != ExploreFilters.anyAge ||
      f.actions.isNotEmpty;

  Widget _body(BuildContext context, ExploreState state, int columns) {
    final l10n = appText;
    Widget box(List<Widget> children) => SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
    return switch (state) {
      ExploreInitial() || ExploreLoading() => box([
        ProfileCardGridSkeleton(
          columns: columns,
          rows: 3,
          itemBuilder: (context, i) => DiscoveryPlaceholders.onlineCard(
            i,
            girl: !isGirlMember(context),
            online: true,
          ),
        ),
      ]),
      ExploreFailure() => box([
        PageFailure(
          title: l10n.discoveryOnlineLoadFailed,
          failure: state.failure,
          onRetry: () => _bloc.add(const ExploreRetried()),
        ),
      ]),
      ExploreLoaded(:final items) when items.isEmpty => box([
        if (_filtered(state.filters))
          EmptyState(
            icon: Icons.search_off,
            title: l10n.discoveryExploreEmptyTitle,
            message: l10n.discoveryExploreEmptyMessage,
          )
        else
          EmptyState(
            icon: Icons.bolt,
            title: l10n.discoveryExploreOnlineEmptyTitle,
            message: l10n.discoveryExploreOnlineEmptyMessage,
            action: isGirlMember(context)
                ? null
                : AppOutlineButton(
                    label: l10n.discoveryOnlineExploreProfiles,
                    onPressed: () => context.go(AppRoutes.explore),
                  ),
          ),
      ]),
      ExploreLoaded() => SliverMainAxisGroup(
        slivers: [
          SliverProfileCardGrid(
            columns: columns,
            count: state.items.length,
            builder: (context, i) {
              final member = state.items[i];
              return _cards(
                member.id,
                (member, state.pending.contains(member.id), context),
                () => OnlineCard(
                  key: ValueKey('online-${member.id}'),
                  member: member,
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
                online: true,
              ),
            ),
            shown: state.items.length,
            total: state.total,
          ),
        ],
      ),
    };
  }
}
