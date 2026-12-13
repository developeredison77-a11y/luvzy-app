import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../shared/widgets/empty_state.dart';
import '../../../../../shared/widgets/entrance_animation.dart';
import '../../../../../shared/widgets/page_failure.dart';
import '../../../../../shared/widgets/luvzy_tabs.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../../../shared/widgets/page_sliver_scroll.dart';
import '../../../../../shared/widgets/pagination/load_more_trigger.dart';
import '../../../../../shared/widgets/pagination/pagination_footer.dart';
import '../../../../../shared/widgets/skeletons.dart';
import '../bloc/chats_bloc.dart';
import '../bloc/chats_event.dart';
import '../bloc/chats_state.dart';
import '../widgets/conversation_tile.dart';

/// The member's conversations with search and an unread filter. Website:
/// Chats page (list side).
class ChatsPage extends StatefulWidget {
  const ChatsPage({super.key});

  @override
  State<ChatsPage> createState() => _ChatsPageState();
}

class _ChatsPageState extends State<ChatsPage> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  Timer? _debounce;

  @override
  void dispose() {
    _scroll.dispose();
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted) context.read<ChatsBloc>().add(ChatsSearchChanged(value));
    });
  }

  Future<void> _refresh() {
    final done = Completer<void>();
    context.read<ChatsBloc>().add(ChatsRefreshRequested(done: done));
    return done.future;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    return BlocBuilder<ChatsBloc, ChatsState>(
      builder: (context, state) {
        final loaded = state is ChatsLoaded ? state : null;
        return LoadMoreTrigger(
          controller: _scroll,
          enabled:
              loaded != null &&
              loaded.hasMore &&
              !loaded.loadingMore &&
              loaded.loadMoreFailure == null,
          // Changes when a page lands or the filter changes the rows shown,
          // so a list that is still too short for the screen asks again even
          // if the loading flag flipped between two frames.
          itemCount: loaded == null
              ? 0
              : Object.hash(loaded.items.length, loaded.visible.length),
          onLoadMore: () =>
              context.read<ChatsBloc>().add(const ChatsLoadMoreRequested()),
          child: PageSliverScroll(
            controller: _scroll,
            onRefresh: _refresh,
            header: [
              PageHeading(
                eyebrow: l10n.chatScreenEyebrow,
                title: l10n.chatScreenTitle,
                subtitle: l10n.chatScreenSubtitle,
              ),
              TextField(
                controller: _search,
                onChanged: _onSearch,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search_rounded),
                  hintText: l10n.chatListSearchHint,
                ),
              ),
              const SizedBox(height: 12),
              if (loaded != null) _Filters(state: loaded),
            ],
            body: (context, contentWidth) => _body(context, state),
          ),
        );
      },
    );
  }

  List<Widget> _body(BuildContext context, ChatsState state) {
    final l10n = appText;
    final bloc = context.read<ChatsBloc>();
    switch (state) {
      case ChatsInitial() || ChatsLoading():
        return const [SliverToBoxAdapter(child: _ChatsSkeleton())];
      case ChatsFailure(:final failure):
        return [
          SliverToBoxAdapter(
            child: PageFailure(
              title: l10n.chatListUnavailableTitle,
              failure: failure,
              onRetry: () => bloc.add(const ChatsRetried()),
            ),
          ),
        ];
      case ChatsLoaded():
        final visible = state.visible;
        final searching = state.search.isNotEmpty;
        return [
          if (visible.isEmpty && !state.hasMore)
            SliverToBoxAdapter(
              child: EmptyState(
                icon: Icons.chat_bubble_outline_rounded,
                title: searching || state.unreadOnly
                    ? l10n.chatListSearchEmptyTitle
                    : l10n.chatListEmptyTitle,
                message: searching
                    ? l10n.chatListSearchEmptyMessage
                    : state.unreadOnly
                    ? l10n.chatListNoUnread
                    : l10n.chatListEmptyMessage,
              ),
            ),
          SliverList.builder(
            itemCount: visible.length,
            itemBuilder: (context, i) {
              final conversation = visible[i];
              return EntranceAnimation(
                id: conversation.id,
                index: i,
                child: Padding(
                  key: ValueKey(conversation.id),
                  padding: const EdgeInsets.only(bottom: 10),
                  child: ConversationTile(
                    conversation: conversation,
                    onTap: () =>
                        context.push(AppRoutes.threadFor(conversation.id)),
                  ),
                ),
              );
            },
          ),
          SliverPaginationFooter(
            hasMore: state.hasMore,
            loading: state.loadingMore,
            failure: state.loadMoreFailure,
            onRetry: () => bloc.add(const ChatsLoadMoreRetried()),
            skeleton: const _ChatsSkeleton(count: 2),
          ),
        ];
    }
  }
}

/// All / Unread chips (the unread chip carries the count).
class _Filters extends StatelessWidget {
  const _Filters({required this.state});

  final ChatsLoaded state;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final bloc = context.read<ChatsBloc>();
    final unread = state.unreadTotal;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: LuvzyTabs<bool>(
        items: [
          LuvzyTab(value: false, label: l10n.chatListFilterAll),
          LuvzyTab(
            value: true,
            label: unread > 0
                ? l10n.chatListFilterUnreadCount(unread)
                : l10n.chatListFilterUnread,
          ),
        ],
        selected: state.unreadOnly,
        onSelected: (unreadOnly) =>
            bloc.add(ChatsFilterChanged(unreadOnly: unreadOnly)),
      ),
    );
  }
}

/// Placeholder shaped like the conversation rows: avatar, name, last message
/// and a trailing time pill. [count] rows: a full first load, or two under
/// the list while the next page loads.
class _ChatsSkeleton extends StatelessWidget {
  const _ChatsSkeleton({this.count = 6});

  final int count;

  @override
  Widget build(BuildContext context) => Semantics(
    label: appText.commonLoading,
    child: ExcludeSemantics(
      child: SkeletonShimmer(
        child: Column(
          children: [
            for (var i = 0; i < count; i++)
              const SkeletonListTile(avatar: 52, trailing: true),
          ],
        ),
      ),
    ),
  );
}
