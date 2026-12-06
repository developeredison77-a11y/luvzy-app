import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/navigation/app_routes.dart';
import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/app_dimens.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/empty_state.dart';
import '../../../../../shared/widgets/error_note.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../domain/entities/explore.dart';
import '../../../domain/entities/member_profile.dart';
import '../../../explore/presentation/bloc/explore_bloc.dart';
import '../../../explore/presentation/bloc/explore_event.dart';
import '../../../explore/presentation/bloc/explore_state.dart';
import '../../../presentation/widgets/load_more_footer.dart';
import '../../../presentation/widgets/discovery_skeletons.dart';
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
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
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

  bool _onScroll(ScrollNotification notification) {
    final state = _bloc.state;
    if (notification.metrics.axis == Axis.vertical &&
        notification.metrics.extentAfter < 600 &&
        state is ExploreLoaded &&
        state.hasMore &&
        state.loadMoreFailure == null) {
      _bloc.add(const ExploreLoadMoreRequested());
    }
    return false;
  }

  static int _columns(double width) => width >= 900
      ? 4
      : width >= 560
      ? 3
      : 2;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    return BlocConsumer<ExploreBloc, ExploreState>(
      listenWhen: (previous, current) => current is ExploreActionFailed,
      listener: (context, state) {
        if (state is ExploreActionFailed) {
          AppToast.error(context, l10n.failureMessage(state.failure));
        }
      },
      builder: (context, state) {
        final loaded = state is ExploreLoaded ? state : null;
        return LayoutBuilder(
          builder: (context, constraints) {
            final side =
                ((constraints.maxWidth - AppDimens.maxContentWidth) / 2).clamp(
                  20.0,
                  double.infinity,
                );
            final columns = _columns(constraints.maxWidth - side * 2);
            return RefreshIndicator(
              color: Palette.violet,
              onRefresh: _refresh,
              child: NotificationListener<ScrollNotification>(
                onNotification: _onScroll,
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  slivers: [
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(side, 14, side, 0),
                      sliver: SliverToBoxAdapter(
                        child: _header(context, state, loaded),
                      ),
                    ),
                    SliverPadding(
                      // Room for what floats over the page (the shell reports the
                      // sticky random-call button as bottom padding).
                      padding: EdgeInsets.fromLTRB(
                        side,
                        7,
                        side,
                        28 + MediaQuery.paddingOf(context).bottom,
                      ),
                      sliver: _body(context, state, columns),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _header(BuildContext context, ExploreState state, ExploreLoaded? l) {
    final l10n = appText;
    final filters = state.filters;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
          dropdownColor: AppColors.of(context).surfaceRaised,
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
                child: Text(
                  range,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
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
      ],
    );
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
      ExploreInitial() || ExploreLoading() => _rows(
        columns: columns,
        count: columns * 3,
        builder: (i) =>
            const SizedBox(height: 220, child: MemberCardSkeleton()),
      ),
      ExploreFailure() => box([
        ErrorNote(
          title: l10n.discoveryOnlineLoadFailed,
          message: l10n.failureMessage(state.failure),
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
            action: AppOutlineButton(
              label: l10n.discoveryOnlineExploreProfiles,
              onPressed: () => context.go(AppRoutes.explore),
            ),
          ),
      ]),
      ExploreLoaded() => SliverMainAxisGroup(
        slivers: [
          _rows(
            columns: columns,
            count: state.items.length,
            builder: (i) {
              final member = state.items[i];
              return OnlineCard(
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
              );
            },
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: LoadMoreFooter(
                shown: state.items.length,
                total: state.total,
                hasMore: state.hasMore,
                loadingMore: state.loadingMore,
                failure: state.loadMoreFailure,
                onLoadMore: () => _bloc.add(const ExploreLoadMoreRequested()),
              ),
            ),
          ),
        ],
      ),
    };
  }

  /// [count] cells in rows of [columns]. Rows size to their tallest card, so
  /// large text never overflows a fixed cell height.
  Widget _rows({
    required int columns,
    required int count,
    required Widget Function(int index) builder,
  }) {
    final rows = (count + columns - 1) ~/ columns;
    return SliverList.builder(
      itemCount: rows,
      itemBuilder: (context, row) => Padding(
        padding: EdgeInsets.only(bottom: row == rows - 1 ? 0 : 10),
        child: IntrinsicHeight(child: _row(columns, count, row, builder)),
      ),
    );
  }

  Widget _row(
    int columns,
    int count,
    int row,
    Widget Function(int index) builder,
  ) => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var c = 0; c < columns; c++) ...[
        if (c > 0) const SizedBox(width: 10),
        Expanded(
          child: row * columns + c < count
              ? builder(row * columns + c)
              : const SizedBox.shrink(),
        ),
      ],
    ],
  );
}
