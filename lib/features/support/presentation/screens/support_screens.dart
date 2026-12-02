import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/constants/app_tokens.dart';
import '../../../../core/navigation/app_navigation.dart';
import '../../../../core/text/date_text.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../legal/data/legal_models.dart';
import '../../../legal/presentation/screens/legal_screens.dart';
import '../../data/support_models.dart';
import '../state/support_providers.dart';

const _sentNotice =
    'Thanks! Your request was sent. Our team will reply here, usually within 24 hours.';

/// Contact us (the website's /contact-us): the member's requests with their
/// status, and the way to send a new one.
class SupportRequestsScreen extends ConsumerWidget {
  const SupportRequestsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(supportRequestsProvider);
    final controller = ref.read(supportRequestsProvider.notifier);
    final items = list.items;
    final shown = list.shown;
    return PageScroll(
      onRefresh: controller.refresh,
      children: [
        PageHeading(
          eyebrow: 'SUPPORT & HELP',
          title: 'Contact us',
          subtitle:
              'Get help with your account, coins, earnings, host plan, safety, or technical issues.',
        ),
        GradientButton(
          label: 'Send us a message',
          icon: Icons.mail_outline,
          onPressed: () => context.push(AppRoutes.newSupportRequest),
        ),
        const SizedBox(height: 20),
        Semantics(
          header: true,
          child: const Text(
            'Your requests',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Track and manage your support requests here.',
          style: TextStyle(color: AppTokens.muted, fontSize: 12),
        ),
        const SizedBox(height: 10),
        if (items != null && items.isNotEmpty) ...[
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final filter in SupportFilter.values)
                ChoiceChip(
                  label: Text(
                    '${switch (filter) {
                      SupportFilter.all => 'All',
                      SupportFilter.open => 'Open',
                      SupportFilter.resolved => 'Resolved',
                    }} (${list.count(filter)})',
                  ),
                  selected: list.filter == filter,
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  onSelected: (_) => controller.setFilter(filter),
                ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        if (list.error != null) ...[
          StateNote(
            icon: Icons.lock_outline,
            title: 'Requests unavailable',
            message: list.error!,
            color: AppTokens.gold,
          ),
          const SizedBox(height: 8),
          OutlineButton(
            label: 'Try again',
            icon: Icons.refresh,
            onPressed: list.loading ? null : controller.refresh,
          ),
          const SizedBox(height: 10),
        ],
        if (items == null && list.loading)
          Semantics(
            label: 'Loading your requests…',
            child: const Column(
              children: [
                LoadingSkeleton(height: 86, radius: 22),
                SizedBox(height: 10),
                LoadingSkeleton(height: 86, radius: 22),
              ],
            ),
          )
        else if (items != null && items.isEmpty)
          StateNote(
            icon: Icons.headset_mic_outlined,
            title: 'No requests yet',
            message:
                'When you send us a message, it shows up here with our replies.',
          )
        else if (items != null && shown.isEmpty)
          Text(
            list.filter == SupportFilter.resolved
                ? 'No resolved requests.'
                : 'No open requests.',
            style: const TextStyle(color: AppTokens.muted),
          ),
        for (final item in shown)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _RequestRow(
              item: item,
              onTap: () =>
                  context.push(AppNavigation.supportRequest(item.reference)),
            ),
          ),
        const SizedBox(height: 14),
        const _HelpLinks(),
        const SizedBox(height: 12),
        StateNote(
          icon: Icons.bolt,
          title: 'Typical response time',
          message: 'We usually reply within 24 hours.',
        ),
        const SizedBox(height: 8),
        StateNote(
          icon: Icons.lock_outline,
          title: 'Your privacy matters',
          message:
              'Your message is confidential and only visible to our support team.',
        ),
        const SizedBox(height: 8),
        OutlineButton(
          label: 'How we handle your requests',
          icon: Icons.description_outlined,
          onPressed: () => _showSupportPolicy(context),
        ),
      ],
    );
  }
}

class _RequestRow extends StatelessWidget {
  const _RequestRow({required this.item, required this.onTap});
  final SupportRequestSummary item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final status = item.statusLabel;
    final at = item.lastMessageAt ?? item.createdAt;
    final topic = supportTopicLabel(item.topic);
    final unread = item.unreadCount;
    return Semantics(
      button: true,
      label:
          '${item.subject}, ${status.label}${unread > 0 ? ', $unread new' : ''}. View conversation',
      excludeSemantics: true,
      child: AppCard(
        onTap: onTap,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.subject,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: unread > 0
                                ? FontWeight.w900
                                : FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SupportStatusChip(status: status),
                    ],
                  ),
                  if (item.lastMessage case final last?) ...[
                    const SizedBox(height: 4),
                    Text(
                      last,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppTokens.muted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    [
                      if (at != null) shortDateTime(at),
                      ?topic,
                      if (unread > 0) '$unread new',
                    ].join(' · '),
                    style: TextStyle(
                      color: unread > 0 ? AppTokens.violet : AppTokens.dim,
                      fontSize: 11,
                      fontWeight: unread > 0
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right, color: AppTokens.dim),
          ],
        ),
      ),
    );
  }
}

class SupportStatusChip extends StatelessWidget {
  const SupportStatusChip({required this.status, super.key});
  final SupportStatusLabel status;
  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      SupportStatusLabel.open => AppTokens.gold,
      SupportStatusLabel.inProgress => AppTokens.violet,
      SupportStatusLabel.resolved => AppTokens.good,
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: .14),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Text(
          status.label,
          style: TextStyle(
            color: color,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _HelpLinks extends StatelessWidget {
  const _HelpLinks();
  @override
  Widget build(BuildContext context) => AppCard(
    padding: EdgeInsets.zero,
    child: Column(
      children: [
        ListTile(
          leading: const Icon(
            Icons.menu_book_outlined,
            color: AppTokens.violet,
          ),
          title: const Text('Help & FAQ'),
          subtitle: const Text('Get answers to common questions'),
          trailing: const Icon(Icons.chevron_right, color: AppTokens.dim),
          onTap: () => context.go(AppRoutes.help),
        ),
        ListTile(
          leading: const Icon(Icons.groups_outlined, color: AppTokens.violet),
          title: const Text('Community guidelines'),
          subtitle: const Text('Our rules for a safe community'),
          trailing: const Icon(Icons.chevron_right, color: AppTokens.dim),
          onTap: () => openLegalDocument(context, LegalDocument.guidelines),
        ),
        ListTile(
          leading: const Icon(Icons.shield_outlined, color: AppTokens.violet),
          title: const Text('Safety center'),
          subtitle: const Text('Stay safe and in control'),
          trailing: const Icon(Icons.chevron_right, color: AppTokens.dim),
          onTap: () => context.go(AppRoutes.safety),
        ),
      ],
    ),
  );
}

void _showSupportPolicy(BuildContext context) {
  const points = [
    (
      'Replies come here.',
      'Our team answers in your request in the app, and you get a notification when we reply.',
    ),
    (
      'Response time.',
      'We usually reply within 24 hours. Complex cases, such as payments or account reviews, can take longer.',
    ),
    (
      'Open requests.',
      'You can have up to 5 open requests at a time. Add more details to an existing request instead of opening a new one.',
    ),
    (
      'Resolved requests.',
      'When we mark a request as resolved, you can still reply to it if you need more help.',
    ),
    ('Privacy.', 'Your messages are only visible to the LUVZY support team.'),
    (
      'Stay safe.',
      'We will never ask for your OTP, password, or full card details.',
    ),
  ];
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppTokens.surface,
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'How we handle your requests',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            for (final point in points)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '${point.$1} ',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      TextSpan(
                        text: point.$2,
                        style: const TextStyle(color: AppTokens.muted),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 6),
            GradientButton(
              label: 'Got it',
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The "Send us a message" form: a topic, a subject and a message.
class NewSupportRequestScreen extends ConsumerStatefulWidget {
  const NewSupportRequestScreen({super.key});
  @override
  ConsumerState<NewSupportRequestScreen> createState() =>
      _NewSupportRequestScreenState();
}

class _NewSupportRequestScreenState
    extends ConsumerState<NewSupportRequestScreen> {
  final _subject = TextEditingController();
  final _message = TextEditingController();
  final _subjectFocus = FocusNode();
  final _messageFocus = FocusNode();
  String _topic = defaultSupportTopic;
  bool _subjectTouched = false;
  bool _messageTouched = false;

  SupportFormController get _form => ref.read(supportFormProvider.notifier);

  @override
  void initState() {
    super.initState();
    _subjectFocus.addListener(() {
      if (!_subjectFocus.hasFocus && mounted) {
        _subjectTouched = true;
        _validate(subject: true);
      }
    });
    _messageFocus.addListener(() {
      if (!_messageFocus.hasFocus && mounted) {
        _messageTouched = true;
        _validate(message: true);
      }
    });
  }

  @override
  void dispose() {
    _subject.dispose();
    _message.dispose();
    _subjectFocus.dispose();
    _messageFocus.dispose();
    super.dispose();
  }

  void _validate({bool subject = false, bool message = false}) =>
      _form.validate(
        subject: _subject.text,
        message: _message.text,
        subjectField: subject,
        messageField: message,
      );

  Future<void> _submit() async {
    _subjectTouched = true;
    _messageTouched = true;
    final thread = await _form.submit(
      topic: _topic,
      subject: _subject.text,
      message: _message.text,
    );
    if (!mounted) return;
    final state = ref.read(supportFormProvider);
    if (thread == null) {
      if (state.subjectError != null) {
        _subjectFocus.requestFocus();
      } else if (state.messageError != null) {
        _messageFocus.requestFocus();
      }
      return;
    }
    final list = supportRequestsProvider;
    if (ref.exists(list)) ref.read(list.notifier).refresh();
    showLocalMessage(context, _sentNotice);
    context.pushReplacement(
      AppNavigation.supportRequest(thread.reference),
      extra: thread,
    );
  }

  @override
  Widget build(BuildContext context) {
    final form = ref.watch(supportFormProvider);
    final count = _message.text.trim().runes.length;
    return PageScroll(
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: () => context.canPop()
                ? context.pop()
                : context.go(AppRoutes.contactUs),
            icon: const Icon(Icons.arrow_back),
            label: const Text('All requests'),
            style: TextButton.styleFrom(
              foregroundColor: AppTokens.muted,
              minimumSize: const Size(48, 48),
            ),
          ),
        ),
        PageHeading(
          eyebrow: 'SUPPORT & HELP',
          title: 'Send us a message',
          subtitle:
              'Tell us what you need help with and our support team will get back to you soon.',
        ),
        Semantics(
          header: true,
          child: const Text(
            'Topic',
            style: TextStyle(
              color: AppTokens.muted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final topic in supportTopics)
              ChoiceChip(
                label: Text(topic.$2),
                selected: _topic == topic.$1,
                materialTapTargetSize: MaterialTapTargetSize.padded,
                onSelected: form.submitting
                    ? null
                    : (_) => setState(() => _topic = topic.$1),
              ),
          ],
        ),
        const SizedBox(height: 12),
        StateNote(
          icon: Icons.info_outline,
          title: 'Stay safe',
          message:
              'For your safety, never share your OTP, password, or full card details.',
          color: AppTokens.gold,
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _subject,
          focusNode: _subjectFocus,
          enabled: !form.submitting,
          maxLength: supportSubjectMax,
          textInputAction: TextInputAction.next,
          onChanged: (_) {
            if (_subjectTouched) _validate(subject: true);
          },
          onSubmitted: (_) => _messageFocus.requestFocus(),
          decoration: InputDecoration(
            labelText: 'Subject *',
            hintText: 'What is it about?',
            errorText: form.subjectError,
            errorMaxLines: 3,
            counterText: '',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _message,
          focusNode: _messageFocus,
          enabled: !form.submitting,
          minLines: 5,
          maxLines: 10,
          maxLength: supportMessageMax,
          keyboardType: TextInputType.multiline,
          onChanged: (_) {
            setState(() {});
            if (_messageTouched) _validate(message: true);
          },
          decoration: InputDecoration(
            labelText: 'Message *',
            hintText: 'Tell us what happened and how we can help.',
            alignLabelWithHint: true,
            errorText: form.messageError,
            errorMaxLines: 3,
            counterText: '$count/$supportMessageMax',
          ),
        ),
        if (form.formError != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Semantics(
              liveRegion: true,
              child: Text(
                form.formError!,
                style: const TextStyle(color: AppTokens.danger, fontSize: 13),
              ),
            ),
          ),
        const SizedBox(height: 16),
        GradientButton(
          label: form.submitting ? 'Sending…' : 'Send request',
          icon: Icons.send_rounded,
          onPressed: form.submitting ? null : _submit,
        ),
      ],
    );
  }
}

/// One request as a conversation with the LUVZY team.
class SupportThreadScreen extends ConsumerStatefulWidget {
  const SupportThreadScreen({required this.reference, this.seed, super.key});
  final String reference;

  /// The request just created, shown at once without another load.
  final SupportThread? seed;

  @override
  ConsumerState<SupportThreadScreen> createState() =>
      _SupportThreadScreenState();
}

class _SupportThreadScreenState extends ConsumerState<SupportThreadScreen>
    with WidgetsBindingObserver {
  final _reply = TextEditingController();
  final _scroll = ScrollController();
  late final SupportThreadController _controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = ref.read(supportThreadProvider(widget.reference).notifier);
    final seed = widget.seed;
    if (seed != null) _controller.seed(seed);
    _controller.setActive(true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.setActive(false);
    _reply.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _controller.setActive(state == AppLifecycleState.resumed);
  }

  Future<void> _send() async {
    final sent = await _controller.send(_reply.text);
    if (sent && mounted) _reply.clear();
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
    final reference = widget.reference;
    ref.listen<int>(
      supportThreadProvider(reference).select((state) => state.version),
      (previous, next) => _scrollToBottom(),
    );
    final state = ref.watch(supportThreadProvider(reference));
    final thread = state.thread;
    final back = Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton.icon(
        onPressed: () =>
            context.canPop() ? context.pop() : context.go(AppRoutes.contactUs),
        icon: const Icon(Icons.arrow_back),
        label: const Text('All requests'),
        style: TextButton.styleFrom(
          foregroundColor: AppTokens.muted,
          minimumSize: const Size(48, 48),
        ),
      ),
    );
    if (thread == null) {
      return PageScroll(
        children: [
          back,
          if (state.error != null) ...[
            StateNote(
              icon: Icons.search_off,
              title: state.notFound
                  ? 'Request not found'
                  : 'Request unavailable',
              message: state.error!,
            ),
            if (!state.notFound) ...[
              const SizedBox(height: 8),
              OutlineButton(
                label: 'Retry',
                icon: Icons.refresh,
                onPressed: state.loading ? null : _controller.load,
              ),
            ],
          ] else
            Semantics(
              label: 'Loading the request…',
              child: const LoadingSkeleton(height: 160, radius: 22),
            ),
        ],
      );
    }
    final topic = supportTopicLabel(thread.topic);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 17, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              back,
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(
                          thread.subject,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SupportStatusChip(status: thread.statusLabel),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 8, top: 4),
                child: Text(
                  [
                    thread.reference,
                    ?topic,
                    if (thread.createdAt case final at?) shortDateTime(at),
                  ].join(' · '),
                  style: const TextStyle(color: AppTokens.muted, fontSize: 11),
                ),
              ),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 18),
          child: Divider(color: AppTokens.line, height: 1),
        ),
        Expanded(
          child: RefreshIndicator(
            color: AppTokens.violet,
            onRefresh: _controller.poll,
            child: ListView.builder(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(17, 17, 17, 12),
              itemCount: thread.messages.length + (thread.isResolved ? 1 : 0),
              itemBuilder: (context, index) {
                if (index == thread.messages.length) {
                  return const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Text(
                      'This request was marked as resolved. Reply if you still need help.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppTokens.muted, fontSize: 12),
                    ),
                  );
                }
                return _SupportBubble(message: thread.messages[index]);
              },
            ),
          ),
        ),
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
              if (state.sendError != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      state.sendError!,
                      style: const TextStyle(
                        color: AppTokens.danger,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _reply,
                      enabled: !state.sending,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: supportMessageMax,
                      keyboardType: TextInputType.multiline,
                      onChanged: (_) => _controller.clearSendError(),
                      decoration: const InputDecoration(
                        hintText: 'Write a reply…',
                        counterText: '',
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 15,
                          vertical: 13,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: state.sending ? null : _send,
                    tooltip: 'Send reply to LUVZY Support',
                    icon: state.sending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SupportBubble extends StatelessWidget {
  const _SupportBubble({required this.message});
  final SupportMessage message;
  @override
  Widget build(BuildContext context) {
    final at = message.createdAt;
    final time = at == null ? '' : shortDateTime(at);
    final status = message.mine
        ? (message.readAt != null ? 'Seen' : 'Sent')
        : null;
    return Align(
      alignment: message.mine
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * .8,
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
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!message.mine)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  message.sender,
                  style: const TextStyle(
                    color: Color(0xFFD9B4FF),
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            Text(message.body),
            const SizedBox(height: 4),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Text(
                [time, ?status].where((s) => s.isNotEmpty).join(' · '),
                style: const TextStyle(fontSize: 9, color: Colors.white70),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
