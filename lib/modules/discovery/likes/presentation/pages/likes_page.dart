import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/text/formats.dart';
import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/widgets/empty_state.dart';
import '../../../../../shared/widgets/page_failure.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../../../shared/widgets/page_sliver_scroll.dart';
import '../../../../../shared/widgets/pagination/load_more_trigger.dart';
import '../../../../../shared/widgets/pagination/pagination_footer.dart';
import '../../../../../shared/widgets/profile_card/profile_card.dart';
import '../../../../../shared/widgets/profile_card/profile_card_grid.dart';
import '../../../../../shared/widgets/profile_card/profile_card_skeleton.dart';
import '../../../../../shared/widgets/widget_memo.dart';
import '../../../domain/entities/profile_incomplete.dart';
import '../../../../auth/gate/presentation/bloc/viewer_role.dart';
import '../../../domain/entities/received_like.dart';
import '../../../presentation/widgets/complete_profile_note.dart';
import '../../../presentation/widgets/discovery_placeholders.dart';
import '../../../presentation/widgets/member_actions.dart';
import '../../../presentation/widgets/member_title.dart';
import '../bloc/likes_bloc.dart';
import '../bloc/likes_event.dart';
import '../bloc/likes_state.dart';

/// "Liked you": members who liked the signed-in member or showed interest in
/// them, newest first (the website's /likes). Tapping a row opens the
/// profile, where the member can like back, chat or call.
class LikesPage extends StatefulWidget {
  const LikesPage({super.key});

  @override
  State<LikesPage> createState() => _LikesPageState();
}

class _LikesPageState extends State<LikesPage> {
  static const _searchDelay = Duration(milliseconds: 350);

  final _search = TextEditingController();
  final _scroll = ScrollController();
  Timer? _debounce;
  // Reuses unchanged like cards across rebuilds.
  final _cards = WidgetMemo();

  @override
  void dispose() {
    _debounce?.cancel();
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  LikesBloc get _bloc => context.read<LikesBloc>();

  void _onSearch(String value) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(_searchDelay, () {
      if (mounted) _bloc.add(LikesQueryChanged(value));
    });
  }

  void _clearSearch() {
    _debounce?.cancel();
    _search.clear();
    setState(() {});
    _bloc.add(const LikesQueryChanged(''));
  }

  Future<void> _refresh() {
    final done = Completer<void>();
    _bloc.add(LikesRefreshRequested(done: done));
    return done.future;
  }

  String _reasonText(AppText l10n, LikeReason reason) => switch (reason) {
    LikeReason.mutualLike => l10n.discoveryLikesReasonMutualLike,
    LikeReason.mutualInterest => l10n.discoveryLikesReasonMutualInterest,
    LikeReason.likedAndInterested => l10n.discoveryLikesReasonLikedInterested,
    LikeReason.liked => l10n.discoveryLikesReasonLiked,
    LikeReason.interested => l10n.discoveryLikesReasonInterested,
  };

  /// A new search starts a new list: show it from the top.
  void _toTop() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    return BlocConsumer<LikesBloc, LikesState>(
      listenWhen: (previous, current) => previous.query != current.query,
      listener: (context, state) {
        _cards.clear();
        _toTop();
      },
      builder: (context, state) {
        final loaded = state is LikesLoaded ? state : null;
        return LoadMoreTrigger(
          controller: _scroll,
          enabled:
              loaded != null &&
              loaded.hasMore &&
              !loaded.loadingMore &&
              loaded.loadFailure == null,
          itemCount: loaded?.items.length ?? 0,
          onLoadMore: () => _bloc.add(const LikesLoadMoreRequested()),
          child: PageSliverScroll(
            controller: _scroll,
            onRefresh: _refresh,
            header: [
              PageHeading(
                eyebrow: l10n.discoveryLikesEyebrow,
                title: l10n.discoveryLikesTitle,
                subtitle: l10n.discoveryLikesSubtitle,
              ),
              TextField(
                controller: _search,
                onChanged: _onSearch,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: l10n.discoveryLikesSearchHint,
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
            body: (context, contentWidth) => _body(context, state),
          ),
        );
      },
    );
  }

  List<Widget> _body(BuildContext context, LikesState state) {
    final l10n = appText;
    final query = state.query.trim();
    Widget box(Widget child) => SliverToBoxAdapter(child: child);
    return switch (state) {
      LikesInitial() || LikesLoading() => [box(_skeleton(context, rows: 3))],
      LikesFailure(:final failure) when failure.profileIncomplete => [
        box(const CompleteProfileNote()),
      ],
      LikesFailure(:final failure) => [
        box(
          PageFailure(
            title: l10n.discoveryLikesUnavailable,
            failure: failure,
            onRetry: () => _bloc.add(const LikesRetried()),
          ),
        ),
      ],
      LikesLoaded(:final items) when items.isEmpty && query.isNotEmpty => [
        box(
          EmptyState(
            icon: Icons.search_off,
            title: l10n.discoveryLikesSearchEmptyTitle,
            message: l10n.discoveryLikesSearchEmptyMessage(query),
            action: AppOutlineButton(
              label: l10n.discoveryListClearSearch,
              icon: Icons.close,
              onPressed: _clearSearch,
            ),
          ),
        ),
      ],
      LikesLoaded(:final items) when items.isEmpty => [
        box(
          EmptyState(
            icon: Icons.favorite_border,
            title: l10n.discoveryLikesEmptyTitle,
            message: l10n.discoveryLikesEmptyMessage,
            action: isGirlMember(context)
                ? null
                : AppOutlineButton(
                    label: l10n.commonNavExplorePeople,
                    icon: Icons.explore_outlined,
                    onPressed: () => context.go(AppRoutes.explore),
                  ),
          ),
        ),
      ],
      LikesLoaded() => [
        SliverProfileCardGrid(
          columns: 2,
          count: state.items.length,
          builder: (context, i) {
            final like = state.items[i];
            return _cards(like.profile.id, (
              like,
              context,
            ), () => _card(context, like));
          },
        ),
        SliverPaginationFooter(
          hasMore: state.hasMore,
          loading: state.loadingMore,
          failure: state.loadFailure,
          onRetry: () => _bloc.add(const LikesLoadMoreRetried()),
          skeleton: _skeleton(context, rows: 1),
          shown: state.items.length,
          total: state.total,
        ),
        box(const SizedBox(height: 12)),
      ],
    };
  }

  /// The real cards of placeholder likes, painted as bones.
  Widget _skeleton(BuildContext context, {required int rows}) =>
      ProfileCardGridSkeleton(
        columns: 2,
        rows: rows,
        itemBuilder: (context, i) => _card(
          context,
          DiscoveryPlaceholders.like(i, girl: !isGirlMember(context)),
          placeholder: true,
        ),
      );

  Widget _card(
    BuildContext context,
    ReceivedLike like, {
    bool placeholder = false,
  }) {
    final l10n = appText;
    final member = like.profile;
    final title = memberTitle(l10n, member.name, member.age);
    final received = like.receivedAt;
    final when = received == null
        ? null
        : yMMMdFormat(l10n.localeName).format(received);
    final detail = [
      if (member.city.isNotEmpty) member.city,
      if (when != null) when,
    ].join(' · ');
    final reason = _reasonText(l10n, like.reason);
    return ProfileCard(
      key: placeholder ? null : ValueKey('like-${member.id}'),
      name: member.name,
      photoUrl: member.photoUrl,
      title: title,
      age: member.age,
      displayName: memberTitle(l10n, member.name, null),
      online: member.online,
      verified: member.verified,
      details: [
        ProfileCardDetail(
          '${like.likedBack ? '♥' : '✦'} $reason',
          color: like.likedBack ? Palette.pink : Palette.violet,
          emphasis: true,
        ),
        if (detail.isNotEmpty) ProfileCardDetail(detail),
      ],
      openLabel: l10n.discoveryLikesRowLabel(
        title,
        reason,
        detail.isEmpty ? '' : ', $detail',
      ),
      onOpen: () => openMemberProfile(
        context,
        member,
        onBlocked: () => _bloc.add(LikesMemberRemoved(member.id)),
      ),
    );
  }
}
