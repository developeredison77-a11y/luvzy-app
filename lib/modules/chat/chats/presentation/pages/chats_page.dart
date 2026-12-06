import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/empty_state.dart';
import '../../../../../shared/widgets/error_note.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../../../shared/widgets/skeletons.dart';
import '../../../../../shared/widgets/busy_spinner.dart';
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
  Timer? _debounce;

  @override
  void dispose() {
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
    return BlocConsumer<ChatsBloc, ChatsState>(
      listenWhen: (previous, current) =>
          current is ChatsLoaded &&
          current.loadMoreFailure != null &&
          (previous is! ChatsLoaded ||
              previous.loadMoreFailure != current.loadMoreFailure),
      listener: (context, state) {
        final failure = (state as ChatsLoaded).loadMoreFailure;
        if (failure != null) {
          AppToast.error(context, appText.failureMessage(failure));
        }
      },
      builder: (context, state) => PageScroll(
        onRefresh: _refresh,
        children: [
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
          if (state is ChatsLoaded) _Filters(state: state),
          ..._body(context, state),
        ],
      ),
    );
  }

  List<Widget> _body(BuildContext context, ChatsState state) {
    final l10n = appText;
    final bloc = context.read<ChatsBloc>();
    switch (state) {
      case ChatsInitial() || ChatsLoading():
        return const [_ChatsSkeleton()];
      case ChatsFailure(:final failure):
        return [
          ErrorNote(
            title: l10n.chatListUnavailableTitle,
            message: l10n.failureMessage(failure),
            onRetry: () => bloc.add(const ChatsRetried()),
          ),
        ];
      case ChatsLoaded():
        final visible = state.visible;
        final searching = state.search.isNotEmpty;
        return [
          if (visible.isEmpty && !state.hasMore)
            EmptyState(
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
          for (final conversation in visible)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: ConversationTile(
                key: ValueKey(conversation.id),
                conversation: conversation,
                onTap: () => context.push(AppRoutes.threadFor(conversation.id)),
              ),
            ),
          if (state.loadingMore)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Semantics(
                  label: l10n.commonLoading,
                  child: const BusySpinner(color: Palette.violet),
                ),
              ),
            )
          else if (state.hasMore)
            AppOutlineButton(
              label: l10n.commonLoadMore,
              icon: Icons.expand_more_rounded,
              onPressed: () => bloc.add(const ChatsLoadMoreRequested()),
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
    final colors = AppColors.of(context);
    final unread = state.unreadTotal;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          ChoiceChip(
            label: Text(l10n.chatListFilterAll),
            selected: !state.unreadOnly,
            onSelected: (_) =>
                bloc.add(const ChatsFilterChanged(unreadOnly: false)),
            labelStyle: TextStyle(color: colors.textPrimary),
          ),
          ChoiceChip(
            label: Text(
              unread > 0
                  ? l10n.chatListFilterUnreadCount(unread)
                  : l10n.chatListFilterUnread,
            ),
            selected: state.unreadOnly,
            onSelected: (_) =>
                bloc.add(const ChatsFilterChanged(unreadOnly: true)),
            labelStyle: TextStyle(color: colors.textPrimary),
          ),
        ],
      ),
    );
  }
}

/// First-load placeholder shaped like the conversation rows: avatar, name,
/// last message and a trailing time pill.
class _ChatsSkeleton extends StatelessWidget {
  const _ChatsSkeleton();

  @override
  Widget build(BuildContext context) => Semantics(
    label: appText.commonLoading,
    child: ExcludeSemantics(
      child: SkeletonShimmer(
        child: Column(
          children: [
            for (var i = 0; i < 6; i++)
              const SkeletonListTile(avatar: 52, trailing: true),
          ],
        ),
      ),
    ),
  );
}
