import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/constants/app_tokens.dart';
import '../../../../core/navigation/app_navigation.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../discovery/data/datasources/local_profile_data_source.dart';
import '../../../profile/presentation/state/demo_controller.dart';

class ChatsScreen extends ConsumerWidget {
  const ChatsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(demoControllerProvider);
    final people = <int>{
      ...state.matches,
      ...state.likes,
    }.where((id) => !state.blocked.contains(id)).map(personById).toList();
    return PageScroll(
      children: [
        const PageHeading(
          eyebrow: 'YOUR CONVERSATIONS',
          title: 'Messages',
          subtitle:
              'Talk through things that matter. Demo messages stay locally.',
        ),
        if (people.isEmpty)
          const StateNote(
            icon: Icons.chat_bubble_outline,
            title: 'No conversations yet',
            message:
                'Like a profile or create a demo match to start a sample chat.',
          ),
        ...people.map((person) {
          final thread = state.messages[person.id];
          final latest = thread == null || thread.isEmpty ? null : thread.last;
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AppCard(
              onTap: () => context.go(AppNavigation.conversation(person.id)),
              child: Row(
                children: [
                  ProfileAvatar(person: person, size: 50),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          person.name,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        Text(
                          latest?.text ??
                              'Fictional demo · Messages stay local',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppTokens.muted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: AppTokens.dim),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}

class ChatThreadScreen extends ConsumerStatefulWidget {
  const ChatThreadScreen({required this.personId, super.key});
  final int personId;
  @override
  ConsumerState<ChatThreadScreen> createState() => _ChatThreadScreenState();
}

class _ChatThreadScreenState extends ConsumerState<ChatThreadScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  Timer? _replyTimer;
  bool _replyPending = false;
  @override
  void dispose() {
    _replyTimer?.cancel();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _send() {
    final value = _input.text.trim();
    if (value.isEmpty) {
      showLocalMessage(context, 'Write a message first.');
      return;
    }
    ref
        .read(demoControllerProvider.notifier)
        .sendMessage(widget.personId, value);
    _input.clear();
    setState(() => _replyPending = true);
    _scrollToBottom();
    _replyTimer?.cancel();
    _replyTimer = Timer(const Duration(milliseconds: 1200), () {
      if (!mounted) return;
      ref.read(demoControllerProvider.notifier).addDemoReply(widget.personId);
      setState(() => _replyPending = false);
      _scrollToBottom();
    });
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

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(demoControllerProvider);
    final person = personById(widget.personId);
    final messages = state.messages[widget.personId] ?? const [];
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(17, 8, 17, 10),
          child: Row(
            children: [
              IconButton(
                onPressed: () => context.go(AppRoutes.chats),
                icon: const Icon(Icons.arrow_back),
                tooltip: 'All conversations',
              ),
              ProfileAvatar(person: person, size: 39),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      person.name,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const Text(
                      'Fictional demo · not delivered',
                      style: TextStyle(fontSize: 10, color: AppTokens.muted),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => context.push('/profile/${person.id}'),
                icon: const Icon(Icons.favorite_border),
                tooltip: 'View profile',
              ),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 18),
          child: Divider(color: AppTokens.line, height: 1),
        ),
        Expanded(
          child: messages.isEmpty
              ? const Center(
                  child: StateNote(
                    icon: Icons.chat_outlined,
                    title: 'Say hello',
                    message:
                        'This sample conversation is stored on your device.',
                  ),
                )
              : ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(17, 17, 17, 20),
                  itemCount: messages.length + (_replyPending ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (index == messages.length) {
                      return const Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: EdgeInsets.all(8),
                          child: Text(
                            'Typing…',
                            style: TextStyle(
                              color: AppTokens.dim,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      );
                    }
                    final message = messages[index];
                    return Align(
                      alignment: message.isMine
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.sizeOf(context).width * .77,
                        ),
                        margin: const EdgeInsets.only(bottom: 9),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: message.isMine
                              ? AppTokens.purple.withValues(alpha: .8)
                              : AppTokens.surface2,
                          borderRadius: BorderRadius.only(
                            topLeft: const Radius.circular(17),
                            topRight: const Radius.circular(17),
                            bottomLeft: Radius.circular(
                              message.isMine ? 17 : 4,
                            ),
                            bottomRight: Radius.circular(
                              message.isMine ? 4 : 17,
                            ),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(message.text),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${message.sentAt.hour.toString().padLeft(2, '0')}:${message.sentAt.minute.toString().padLeft(2, '0')} · demo',
                              style: const TextStyle(
                                fontSize: 9,
                                color: Colors.white70,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            12,
            7,
            12,
            MediaQuery.viewInsetsOf(context).bottom > 0 ? 8 : 12,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: _input,
                  minLines: 1,
                  maxLines: 4,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(),
                  decoration: const InputDecoration(
                    hintText: 'Write a message…',
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 13,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                onPressed: _send,
                icon: const Icon(Icons.send_rounded),
                tooltip: 'Send demo message',
              ),
            ],
          ),
        ),
      ],
    );
  }
}
