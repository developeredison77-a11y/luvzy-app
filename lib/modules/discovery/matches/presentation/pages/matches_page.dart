import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/empty_state.dart';
import '../../../../../shared/widgets/error_note.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../../../shared/widgets/skeletons.dart';
import '../../../domain/entities/explore.dart';
import '../../../domain/entities/profile_incomplete.dart';
import '../../../explore/presentation/bloc/explore_bloc.dart';
import '../../../explore/presentation/bloc/explore_event.dart';
import '../../../explore/presentation/bloc/explore_state.dart';
import '../../../presentation/widgets/complete_profile_note.dart';
import '../../../presentation/widgets/load_more_footer.dart';
import '../../../presentation/widgets/member_actions.dart';
import '../../../presentation/widgets/member_row.dart';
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
  late final ExploreBloc _mutual;
  late final ExploreBloc _liked;
  bool _likedStarted = false;
  _Tab _tab = _Tab.mutual;

  ExploreBloc get _bloc => _tab == _Tab.mutual ? _mutual : _liked;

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
      listenWhen: (previous, current) => current is ExploreActionFailed,
      listener: (context, state) {
        if (state is ExploreActionFailed) {
          AppToast.error(context, l10n.failureMessage(state.failure));
        }
      },
      builder: (context, state) => PageScroll(
        onRefresh: _refresh,
        children: [
          PageHeading(
            eyebrow: l10n.discoveryMatchesEyebrow,
            title: l10n.commonNavMatches,
            subtitle: mutual
                ? l10n.discoveryMatchesSubtitle
                : l10n.discoveryMatchesLikedSubtitle,
          ),
          SegmentedButton<_Tab>(
            segments: [
              ButtonSegment(
                value: _Tab.mutual,
                icon: const Icon(Icons.handshake_outlined),
                label: Text(l10n.commonNavMatches),
              ),
              ButtonSegment(
                value: _Tab.liked,
                icon: const Icon(Icons.favorite_border),
                label: Text(l10n.discoveryMatchesTabLiked),
              ),
            ],
            selected: {_tab},
            showSelectedIcon: false,
            onSelectionChanged: (value) => _selectTab(value.first),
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
          ..._body(context, state, mutual),
        ],
      ),
    );
  }

  List<Widget> _body(BuildContext context, ExploreState state, bool mutual) {
    final l10n = appText;
    final query = state.filters.query.trim();
    return switch (state) {
      ExploreInitial() || ExploreLoading() => const [
        SkeletonList(count: 3, itemHeight: 72, radius: 22),
      ],
      ExploreFailure(:final failure) when failure.profileIncomplete => const [
        CompleteProfileNote(),
      ],
      ExploreFailure(:final failure) => [
        ErrorNote(
          title: l10n.discoveryMatchesUnavailable,
          message: l10n.failureMessage(failure),
          onRetry: () => _bloc.add(const ExploreRetried()),
        ),
      ],
      ExploreLoaded(:final items) when items.isEmpty && query.isNotEmpty => [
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
      ],
      ExploreLoaded(:final items) when items.isEmpty => [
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
              : AppOutlineButton(
                  label: l10n.commonNavExplorePeople,
                  icon: Icons.explore_outlined,
                  onPressed: () => context.go(AppRoutes.explore),
                ),
        ),
      ],
      ExploreLoaded() => [
        for (final member in state.items)
          MemberRow(
            key: ValueKey('match-${member.id}'),
            name: member.name,
            photoUrl: member.photoUrl,
            title: memberTitle(l10n, member.name, member.age),
            detail: member.city,
            tag: mutual
                ? l10n.discoveryMatchesTagMatch
                : l10n.discoveryLikesRowLiked,
            onTap: () => openMemberProfile(
              context,
              member,
              onBlocked: () => _bloc.add(ExploreMemberRemoved(member.id)),
            ),
            action: IconButton(
              onPressed: state.pending.contains(member.id)
                  ? null
                  : () => _bloc.add(ExploreInterestWithdrawn(member)),
              tooltip: l10n.discoveryMatchesWithdraw(member.name),
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(Icons.favorite, color: Palette.pink),
            ),
          ),
        LoadMoreFooter(
          shown: state.items.length,
          total: state.total,
          hasMore: state.hasMore,
          loadingMore: state.loadingMore,
          failure: state.loadMoreFailure,
          onLoadMore: () => _bloc.add(const ExploreLoadMoreRequested()),
        ),
      ],
    };
  }
}
