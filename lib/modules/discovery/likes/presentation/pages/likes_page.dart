import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/widgets/empty_state.dart';
import '../../../../../shared/widgets/error_note.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../../../shared/widgets/skeletons.dart';
import '../../../domain/entities/profile_incomplete.dart';
import '../../../domain/entities/received_like.dart';
import '../../../presentation/widgets/complete_profile_note.dart';
import '../../../presentation/widgets/load_more_footer.dart';
import '../../../presentation/widgets/member_actions.dart';
import '../../../presentation/widgets/member_row.dart';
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
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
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

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    return BlocBuilder<LikesBloc, LikesState>(
      builder: (context, state) => PageScroll(
        onRefresh: _refresh,
        children: [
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
          ..._body(context, state),
        ],
      ),
    );
  }

  List<Widget> _body(BuildContext context, LikesState state) {
    final l10n = appText;
    final query = state.query.trim();
    return switch (state) {
      LikesInitial() || LikesLoading() => const [
        SkeletonList(count: 3, itemHeight: 72, radius: 22),
      ],
      LikesFailure(:final failure) when failure.profileIncomplete => const [
        CompleteProfileNote(),
      ],
      LikesFailure(:final failure) => [
        ErrorNote(
          title: l10n.discoveryLikesUnavailable,
          message: l10n.failureMessage(failure),
          onRetry: () => _bloc.add(const LikesRetried()),
        ),
      ],
      LikesLoaded(:final items) when items.isEmpty && query.isNotEmpty => [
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
      ],
      LikesLoaded(:final items) when items.isEmpty => [
        EmptyState(
          icon: Icons.favorite_border,
          title: l10n.discoveryLikesEmptyTitle,
          message: l10n.discoveryLikesEmptyMessage,
          action: AppOutlineButton(
            label: l10n.commonNavExplorePeople,
            icon: Icons.explore_outlined,
            onPressed: () => context.go(AppRoutes.explore),
          ),
        ),
      ],
      LikesLoaded() => [
        for (final like in state.items) _row(context, like),
        LoadMoreFooter(
          shown: state.items.length,
          total: state.total,
          hasMore: state.hasMore,
          loadingMore: state.loadingMore,
          failure: state.loadFailure,
          onLoadMore: () => _bloc.add(const LikesLoadMoreRequested()),
        ),
      ],
    };
  }

  Widget _row(BuildContext context, ReceivedLike like) {
    final l10n = appText;
    final member = like.profile;
    final title = memberTitle(l10n, member.name, member.age);
    final received = like.receivedAt;
    final when = received == null
        ? null
        : DateFormat.yMMMd(l10n.localeName).format(received);
    final detail = [
      if (member.city.isNotEmpty) member.city,
      if (when != null) when,
    ].join(' · ');
    final reason = _reasonText(l10n, like.reason);
    return MemberRow(
      key: ValueKey('like-${member.id}'),
      name: member.name,
      photoUrl: member.photoUrl,
      title: title,
      detail: detail,
      tag: '${like.likedBack ? '♥' : '✦'} $reason',
      tagColor: like.likedBack ? Palette.pink : Palette.violet,
      semanticsLabel: l10n.discoveryLikesRowLabel(
        title,
        reason,
        detail.isEmpty ? '' : ', $detail',
      ),
      onTap: () => openMemberProfile(
        context,
        member,
        onBlocked: () => _bloc.add(LikesMemberRemoved(member.id)),
      ),
    );
  }
}
