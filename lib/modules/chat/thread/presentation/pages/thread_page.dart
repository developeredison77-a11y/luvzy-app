import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../auth/gate/presentation/bloc/auth_gate_bloc.dart';
import '../../../../auth/gate/presentation/bloc/auth_gate_state.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/busy_back_guard.dart';
import '../../../../../shared/widgets/confirm_dialog.dart';
import '../../../../../shared/widgets/page_failure.dart';
import '../../../../../shared/widgets/member_avatar.dart';
import '../../../../../shared/widgets/pagination/load_more_trigger.dart';
import '../../../../../shared/widgets/pagination/pagination_footer.dart';
import '../../../../../shared/widgets/page_skeleton.dart';
import '../../../../calls/domain/entities/call_record.dart';
import '../../../../calls/domain/entities/call_target.dart';
import '../../../../calls/live_call/presentation/start_call.dart';
import '../../../../safety/domain/entities/blocked_member.dart';
import '../../../../safety/domain/entities/member_report.dart';
import '../../../../safety/report/presentation/widgets/report_member_sheet.dart';
import '../../../../safety/safety_module.dart';
import '../../../../wallet/wallet/presentation/format/coin_formats.dart';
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
import '../widgets/thread_placeholders.dart';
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
  const ThreadPage({
    this.seed = const ThreadSeed(),
    this.liveBalance,
    super.key,
  });

  final ThreadSeed seed;

  /// The coin balance now, for the buy confirmation. Without it (or when it
  /// fails) the conversation's last known balance is shown.
  final Future<int> Function()? liveBalance;

  @override
  State<ThreadPage> createState() => _ThreadPageState();
}

enum _Menu { profile, report, block, unblock }

/// Unsent composer text kept while the app runs, so leaving a chat and
/// coming back does not lose it. Memory only (never written to disk), keyed
/// by signed-in account and conversation so it cannot reach another account.
class ThreadDrafts {
  const ThreadDrafts._();

  static final _drafts = <String, String>{};

  static String? read(String key) => _drafts[key];

  static void write(String key, String text) {
    if (text.trim().isEmpty) {
      _drafts.remove(key);
    } else {
      _drafts[key] = text;
    }
  }

  /// Bumped by [clear]; a page bound before it must not write its draft back.
  static int get epoch => _epoch;
  static int _epoch = 0;

  /// Drops every draft (sign out, expiry, closed account). A thread page
  /// still open when this runs keeps nothing when it closes.
  static void clear() {
    _epoch++;
    _drafts.clear();
  }
}

class _ThreadPageState extends State<ThreadPage> with WidgetsBindingObserver {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  bool _resumed = true;
  bool _visible = true;
  bool? _lastForeground;

  /// The signed-in account, or null when unknown (nothing is kept then).
  int? _accountId;

  /// "$accountId:$conversationId" once the conversation is known.
  String? _draftKey;

  /// [ThreadDrafts.epoch] when [_draftKey] was bound.
  int _draftEpoch = 0;

  /// The page-scoped bloc, kept so dispose can tell whether a send is still
  /// in flight (the bloc closes with the page).
  late final ThreadBloc _bloc;

  /// Trimmed text of the send last dispatched and not yet confirmed or failed.
  String? _inFlight;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    try {
      _accountId = context.read<AuthGateBloc>().state.account?.id;
    } on Object {
      _accountId = null;
    }
    _bloc = context.read<ThreadBloc>();
    _bindDraft(_bloc.state);
  }

  /// Dispatches a send and drops the kept draft: the message is on its way,
  /// so leaving the page must not bring it back as a draft to resend.
  void _send(ThreadBloc bloc) {
    final text = _input.text;
    if (text.trim().isNotEmpty) {
      _inFlight = text.trim();
      final key = _draftKey;
      if (key != null) ThreadDrafts.write(key, '');
    }
    bloc.add(ThreadSendRequested(text));
  }

  /// Restores the kept draft the first time the conversation is known.
  void _bindDraft(ThreadState state) {
    final account = _accountId;
    if (_draftKey != null || account == null || state is! ThreadReady) return;
    final key = '$account:${state.conversation.id}';
    _draftKey = key;
    _draftEpoch = ThreadDrafts.epoch;
    final draft = ThreadDrafts.read(key);
    if (draft != null && _input.text.isEmpty) _input.text = draft;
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
    final key = _draftKey;
    final sending =
        _bloc.state is ThreadReady &&
        (_bloc.state as ThreadReady).busy == ThreadBusy.sending;
    // Drafts were dropped (signed out) after this page bound: keep nothing.
    final sameSession = _draftEpoch == ThreadDrafts.epoch;
    if (key != null &&
        sameSession &&
        !sending &&
        _input.text.trim() != _inFlight) {
      ThreadDrafts.write(key, _input.text);
    }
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
        _inFlight = null;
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
        _inFlight = null;
        if (action != ThreadAction.block) {
          AppToast.error(context, l10n.failureMessage(actionFailure));
        }
      default:
        break;
    }
  }

  /// A buy confirmation is being prepared or shown (no second dialog).
  bool _confirming = false;

  Future<void> _buy(ThreadReady state) async {
    final offer = state.conversation.messaging.extension;
    if (offer == null || _confirming) return;
    _confirming = true;
    final l10n = appText;
    final bloc = context.read<ThreadBloc>();
    var balance = offer.walletBalance;
    try {
      balance =
          await widget.liveBalance?.call().timeout(
            const Duration(seconds: 2),
          ) ??
          balance;
    } on Object {
      // Keep the conversation's balance.
    }
    // The member may have left or opened something else meanwhile.
    if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) {
      _confirming = false;
      return;
    }
    // The live balance no longer covers the pack: offer coins, not a
    // confirmation with a negative balance.
    if (balance < offer.coins) {
      _confirming = false;
      context.push(AppRoutes.wallet);
      return;
    }
    final yes = await showConfirmDialog(
      context,
      title: l10n.chatExtensionTitle,
      message:
          '${l10n.chatExtensionMessage(formatCoins(l10n.localeName, offer.coins), offer.messages, state.conversation.participant.name)}\n'
          '${l10n.chatExtensionBalanceAfter(formatCoins(l10n.localeName, balance - offer.coins))}',
      confirm: l10n.chatExtensionConfirm,
    );
    _confirming = false;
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
        source: ReportSource.chat,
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
  // The keyboard state is read above the Scaffold (which hides the inset
  // from its body) by [_KeyboardScope] and handed only to the composer
  // padding; this page itself does not rebuild with the keyboard.
  Widget build(BuildContext context) => _KeyboardScope(
    child: BlocListener<ThreadBloc, ThreadState>(
      listenWhen: (previous, current) =>
          _draftKey == null && current is ThreadReady,
      listener: (context, state) => _bindDraft(state),
      child: _thread(context),
    ),
  );

  Widget _thread(BuildContext context) => BlocConsumer<ThreadBloc, ThreadState>(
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
    builder: (context, state) => BusyBackGuard(
      // System Back waits while a chat pack is being bought.
      busy: state is ThreadReady && state.busy == ThreadBusy.buying,
      child: Scaffold(
        appBar: _appBar(context, state),
        body: SafeArea(child: _body(context, state)),
      ),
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
    if (state is ThreadInitial || state is ThreadLoading) {
      return _skeletonAppBar(context);
    }
    return _header(
      context,
      conversation: state is ThreadReady ? state.conversation : null,
      menu: state is ThreadReady && !state.conversation.participant.deleted
          ? _menu(context, state)
          : null,
    );
  }

  /// The real header (photo, name, allowance lines, call icons, menu) of a
  /// placeholder conversation, painted as bones. The shown name is the one
  /// the opening screen passed, if any. The back arrow stays tappable: a
  /// transparent button sits over its bone. The page announces Loading once
  /// (the body's skeleton), so this one is silent.
  PreferredSizeWidget _skeletonAppBar(BuildContext context) {
    final seedName = widget.seed.name;
    final conversation = ThreadPlaceholders.conversation(
      name: seedName != null && seedName.isNotEmpty ? seedName : null,
    );
    return PreferredSize(
      preferredSize: const Size.fromHeight(kToolbarHeight),
      child: Stack(
        children: [
          PageSkeleton(
            label: '',
            child: _header(
              context,
              conversation: conversation,
              menu: const IconButton(
                onPressed: null,
                icon: Icon(Icons.more_vert_rounded),
              ),
              skeleton: true,
            ),
          ),
          PositionedDirectional(
            start: 0,
            top: 0,
            bottom: 0,
            child: SafeArea(
              bottom: false,
              child: IconButton(
                tooltip: appText.chatThreadAllConversations,
                icon: const Icon(
                  Icons.arrow_back_rounded,
                  color: Colors.transparent,
                ),
                onPressed: _back,
              ),
            ),
          ),
        ],
      ),
    );
  }

  PreferredSizeWidget _header(
    BuildContext context, {
    required ChatConversation? conversation,
    required Widget? menu,
    bool skeleton = false,
  }) {
    final l10n = appText;
    final participant = conversation?.participant;
    final deleted = participant?.deleted ?? false;
    final name = deleted
        ? l10n.chatDeletedMember
        : participant?.name.isNotEmpty == true
        ? participant!.name
        : (widget.seed.name?.isNotEmpty == true
              ? widget.seed.name!
              : l10n.chatThreadConversation);
    final photo = skeleton || deleted
        ? null
        : participant?.photoUrl ?? widget.seed.photoUrl;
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
        onTap: participant == null || skeleton || deleted
            ? null
            : () => _openProfile(participant.id),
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
            !deleted &&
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
        ?menu,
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
        return _skeleton(context);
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
    final deleted = conversation.participant.deleted;
    final showBanner =
        !deleted &&
        !blocked &&
        !chatOff &&
        (allowance.locked ||
            allowance.startBlocked ||
            allowance.lowOnMessages ||
            allowance.needsRecharge ||
            (allowance.chargePaused && allowance.limitReached));
    final failure = state.failure;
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
        _ComposerInset(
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
              else if (!deleted && !blocked && !chatOff)
                _safetyNote(context),
              if (deleted) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
                  child: Text(
                    l10n.chatThreadDeletedMemberNote,
                    style: Styles.quicksand12.copyWith(
                      color: AppColors.of(context).textMuted,
                    ),
                  ),
                ),
                ThreadComposer(
                  controller: _input,
                  hint: l10n.chatThreadInputHint,
                  enabled: false,
                  sending: false,
                  onChanged: () {},
                  onSend: () {},
                ),
              ] else if (blocked)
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
                  onSend: () => _send(bloc),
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
    final positions = <int, int>{
      for (var i = 0; i < messages.length; i++) messages[i].id: i,
    };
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
        findChildIndexCallback: (key) {
          if (key is! ValueKey<int>) return null;
          final position = positions[key.value];
          return position == null ? null : messages.length - 1 - position;
        },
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
                skeleton: PageSkeleton(
                  child: Column(
                    children: [
                      for (var i = 0; i < 2; i++)
                        _messageRow(
                          ThreadPlaceholders.messages[i],
                          null,
                          MessageStatus.read,
                        ),
                    ],
                  ),
                ),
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
          return _messageRow(message, older, status, key: ValueKey(message.id));
        },
      ),
    );
  }

  /// One message with the day it starts, as the loaded list and the skeleton
  /// both draw it. [older] is the message above it.
  static Widget _messageRow(
    ChatMessage message,
    ChatMessage? older,
    MessageStatus status, {
    Key? key,
  }) => Column(
    key: key,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (older == null || !_sameDay(older, message))
        DayDivider(date: message.createdAt),
      MessageBubble(message: message, status: status),
    ],
  );

  /// The note under the messages (above the composer).
  Widget _safetyNote(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
    child: Text(
      appText.chatThreadSafetyNote,
      style: Styles.quicksand11.copyWith(color: AppColors.of(context).textDim),
    ),
  );

  /// The real bubbles of placeholder messages above a real composer, painted
  /// as bones: the same list (newest at the bottom) and composer as loaded.
  Widget _skeleton(BuildContext context) {
    final messages = ThreadPlaceholders.messages;
    return PageSkeleton(
      child: Column(
        children: [
          Expanded(
            child: ListView.builder(
              reverse: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              itemCount: messages.length,
              itemBuilder: (context, index) {
                final i = messages.length - 1 - index;
                return _messageRow(
                  messages[i],
                  i > 0 ? messages[i - 1] : null,
                  MessageStatus.read,
                );
              },
            ),
          ),
          _ComposerInset(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                _safetyNote(context),
                ThreadComposer(
                  controller: _input,
                  hint: appText.chatThreadInputHint,
                  enabled: true,
                  sending: false,
                  onChanged: () {},
                  onSend: () {},
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static bool _sameDay(ChatMessage a, ChatMessage b) =>
      a.createdAt.year == b.createdAt.year &&
      a.createdAt.month == b.createdAt.month &&
      a.createdAt.day == b.createdAt.day;
}

/// Reads the keyboard inset in its own context (so only this widget
/// rebuilds while the keyboard animates; [child] is reused) and publishes
/// whether the keyboard is open.
class _KeyboardScope extends StatelessWidget {
  const _KeyboardScope({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => _KeyboardOpen(
    open: MediaQuery.viewInsetsOf(context).bottom > 0,
    child: child,
  );
}

/// Whether the keyboard is open, read above the Scaffold. Only widgets that
/// depend on it ([_ComposerInset]) rebuild when it changes, and it changes
/// once per open or close, not on every keyboard animation frame.
class _KeyboardOpen extends InheritedWidget {
  const _KeyboardOpen({required this.open, required super.child});

  final bool open;

  @override
  bool updateShouldNotify(_KeyboardOpen old) => open != old.open;
}

/// Pads the composer column above the keyboard (a little less while it is
/// open), so a keyboard animation rebuilds only this padding.
class _ComposerInset extends StatelessWidget {
  const _ComposerInset({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final open =
        context.dependOnInheritedWidgetOfExactType<_KeyboardOpen>()?.open ??
        false;
    return Padding(
      padding: EdgeInsets.fromLTRB(12, 6, 12, open ? 8 : 12),
      child: child,
    );
  }
}
