import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/confirm_dialog.dart';
import '../../../../../shared/widgets/page_failure.dart';
import '../../../../../shared/widgets/member_avatar.dart';
import '../../../../../shared/widgets/pagination/load_more_trigger.dart';
import '../../../../../shared/widgets/pagination/pagination_footer.dart';
import '../../../../../shared/widgets/skeletons.dart';
import '../../../../calls/domain/entities/call_record.dart';
import '../../../../calls/domain/entities/call_target.dart';
import '../../../../calls/live_call/presentation/start_call.dart';
import '../../../../safety/domain/entities/blocked_member.dart';
import '../../../../safety/report/presentation/widgets/report_member_sheet.dart';
import '../../../../safety/safety_module.dart';
import '../../../domain/entities/chat_conversation.dart';
import '../../../domain/entities/chat_message.dart';
import '../bloc/thread_bloc.dart';
import '../bloc/thread_event.dart';
import '../bloc/thread_state.dart';
import '../widgets/allowance_banner.dart';
import '../widgets/blocked_bar.dart';
import '../widgets/chat_off_bar.dart';
import '../widgets/chat_block_dialog.dart';
import '../widgets/message_bubble.dart';
import '../widgets/thread_composer.dart';

/// What is known about the other member before the conversation loads
/// (from the screen that opened the chat).
class ThreadSeed {
  const ThreadSeed({this.name, this.photoUrl});

  final String? name;
  final String? photoUrl;
}

/// One conversation: header with calls and menu, messages, allowance
/// banner, composer or the blocked bar. Website: Chats page (thread side).
class ThreadPage extends StatefulWidget {
  const ThreadPage({this.seed = const ThreadSeed(), super.key});

  final ThreadSeed seed;

  @override
  State<ThreadPage> createState() => _ThreadPageState();
}

enum _Menu { profile, report, block, unblock }

class _ThreadPageState extends State<ThreadPage> with WidgetsBindingObserver {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  bool _resumed = true;
  bool _visible = true;
  bool? _lastForeground;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A route above this page switches its tickers off.
    _visible = TickerMode.of(context);
    _syncForeground();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _resumed = state == AppLifecycleState.resumed;
    _syncForeground();
  }

  /// Polling and marking read only run while the thread is on screen with
  /// the app in the foreground.
  void _syncForeground() {
    final foreground = _resumed && _visible;
    if (_lastForeground == foreground) return;
    _lastForeground = foreground;
    context.read<ThreadBloc>().add(
      ThreadForegroundChanged(foreground: foreground),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toBottom({required bool force}) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_scroll.hasClients) return;
        if (!force && _scroll.offset > 160) return;
        _scroll.animateTo(
          0,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      });

  void _back() =>
      context.canPop() ? context.pop() : context.go(AppRoutes.chats);

  void _onState(BuildContext context, ThreadState state) {
    final l10n = appText;
    if (state is! ThreadReady) return;
    final name = state.conversation.participant.name;
    switch (state) {
      case ThreadMessageSent():
        _input.clear();
      case ThreadExtensionBought(:final messagesAdded):
        AppToast.success(context, l10n.chatExtensionAdded(messagesAdded));
      case ThreadMessagesBlocked():
        _input.clear();
        AppToast.success(context, l10n.chatBlockDoneMessages(name));
      case ThreadMessagesUnblocked():
        AppToast.success(context, l10n.chatUnblockDone(name));
      case ThreadBlockedEverywhere():
        AppToast.success(context, l10n.chatBlockDoneEverywhere(name));
        context.go(AppRoutes.chats);
      case ThreadActionFailed(:final action, :final actionFailure):
        if (action != ThreadAction.block) {
          AppToast.error(context, l10n.failureMessage(actionFailure));
        }
      default:
        break;
    }
  }

  Future<void> _buy(ThreadReady state) async {
    final offer = state.conversation.messaging.extension;
    if (offer == null) return;
    final l10n = appText;
    final bloc = context.read<ThreadBloc>();
    final yes = await showConfirmDialog(
      context,
      title: l10n.chatExtensionTitle,
      message:
          '${l10n.chatExtensionMessage(offer.coins, offer.messages, state.conversation.participant.name)}\n'
          '${l10n.chatExtensionBalanceAfter(offer.walletBalance - offer.coins)}',
      confirm: l10n.chatExtensionConfirm,
    );
    if (yes == true) bloc.add(const ThreadExtensionRequested());
  }

  Future<void> _report(ThreadReady state) async {
    final conversation = state.conversation;
    final bloc = context.read<ThreadBloc>();
    // The member's newest messages from the other member go with the report
    // (the server accepts at most 20).
    final incoming = [
      for (final message in state.messages.reversed)
        if (!message.mine) message.id,
    ].take(20).toList();
    final outcome = await SafetySheets.report(
      context,
      ReportTarget(
        userId: conversation.participant.id,
        name: conversation.participant.name,
        blockScope: BlockScope.chat,
        conversationId: conversation.id,
        messageIds: incoming,
      ),
    );
    if (outcome?.blocked == true) bloc.add(const ThreadRefreshRequested());
  }

  Future<void> _block(ThreadReady state) {
    final bloc = context.read<ThreadBloc>();
    return showDialog<void>(
      context: context,
      builder: (_) => BlocProvider.value(
        value: bloc,
        child: ChatBlockDialog(name: state.conversation.participant.name),
      ),
    );
  }

  void _call(ChatConversation conversation, CallType type) {
    final participant = conversation.participant;
    final rate = type == CallType.video
        ? participant.videoRate
        : participant.audioRate;
    startCall(
      context,
      StartCallRequest.callee(
        participant.id,
        type: type,
        peerName: participant.name,
        peerPhoto: participant.photoUrl,
        peerAge: participant.age,
        rate: rate > 0 ? rate : null,
        free: rate <= 0,
        balance: conversation.messaging.walletBalance,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => BlocConsumer<ThreadBloc, ThreadState>(
    listenWhen: (previous, current) =>
        current is ThreadReady &&
        (_isOutcome(current) ||
            (previous is ThreadReady && previous.tick != current.tick)),
    listener: (context, state) {
      _onState(context, state);
      if (state is ThreadReady) {
        final previousTick = _lastTick;
        _lastTick = state.tick;
        if (state is ThreadMessageSent) {
          _toBottom(force: true);
        } else if (state.tick != previousTick) {
          _toBottom(force: false);
        }
      }
    },
    builder: (context, state) => Scaffold(
      appBar: _appBar(context, state),
      body: SafeArea(child: _body(context, state)),
    ),
  );

  int _lastTick = 0;

  /// A one-off result the page reacts to (toast, clear the field, leave).
  static bool _isOutcome(ThreadReady state) =>
      state is ThreadMessageSent ||
      state is ThreadExtensionBought ||
      state is ThreadMessagesBlocked ||
      state is ThreadMessagesUnblocked ||
      state is ThreadBlockedEverywhere ||
      state is ThreadActionFailed;

  PreferredSizeWidget _appBar(BuildContext context, ThreadState state) {
    final l10n = appText;
    final conversation = state is ThreadReady ? state.conversation : null;
    final participant = conversation?.participant;
    final name = participant?.name.isNotEmpty == true
        ? participant!.name
        : (widget.seed.name?.isNotEmpty == true
              ? widget.seed.name!
              : l10n.chatThreadConversation);
    final photo = participant?.photoUrl ?? widget.seed.photoUrl;
    final allowance = conversation?.messaging;
    final colors = AppColors.of(context);
    return AppBar(
      automaticallyImplyLeading: false,
      titleSpacing: 0,
      leading: IconButton(
        tooltip: l10n.chatThreadAllConversations,
        icon: const Icon(Icons.arrow_back_rounded),
        onPressed: _back,
      ),
      // The photo and name open the member's profile.
      title: InkWell(
        onTap: participant == null ? null : () => _openProfile(participant.id),
        borderRadius: BorderRadius.circular(12),
        child: Row(
          children: [
            MemberAvatar(name: name, photoUrl: photo, size: 38),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Styles.quicksand16Bold,
                  ),
                  if (allowance != null &&
                      allowance.isMetered &&
                      allowance.blocked == null &&
                      allowance.chatOff == null &&
                      allowance.remaining != null)
                    Text(
                      allowance.locked
                          ? l10n.chatThreadLimitReached
                          : l10n.chatThreadMessagesLeft(allowance.remaining!),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Styles.quicksand11.copyWith(
                        color: colors.textMuted,
                      ),
                    ),
                  if (allowance != null &&
                      allowance.package != null &&
                      allowance.blocked == null &&
                      allowance.chatOff == null)
                    Text(
                      l10n.chatAllowancePackage(
                        allowance.package!.coins,
                        allowance.package!.messages,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Styles.quicksand11.copyWith(color: colors.textDim),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        if (conversation != null &&
            participant != null &&
            conversation.canCallHost &&
            allowance?.blocked == null) ...[
          if (participant.videoEnabled)
            IconButton(
              tooltip: l10n.chatThreadVideoCall,
              icon: const Icon(Icons.videocam_outlined),
              onPressed: () => _call(conversation, CallType.video),
            ),
          if (participant.audioEnabled)
            IconButton(
              tooltip: l10n.chatThreadAudioCall,
              icon: const Icon(Icons.call_outlined),
              onPressed: () => _call(conversation, CallType.audio),
            ),
        ],
        if (state is ThreadReady) _menu(context, state),
      ],
    );
  }

  /// Full screen on top of this conversation; Back returns here.
  void _openProfile(int memberId) =>
      context.push(AppRoutes.memberProfileFullFor(memberId));

  Widget _menu(BuildContext context, ThreadReady state) {
    final l10n = appText;
    final conversation = state.conversation;
    final name = conversation.participant.name;
    return PopupMenuButton<_Menu>(
      tooltip: l10n.chatThreadMenuTooltip,
      icon: const Icon(Icons.more_vert_rounded),
      onSelected: (value) {
        switch (value) {
          case _Menu.profile:
            _openProfile(conversation.participant.id);
          case _Menu.report:
            _report(state);
          case _Menu.block:
            _block(state);
          case _Menu.unblock:
            context.read<ThreadBloc>().add(const ThreadUnblockRequested());
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem(
          value: _Menu.profile,
          child: Text(l10n.chatThreadViewProfile),
        ),
        PopupMenuItem(
          value: _Menu.report,
          child: Text(l10n.chatThreadMenuReport),
        ),
        if (conversation.messaging.blockedByMe)
          PopupMenuItem(
            value: _Menu.unblock,
            child: Text(
              l10n.chatThreadMenuUnblock,
              style: const TextStyle(color: Palette.danger),
            ),
          )
        else
          PopupMenuItem(
            value: _Menu.block,
            child: Text(
              l10n.chatThreadMenuBlock(name),
              style: const TextStyle(color: Palette.danger),
            ),
          ),
      ],
    );
  }

  Widget _body(BuildContext context, ThreadState state) {
    final l10n = appText;
    switch (state) {
      case ThreadInitial() || ThreadLoading():
        return const _ThreadSkeleton();
      case ThreadFailure(:final failure):
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: PageFailure(
              scrollable: true,
              title: l10n.chatThreadUnavailableTitle,
              failure: failure,
              onRetry: () =>
                  context.read<ThreadBloc>().add(const ThreadRetried()),
            ),
          ),
        );
      case ThreadReady():
        return _ready(context, state);
    }
  }

  Widget _ready(BuildContext context, ThreadReady state) {
    final l10n = appText;
    final bloc = context.read<ThreadBloc>();
    final conversation = state.conversation;
    final allowance = conversation.messaging;
    final name = conversation.participant.name;
    final blocked = allowance.blocked != null;
    final chatOff = allowance.chatOff != null;
    final showBanner =
        !blocked &&
        !chatOff &&
        (allowance.locked ||
            allowance.startBlocked ||
            allowance.lowOnMessages ||
            allowance.needsRecharge ||
            (allowance.chargePaused && allowance.limitReached));
    final failure = state.failure;
    final colors = AppColors.of(context);
    final String hint;
    if (allowance.locked) {
      final offer = allowance.extension;
      hint = (offer != null && !offer.affordable) || allowance.needsRecharge
          ? l10n.chatThreadLimitReached
          : l10n.chatThreadLimitUnavailable;
    } else {
      hint = l10n.chatThreadInputHint;
    }
    return Column(
      children: [
        if (showBanner)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: AllowanceBanner(
              conversation: conversation,
              buying: state.busy == ThreadBusy.buying,
              shortfall: state.shortfall,
              onBuy: () => _buy(state),
              onTopUp: () => context.push(AppRoutes.wallet),
            ),
          ),
        Expanded(child: _messages(context, state)),
        Padding(
          padding: EdgeInsets.fromLTRB(
            12,
            6,
            12,
            MediaQuery.viewInsetsOf(context).bottom > 0 ? 8 : 12,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (failure != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      failure.fieldError('body') ??
                          l10n.failureMessage(failure),
                      style: Styles.quicksand12.copyWith(color: Palette.danger),
                    ),
                  ),
                )
              else if (!blocked && !chatOff)
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
                  child: Text(
                    l10n.chatThreadSafetyNote,
                    style: Styles.quicksand11.copyWith(color: colors.textDim),
                  ),
                ),
              if (blocked)
                BlockedBar(
                  name: name,
                  blockedByMe: allowance.blockedByMe,
                  unblocking: state.busy == ThreadBusy.unblocking,
                  onUnblock: allowance.blockedByMe
                      ? () => bloc.add(const ThreadUnblockRequested())
                      : null,
                )
              else if (chatOff)
                ChatOffBar(
                  byMe: allowance.chatOffByMe,
                  onOpenSettings: allowance.chatOffByMe
                      ? () => context.push(AppRoutes.settings)
                      : null,
                )
              else
                ThreadComposer(
                  controller: _input,
                  hint: hint,
                  enabled: !allowance.locked && !allowance.startBlocked,
                  sending: state.busy == ThreadBusy.sending,
                  onChanged: () => bloc.add(const ThreadDraftChanged()),
                  onSend: () => bloc.add(ThreadSendRequested(_input.text)),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _messages(BuildContext context, ThreadReady state) {
    final l10n = appText;
    final messages = state.messages;
    if (messages.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.chatEmptySayHello, style: Styles.quicksand16Bold),
              const SizedBox(height: 6),
              Text(
                l10n.chatThreadEmptyMessage,
                textAlign: TextAlign.center,
                style: Styles.quicksand13.copyWith(
                  color: AppColors.of(context).textMuted,
                ),
              ),
            ],
          ),
        ),
      );
    }
    final readThrough = state.conversation.readThroughId ?? 0;
    final deliveredThrough = state.conversation.deliveredThroughId ?? 0;
    // The top row (the last item of the reversed list) shows the older page
    // loading or its failure; otherwise older messages load by themselves.
    final topRow = state.loadingOlder || state.olderFailure != null;
    final count = messages.length + (topRow ? 1 : 0);
    // Newest at the bottom: the list is reversed, so the top row is the last
    // item and `extentAfter` is the distance to the older messages.
    return LoadMoreTrigger(
      controller: _scroll,
      enabled:
          state.hasOlder && !state.loadingOlder && state.olderFailure == null,
      itemCount: messages.length,
      onLoadMore: () =>
          context.read<ThreadBloc>().add(const ThreadOlderRequested()),
      child: ListView.builder(
        controller: _scroll,
        reverse: true,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        itemCount: count,
        itemBuilder: (context, index) {
          if (index == messages.length) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: PaginationFooter(
                hasMore: state.hasOlder,
                loading: state.loadingOlder,
                failure: state.olderFailure,
                onRetry: () => context.read<ThreadBloc>().add(
                  const ThreadOlderRequested(),
                ),
                skeleton: const _OlderSkeleton(),
              ),
            );
          }
          final message = messages[messages.length - 1 - index];
          final older = index + 1 < messages.length
              ? messages[messages.length - 2 - index]
              : null;
          final status = messageStatusOf(
            message,
            readThroughId: readThrough,
            deliveredThroughId: deliveredThrough,
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (older == null || !_sameDay(older, message))
                DayDivider(date: message.createdAt),
              MessageBubble(message: message, status: status),
            ],
          );
        },
      ),
    );
  }

  static bool _sameDay(ChatMessage a, ChatMessage b) =>
      a.createdAt.year == b.createdAt.year &&
      a.createdAt.month == b.createdAt.month &&
      a.createdAt.day == b.createdAt.day;
}

/// First-load placeholder: alternating incoming/outgoing bubbles of varied
/// widths above a composer-shaped bar.
class _ThreadSkeleton extends StatelessWidget {
  const _ThreadSkeleton();

  static const _bubbles = <(bool, double, double)>[
    (false, .55, 44),
    (false, .38, 44),
    (true, .62, 56),
    (false, .7, 70),
    (true, .4, 44),
    (true, .52, 44),
    (false, .46, 44),
  ];

  @override
  Widget build(BuildContext context) => Semantics(
    label: appText.commonLoading,
    child: ExcludeSemantics(
      child: SkeletonShimmer(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    for (final (mine, factor, height) in _bubbles)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Align(
                          alignment: mine
                              ? AlignmentDirectional.centerEnd
                              : AlignmentDirectional.centerStart,
                          child: FractionallySizedBox(
                            widthFactor: factor,
                            child: LoadingSkeleton(height: height, radius: 20),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              const LoadingSkeleton(height: 48, radius: 24),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Two bubble bones above the oldest loaded message while an older page
/// loads (same look as the first-load [_ThreadSkeleton]).
class _OlderSkeleton extends StatelessWidget {
  const _OlderSkeleton();

  static const _bubbles = <(bool, double, double)>[
    (false, .55, 44),
    (true, .45, 44),
  ];

  @override
  Widget build(BuildContext context) => SkeletonShimmer(
    child: Column(
      children: [
        for (final (mine, factor, height) in _bubbles)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Align(
              alignment: mine
                  ? AlignmentDirectional.centerEnd
                  : AlignmentDirectional.centerStart,
              child: FractionallySizedBox(
                widthFactor: factor,
                child: LoadingSkeleton(height: height, radius: 20),
              ),
            ),
          ),
      ],
    ),
  );
}
