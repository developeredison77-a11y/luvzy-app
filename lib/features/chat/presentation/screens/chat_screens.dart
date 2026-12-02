import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/constants/app_tokens.dart';
import '../../../../core/text/english_text.dart';
import '../../../../core/navigation/app_navigation.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../calls/presentation/widgets/peer_avatar.dart';
import '../../../wallet/presentation/state/wallet_providers.dart';
import '../../data/chat_models.dart';
import '../state/chat_providers.dart';
import '../widgets/chat_block_dialog.dart';

class ChatsScreen extends ConsumerStatefulWidget {
  const ChatsScreen({super.key});
  @override
  ConsumerState<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends ConsumerState<ChatsScreen> {
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted) ref.read(conversationsProvider.notifier).setSearch(value);
    });
  }

  @override
  Widget build(BuildContext context) {
    final chats = ref.watch(conversationsProvider);
    final controller = ref.read(conversationsProvider.notifier);
    return PageScroll(
      children: [
        PageHeading(
          eyebrow: 'YOUR CONVERSATIONS',
          title: 'Messages',
          subtitle: 'Talk through things that matter.',
        ),
        TextField(
          onChanged: _onSearch,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            hintText: 'Search conversations',
          ),
        ),
        const SizedBox(height: 12),
        if (chats.loading && chats.items.isEmpty)
          const Column(
            children: [
              LoadingSkeleton(height: 70, radius: 22),
              SizedBox(height: 10),
              LoadingSkeleton(height: 70, radius: 22),
            ],
          )
        else if (chats.error != null && chats.items.isEmpty) ...[
          StateNote(
            icon: Icons.lock_outline,
            title: 'Messages unavailable',
            message: chats.error!,
          ),
          const SizedBox(height: 8),
          OutlineButton(
            label: 'Retry',
            icon: Icons.refresh,
            onPressed: controller.refresh,
          ),
        ] else if (chats.isEmpty)
          StateNote(
            icon: Icons.chat_bubble_outline,
            title: EnglishText.instance.t(
              chats.search.trim().isEmpty
                  ? 'chat.list.empty_title'
                  : 'chat.list.search_empty_title',
            ),
            message: EnglishText.instance.t(
              chats.search.trim().isEmpty
                  ? 'chat.list.empty_message'
                  : 'chat.list.search_empty_message',
            ),
          ),
        ...chats.items.map(
          (chat) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AppCard(
              onTap: () => context.go(AppNavigation.conversation(chat.id)),
              child: Row(
                children: [
                  PeerAvatar(
                    name: chat.participant.name,
                    photoUrl: chat.participant.photo,
                    size: 50,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          chat.participant.name,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        Text(
                          chat.latestMessage == null
                              ? 'Say hello'
                              : chat.latestMessage!.mine
                              ? EnglishText.instance.t(
                                  'chat.list.latest_mine',
                                  {'message': chat.latestMessage!.body},
                                )
                              : chat.latestMessage!.body,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: chat.unreadCount > 0
                                ? AppTokens.text
                                : AppTokens.muted,
                            fontWeight: chat.unreadCount > 0
                                ? FontWeight.w700
                                : FontWeight.w400,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (chat.unreadCount > 0) ...[
                    Semantics(
                      label: EnglishText.instance.t('chat.list.unread', {
                        'count': chat.unreadCount,
                      }),
                      child: CircleAvatar(
                        radius: 10,
                        backgroundColor: AppTokens.violet,
                        child: Text(
                          chat.unreadCount > 9 ? '9+' : '${chat.unreadCount}',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                  ],
                  const Icon(Icons.chevron_right, color: AppTokens.dim),
                ],
              ),
            ),
          ),
        ),
        if (chats.hasMore)
          OutlineButton(
            label: chats.loadingMore ? 'Loading…' : 'Load more',
            onPressed: chats.loadingMore ? null : controller.loadMore,
          ),
      ],
    );
  }
}

class ChatThreadScreen extends ConsumerStatefulWidget {
  const ChatThreadScreen({required this.conversationId, super.key});
  final int conversationId;
  @override
  ConsumerState<ChatThreadScreen> createState() => _ChatThreadScreenState();
}

class _ChatThreadScreenState extends ConsumerState<ChatThreadScreen>
    with WidgetsBindingObserver {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  late final ChatThreadController _controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = ref.read(chatThreadProvider(widget.conversationId).notifier);
    _controller.setActive(true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.setActive(false);
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Polling only runs while the thread is on screen and the app is in the
  /// foreground.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _controller.setActive(state == AppLifecycleState.resumed);
  }

  Future<void> _send() async {
    final outcome = await _controller.send(_input.text);
    if (!mounted) return;
    switch (outcome) {
      case SendOutcome.empty:
        showLocalMessage(context, 'Write a message first.');
      case SendOutcome.sent:
        _input.clear();
      case SendOutcome.rejected || SendOutcome.failed:
        break; // The server's reason is shown under the field.
    }
  }

  Future<void> _buyExtension(ChatConversation conversation) async {
    final offer = conversation.messaging.extension;
    if (offer == null) return;
    final yes = await showConfirmDialog(
      context,
      title: 'Get more messages?',
      message: EnglishText.instance.t('chat.extension.message', {
        'coins': offer.coins,
        'messages': offer.messages,
        'name': conversation.participant.name,
      }),
      confirm: 'Buy messages',
    );
    if (yes != true || !mounted) return;
    final ok = await _controller.buyExtension();
    if (!mounted) return;
    if (ok) {
      showLocalMessage(
        context,
        EnglishText.instance.t('chat.extension.added', {
          'messages': offer.messages,
        }),
      );
    }
  }

  Future<void> _block(ChatConversation conversation) async {
    final name = conversation.participant.name;
    var everywhere = false;
    final scope = await showChatBlockDialog(
      context,
      name: name,
      onConfirm: (scope) async {
        final outcome = await _controller.block(scope);
        everywhere = outcome.blockedEverywhere;
        return outcome.error;
      },
    );
    if (scope == null || !mounted) return;
    if (everywhere || scope == 'all') {
      _leaveBlocked(name);
      return;
    }
    _input.clear();
    showLocalMessage(
      context,
      "You blocked messages from $name. They can't message you, and you can't message them.",
    );
  }

  Future<void> _unblockMessages(ChatConversation conversation) async {
    final name = conversation.participant.name;
    final outcome = await _controller.unblockMessages();
    if (!mounted || outcome.error != null) return;
    if (outcome.blockedEverywhere) {
      _leaveBlocked(name);
      return;
    }
    showLocalMessage(
      context,
      'You unblocked messages from $name. You can message each other again.',
    );
  }

  /// Blocked on LUVZY: the conversation is gone for both members.
  void _leaveBlocked(String name) {
    showLocalMessage(
      context,
      "$name is blocked on LUVZY. They can't see your profile or contact you. Unblock anytime in the Safety center.",
    );
    context.go(AppRoutes.chats);
  }

  void _scrollToBottom() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (_scroll.hasClients) {
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    }
  });

  String _time(BuildContext context, DateTime at) => MaterialLocalizations.of(
    context,
  ).formatTimeOfDay(TimeOfDay.fromDateTime(at), alwaysUse24HourFormat: true);

  @override
  Widget build(BuildContext context) {
    final id = widget.conversationId;
    ref.listen<int>(
      chatThreadProvider(id).select((thread) => thread.version),
      (previous, next) => _scrollToBottom(),
    );
    final thread = ref.watch(chatThreadProvider(id));
    final conversation = thread.conversation;
    final participant = conversation?.participant;
    final allowance = conversation?.messaging ?? ChatAllowance.open;
    final readThrough = conversation?.readThroughId ?? 0;
    final locked = !allowance.unlimited && allowance.limitReached;
    final remaining = allowance.remaining;
    final blockedBy = allowance.blocked;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(17, 8, 17, 10),
          child: Row(
            children: [
              IconButton(
                onPressed: () => context.go(AppRoutes.chats),
                icon: const Icon(Icons.arrow_back),
                tooltip: EnglishText.instance.t(
                  'chat.thread.all_conversations',
                ),
              ),
              PeerAvatar(
                name: participant?.name ?? '',
                photoUrl: participant?.photo,
                size: 39,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      participant?.name ?? 'Conversation',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    if (!allowance.unlimited && remaining != null)
                      Text(
                        locked
                            ? EnglishText.instance.t(
                                'chat.thread.limit_reached',
                              )
                            : EnglishText.instance.t(
                                'chat.thread.messages_left',
                                {'count': remaining},
                              ),
                        style: const TextStyle(
                          fontSize: 10,
                          color: AppTokens.muted,
                        ),
                      ),
                  ],
                ),
              ),
              if (participant != null)
                IconButton(
                  onPressed: () =>
                      context.push(AppNavigation.profile(participant.id)),
                  icon: const Icon(Icons.favorite_border),
                  tooltip: 'View profile',
                ),
              if (conversation != null)
                PopupMenuButton<String>(
                  tooltip: 'More options',
                  icon: const Icon(Icons.more_vert),
                  color: AppTokens.surface2,
                  onSelected: (value) => value == 'unblock'
                      ? _unblockMessages(conversation)
                      : _block(conversation),
                  itemBuilder: (context) => [
                    if (allowance.blocked == ChatBlockedBy.me)
                      const PopupMenuItem(
                        value: 'unblock',
                        child: ListTile(
                          leading: Icon(Icons.block, color: AppTokens.danger),
                          title: Text('Unblock messages'),
                          contentPadding: EdgeInsets.zero,
                        ),
                      )
                    else
                      PopupMenuItem(
                        value: 'block',
                        child: ListTile(
                          leading: const Icon(
                            Icons.block,
                            color: AppTokens.danger,
                          ),
                          title: Text('Block ${conversation.participant.name}'),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 18),
          child: Divider(color: AppTokens.line, height: 1),
        ),
        if (conversation != null &&
            blockedBy == null &&
            (locked || allowance.lowOnMessages))
          Padding(
            padding: const EdgeInsets.fromLTRB(17, 10, 17, 0),
            child: _AllowanceBanner(
              conversation: conversation,
              buying: thread.buying,
              walletShortfall: thread.walletShortfall,
              onBuy: () => _buyExtension(conversation),
              onTopUp: () => context.go(AppRoutes.wallet),
            ),
          ),
        Expanded(child: _messages(thread, readThrough)),
        Padding(
          padding: EdgeInsets.fromLTRB(
            12,
            7,
            12,
            MediaQuery.viewInsetsOf(context).bottom > 0 ? 8 : 12,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (thread.sendError != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
                  child: Text(
                    thread.sendError!,
                    style: const TextStyle(
                      color: AppTokens.danger,
                      fontSize: 12,
                    ),
                  ),
                ),
              if (conversation != null && blockedBy != null)
                _BlockedBar(
                  message: blockedBy == ChatBlockedBy.me
                      ? 'You blocked messages from ${conversation.participant.name}.'
                      : "You can't send messages in this chat.",
                  unblocking: thread.unblocking,
                  onUnblock: blockedBy == ChatBlockedBy.me
                      ? () => _unblockMessages(conversation)
                      : null,
                )
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _input,
                        enabled: !locked && conversation != null,
                        minLines: 1,
                        maxLines: 4,
                        maxLength: 2000,
                        textInputAction: TextInputAction.send,
                        onChanged: (_) => _controller.clearSendError(),
                        onSubmitted: (_) => _send(),
                        decoration: InputDecoration(
                          hintText: locked
                              ? EnglishText.instance.t(
                                  'chat.thread.limit_reached',
                                )
                              : 'Write a message…',
                          counterText: '',
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 15,
                            vertical: 13,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      onPressed:
                          thread.sending || locked || conversation == null
                          ? null
                          : _send,
                      icon: thread.sending
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.send_rounded),
                      tooltip: 'Send message',
                    ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _messages(ThreadState thread, int readThrough) {
    if (thread.loading && thread.messages.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (thread.error != null && thread.conversation == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              StateNote(
                icon: Icons.lock_outline,
                title: 'Conversation unavailable',
                message: thread.error!,
              ),
              const SizedBox(height: 8),
              OutlineButton(
                label: 'Retry',
                icon: Icons.refresh,
                onPressed: _controller.load,
              ),
            ],
          ),
        ),
      );
    }
    final messages = thread.messages;
    if (messages.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: StateNote(
            icon: Icons.chat_outlined,
            title: 'Say hello',
            message: 'Send a message to start the conversation.',
          ),
        ),
      );
    }
    final offset = thread.hasOlder ? 1 : 0;
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(17, 17, 17, 20),
      itemCount: messages.length + offset,
      itemBuilder: (context, index) {
        if (offset == 1 && index == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Center(
              child: TextButton(
                onPressed: thread.loadingOlder ? null : _controller.loadOlder,
                child: Text(
                  thread.loadingOlder ? 'Loading…' : 'Load earlier messages',
                ),
              ),
            ),
          );
        }
        final message = messages[index - offset];
        final read = message.readAt != null || message.id <= readThrough;
        return Align(
          alignment: message.mine
              ? AlignmentDirectional.centerEnd
              : AlignmentDirectional.centerStart,
          child: Container(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * .77,
            ),
            margin: const EdgeInsets.only(bottom: 9),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: message.mine
                  ? AppTokens.purple.withValues(alpha: .8)
                  : AppTokens.surface2,
              borderRadius: BorderRadiusDirectional.only(
                topStart: const Radius.circular(17),
                topEnd: const Radius.circular(17),
                bottomStart: Radius.circular(message.mine ? 17 : 4),
                bottomEnd: Radius.circular(message.mine ? 4 : 17),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(message.body),
                ),
                const SizedBox(height: 4),
                Text(
                  message.mine
                      ? EnglishText.instance.t('chat.thread.time_status', {
                          'time': _time(context, message.createdAt),
                          'status': EnglishText.instance.t(
                            read ? 'chat.tick.read' : 'chat.tick.sent',
                          ),
                        })
                      : _time(context, message.createdAt),
                  style: const TextStyle(fontSize: 9, color: Colors.white70),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Shown instead of the composer while messages are blocked.
class _BlockedBar extends StatelessWidget {
  const _BlockedBar({
    required this.message,
    required this.unblocking,
    this.onUnblock,
  });
  final String message;
  final bool unblocking;

  /// Null when the other member blocked messages (only they can undo it).
  final VoidCallback? onUnblock;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: AppCard(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      child: Row(
        children: [
          const Icon(Icons.block, color: AppTokens.muted, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(message, style: const TextStyle(fontSize: 13)),
            ),
          ),
          if (onUnblock != null)
            TextButton(
              onPressed: unblocking ? null : onUnblock,
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              child: Text(unblocking ? 'Unblocking…' : 'Unblock'),
            ),
        ],
      ),
    ),
  );
}

/// Low-message warning, and the purchase prompt once the limit is reached.
class _AllowanceBanner extends ConsumerWidget {
  const _AllowanceBanner({
    required this.conversation,
    required this.buying,
    required this.walletShortfall,
    required this.onBuy,
    required this.onTopUp,
  });
  final ChatConversation conversation;
  final bool buying;
  final bool walletShortfall;
  final VoidCallback onBuy;
  final VoidCallback onTopUp;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final allowance = conversation.messaging;
    final name = conversation.participant.name;
    if (!allowance.limitReached) {
      final left = allowance.remaining ?? 0;
      return StateNote(
        icon: Icons.chat_bubble_outline,
        title: 'Running low on messages',
        message: EnglishText.instance.t('chat.banner.low_message', {
          'count': left,
          'name': name,
        }),
        color: AppTokens.gold,
      );
    }
    final offer = allowance.extension;
    if (offer == null) {
      return StateNote(
        icon: Icons.lock_outline,
        title: 'Message limit reached',
        message: EnglishText.instance.t('chat.banner.limit_message', {
          'name': name,
        }),
        color: AppTokens.gold,
      );
    }
    final balance = ref.watch(walletBalanceProvider) ?? offer.walletBalance;
    final short = walletShortfall || balance < offer.coins;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.chat_bubble_outline, color: AppTokens.gold),
              const SizedBox(width: 10),
              Text(
                short ? 'Not enough coins' : 'Continue chatting',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            EnglishText.instance.t(
              short ? 'chat.banner.short_message' : 'chat.banner.offer_message',
              {
                'messages': offer.messages,
                'coins': offer.coins,
                'balance': balance,
                'name': name,
              },
            ),
            style: const TextStyle(color: AppTokens.muted, fontSize: 12),
          ),
          const SizedBox(height: 10),
          if (short)
            GradientButton(
              compact: true,
              label: 'Add coins',
              icon: Icons.monetization_on_outlined,
              onPressed: onTopUp,
            )
          else
            GradientButton(
              compact: true,
              label: buying
                  ? 'Buying…'
                  : EnglishText.instance.t('chat.banner.get_messages', {
                      'messages': offer.messages,
                    }),
              icon: Icons.add_comment_outlined,
              onPressed: buying ? null : onBuy,
            ),
        ],
      ),
    );
  }
}
