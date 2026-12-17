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
import '../../../../../shared/widgets/page_skeleton.dart';
import '../../../../../shared/widgets/widget_memo.dart';
import '../../../domain/entities/chat_conversation.dart';
import '../bloc/chats_bloc.dart';
import '../bloc/chats_event.dart';
import '../bloc/chats_state.dart';
import '../widgets/chats_placeholders.dart';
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
  // Reuses unchanged conversation rows across rebuilds.
  final _rows = WidgetMemo();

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
              _Filters(
                unread: loaded?.unreadTotal ?? 0,
                unreadOnly: loaded?.unreadOnly ?? false,
                enabled: loaded != null,
              ),
            ],
            body: (context, contentWidth) => _body(context, state),
          ),
        );
      },
    );
  }

  /// One conversation row: what the loaded list and the skeleton both draw.
  Widget _row(ChatConversation conversation, {Key? key, VoidCallback? onTap}) =>
      Padding(
        key: key,
        padding: const EdgeInsets.only(bottom: 10),
        child: ConversationTile(
          conversation: conversation,
          onTap: onTap ?? () {},
        ),
      );

  /// [count] placeholder rows painted as bones: the full first load, or two
  /// under the list while the next page loads.
  Widget _skeleton(int count) => PageSkeleton(
    child: Column(
      children: [
        for (var i = 0; i < count; i++) _row(ChatsPlaceholders.conversation(i)),
      ],
    ),
  );

  List<Widget> _body(BuildContext context, ChatsState state) {
    final l10n = appText;
    final bloc = context.read<ChatsBloc>();
    switch (state) {
      case ChatsInitial() || ChatsLoading():
        return [SliverToBoxAdapter(child: _skeleton(6))];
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
            findChildIndexCallback: _indexFinder({
              for (var i = 0; i < visible.length; i++) visible[i].id: i,
            }),
            itemBuilder: (context, i) {
              final conversation = visible[i];
              return _rows(
                conversation.id,
                (conversation, i, context),
                () => EntranceAnimation(
                  id: conversation.id,
                  index: i,
                  child: _row(
                    conversation,
                    key: ValueKey(conversation.id),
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
            skeleton: _skeleton(2),
          ),
        ];
    }
  }
}

/// Maps a row key (an [EntranceAnimation] keyed by item id) to the row's new
/// index, so a moved row keeps its element instead of being rebuilt.
int? Function(Key) _indexFinder(Map<int, int> indexById) => (key) {
  if (key is! ValueKey<Object>) return null;
  final value = key.value;
  return value is int ? indexById[value] : null;
};

/// All / Unread chips (the unread chip carries the count).
class _Filters extends StatelessWidget {
  const _Filters({
    required this.unread,
    required this.unreadOnly,
    required this.enabled,
  });

  final int unread;
  final bool unreadOnly;

  /// False while the list loads: the chips show but do nothing yet.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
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
        selected: unreadOnly,
        onSelected: (value) {
          if (!enabled) return;
          context.read<ChatsBloc>().add(ChatsFilterChanged(unreadOnly: value));
        },
      ),
    );
  }
}
