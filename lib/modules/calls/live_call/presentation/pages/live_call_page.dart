import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_route_observer.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../call_dock/presentation/bloc/call_dock_bloc.dart';
import '../../../call_dock/presentation/bloc/call_dock_event.dart';
import '../../../call_summary/presentation/bloc/call_summary_bloc.dart';
import '../../../call_summary/presentation/bloc/call_summary_event.dart';
import '../../../call_summary/presentation/bloc/call_summary_state.dart';
import '../../../call_summary/presentation/widgets/call_summary_view.dart';
import '../../../data/services/rtc_video_views.dart';
import '../../../domain/entities/call_gift.dart';
import '../../../../safety/safety_module.dart';
import '../../../../wallet/wallet/presentation/format/coin_formats.dart';
import '../../../calls/presentation/widgets/call_peer_safety.dart';
import '../../../domain/entities/call_record.dart';
import '../bloc/active_call_bloc.dart';
import '../bloc/active_call_event.dart';
import '../bloc/active_call_state.dart';
import '../bloc/call_pip_bloc.dart';
import '../bloc/call_pip_event.dart';
import '../bloc/call_pip_state.dart';
import '../widgets/call_gift_sheets.dart';
import '../widgets/gift_burst_overlay.dart';
import '../widgets/call_messages.dart';
import '../widgets/call_pip_view.dart';
import '../widgets/call_visuals.dart';
import '../widgets/live_call_sections.dart';

/// Full-screen live call. Renders the app-scoped [ActiveCallBloc]: ringing,
/// connecting, live, reconnecting and ending. When a call that never
/// connected is over it leaves with the reason; an answered call stays on a
/// summary (talk time, coins, the caller's rating) until Done.
class LiveCallPage extends StatefulWidget {
  const LiveCallPage({
    this.reportSheet = SafetySheets.report,
    this.blockSheet = SafetySheets.block,
    super.key,
  });

  /// The safety module's sheets (tests pass fakes).
  final CallReportSheet reportSheet;
  final CallBlockSheet blockSheet;

  @override
  State<LiveCallPage> createState() => _LiveCallPageState();
}

class _LiveCallPageState extends State<LiveCallPage> with RouteAware {
  late final ActiveCallBloc _bloc;
  late final CallPipBloc _pipBloc;
  late final CallDockBloc _dockBloc;
  bool _left = false;

  // Tap on the small video swaps the big and the small one on this device only.
  bool _swapped = false;

  // Keep each video view's element alive while it moves between the big and
  // the small slot: a rebuilt AgoraVideoView would flash black.
  final _remoteSlot = GlobalKey();
  final _localSlot = GlobalKey();

  // A call that never connected ended while the window was a Picture-in-
  // Picture window: the toast and the close wait until it is expanded.
  bool _leaveDeferred = false;
  ActiveCallEnded? _deferredEnd;

  // Last answer sent to the Picture-in-Picture bloc.
  bool? _pipAllowedSent;

  // The call ended while the wallet covered this screen.
  bool _closePending = false;
  bool _walletOpen = false;
  bool _giftSheetOpen = false;
  bool _safetyOpen = false;

  // The gift pop-up: counts up with every gift sent or received.
  int _burstSeq = 0;
  CallGiftInfo? _burstGift;
  final _alertTag = Object();

  // The overlay sections the floating preview must clear; measured after
  // layout.
  final _topKey = GlobalKey();
  final _bottomKey = GlobalKey();
  double? _topHeight;
  double? _bottomHeight;

  @override
  void initState() {
    super.initState();
    _bloc = context.read<ActiveCallBloc>();
    _pipBloc = context.read<CallPipBloc>();
    _dockBloc = context.read<CallDockBloc>()
      ..add(const CallDockScreenAttached());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncPipEligibility();
      final state = _bloc.state;
      // Opened without a live call (for example after a restart): nothing to
      // show. A call that already failed to connect leaves with its reason.
      if (!state.isActive) {
        _leave(state is ActiveCallEnded ? state : null);
      }
    });
  }

  PageRoute<dynamic>? _route;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute<dynamic> && route != _route) {
      appRouteObserver.unsubscribe(this);
      _route = route;
      appRouteObserver.subscribe(this, route);
    }
  }

  /// A page over the call page (a notification tap, the wallet) means the
  /// call screen is no longer what is on screen: the native side must not keep
  /// the app over the lock screen for it. Dialogs and sheets are not pages.
  @override
  void didPushNext() {
    if (!_dockBloc.isClosed) _dockBloc.add(const CallDockScreenCovered(true));
  }

  @override
  void didPopNext() {
    if (!_dockBloc.isClosed) _dockBloc.add(const CallDockScreenCovered(false));
  }

  @override
  void dispose() {
    appRouteObserver.unsubscribe(this);
    AppToast.dismiss(tag: _alertTag);
    if (!_pipBloc.isClosed) {
      _pipBloc.add(const CallPipEligibilityChanged(false));
    }
    // Leaving this screen never ends the call: the floating call window takes
    // over (the dock learns that no call page is on screen any more).
    if (!_dockBloc.isClosed) _dockBloc.add(const CallDockScreenDetached());
    super.dispose();
  }

  bool get _inPip => _pipBloc.state is CallPipShowing;

  /// Leaving the app turns the call into Picture-in-Picture only while this
  /// screen shows a ringing or running call and nothing covers it.
  void _syncPipEligibility() {
    if (!mounted) return;
    final state = _bloc.state;
    final allowed =
        !_left &&
        !_walletOpen &&
        !_giftSheetOpen &&
        !_safetyOpen &&
        ModalRoute.of(context)?.isCurrent == true &&
        (state is ActiveCallRinging || state is ActiveCallOngoing);
    if (_pipAllowedSent == allowed) return;
    _pipAllowedSent = allowed;
    _pipBloc.add(CallPipEligibilityChanged(allowed));
  }

  void _measureSections() {
    if (!mounted) return;
    final top = _topKey.currentContext?.size?.height;
    final bottom = _bottomKey.currentContext?.size?.height;
    final topHeight = _topHeight;
    final bottomHeight = _bottomHeight;
    final changed =
        (top != null && (topHeight == null || (top - topHeight).abs() > 0.5)) ||
        (bottom != null &&
            (bottomHeight == null || (bottom - bottomHeight).abs() > 0.5));
    if (changed) {
      setState(() {
        _topHeight = top ?? _topHeight;
        _bottomHeight = bottom ?? _bottomHeight;
      });
    }
  }

  /// Ends the screen once; [ended] carries the reason to show. An answered
  /// call turns into its summary, anything else closes with the reason as a
  /// toast.
  void _leave(ActiveCallEnded? ended) {
    if (_left || !mounted) return;
    if (_leaveDeferred && _bloc.state.isActive) {
      // A new call became active while the end was deferred: it is not ours to close.
      _leaveDeferred = false;
      _deferredEnd = null;
      return;
    }
    final answered = ended?.call;
    final ran =
        answered != null &&
        (answered.answeredAt != null || answered.status == CallStatus.ongoing);
    if (!ran && _inPip) {
      // The floating window shows the ended card; the toast and the close
      // wait until the member expands it.
      _leaveDeferred = true;
      _deferredEnd = ended;
      return;
    }
    // A safety sheet belongs to the call that is over.
    _closeSafetySheets();
    _leaveDeferred = false;
    _deferredEnd = null;
    _left = true;
    _syncPipEligibility();
    AppToast.dismiss(tag: _alertTag);
    // A call that ran (answered, or still shown as running in a stale
    // snapshot) ends on its summary.
    if (answered != null &&
        (answered.answeredAt != null ||
            answered.status == CallStatus.ongoing)) {
      // The summary replaces the call view in place (also under the wallet).
      _bloc.add(const ActiveCallReset());
      context.read<CallSummaryBloc>().add(
        CallSummaryOpened(answered, ended!.reason),
      );
      return;
    }
    final message = appText.callEndMessage(ended?.reason, ended?.call);
    if (message != null) AppToast.info(context, message);
    _bloc.add(const ActiveCallReset());
    // Another screen (the wallet) is on top: leave the call screen under it
    // alone and close it once that screen is gone. A page-based route cannot
    // be removed from under go_router.
    if (ModalRoute.of(context)?.isCurrent == false) {
      _closePending = true;
      return;
    }
    _close();
  }

  void _close() {
    // Tell the dock the page is going (a call that starts meanwhile may still
    // need a full screen once this one is gone).
    if (!_dockBloc.isClosed) _dockBloc.add(const CallDockScreenLeaving());
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      GoRouter.maybeOf(context)?.go(AppRoutes.home);
    }
  }

  /// Opens the wallet over the call; fresh billing is fetched on return.
  /// Never opens a second wallet, and does nothing once this screen is gone or
  /// covered.
  Future<void> _openWallet() async {
    if (!mounted || _walletOpen || _left) return;
    if (ModalRoute.of(context)?.isCurrent != true) return;
    _walletOpen = true;
    // The wallet reaches the rest of the app: with the lock screen up the phone
    // is unlocked first, and a cancelled unlock keeps the call screen as it is.
    final allowed = await _unlock();
    if (!allowed ||
        !mounted ||
        _left ||
        ModalRoute.of(context)?.isCurrent != true) {
      _walletOpen = false;
      return;
    }
    _syncPipEligibility();
    AppToast.dismiss(tag: _alertTag);
    try {
      await context.push(AppRoutes.wallet);
    } finally {
      _walletOpen = false;
    }
    if (!mounted) return;
    _syncPipEligibility();
    if (_closePending) {
      _closePending = false;
      _close();
      return;
    }
    if (_left) return;
    _bloc.add(const ActiveCallBalanceRefreshRequested());
  }

  void _alert(BuildContext context, CallTimeWarning stage) {
    if (!_toastAllowed) return;
    final l10n = appText;
    final message = switch (stage) {
      CallTimeWarning.twoMinutes => l10n.callsTimeWarningAlert2m,
      CallTimeWarning.oneMinute => l10n.callsTimeWarningAlert1m,
      CallTimeWarning.thirtySeconds => l10n.callsTimeWarningAlert30s,
      CallTimeWarning.none => null,
    };
    if (message == null) return;
    unawaited(HapticFeedback.heavyImpact());
    AppToast.show(
      context,
      message,
      type: AppToastType.error,
      onTap: () => unawaited(_openWallet()),
      tag: _alertTag,
    );
  }

  /// Toasts show while this screen is the current route; an open gift sheet
  /// counts, so a failure or a time warning reaches the member still
  /// adjusting an amount.
  bool get _toastAllowed =>
      mounted &&
      !_left &&
      !_walletOpen &&
      !_inPip &&
      (ModalRoute.of(context)?.isCurrent == true ||
          _giftSheetOpen ||
          _safetyOpen);

  /// A tap on the dimmed Gift button says why it is off.
  void _explainGift(String reason) {
    if (!_toastAllowed) return;
    AppToast.show(context, reason, tag: _alertTag);
  }

  void _onGiftNotice(ActiveCallLive state) {
    final gift = state.gift;
    if (gift.notice == CallGiftNotice.sent ||
        gift.notice == CallGiftNotice.received) {
      if (mounted && !_left && !_inPip) {
        setState(() {
          _burstSeq++;
          _burstGift = gift.noticeGift;
        });
      }
    }
    if (gift.notice == CallGiftNotice.none || !_toastAllowed) return;
    final l10n = appText;
    final call = state.call;
    final name = callPeerName(context, call?.peer.name ?? '');
    switch (gift.notice) {
      case CallGiftNotice.none:
        return;
      case CallGiftNotice.sent:
        final sentGift = gift.noticeGift;
        AppToast.show(
          context,
          sentGift == null
              ? l10n.callsGiftSent(gift.noticeCoins)
              : l10n.callsGiftSentNamed(sentGift.name),
          type: AppToastType.success,
          tag: _alertTag,
        );
      case CallGiftNotice.received:
        unawaited(HapticFeedback.mediumImpact());
        final total = call?.earningsTotalAmount;
        final gotGift = gift.noticeGift;
        AppToast.show(
          context,
          gotGift == null
              ? (total == null
                    ? l10n.callsGiftReceived(gift.noticeCoins)
                    : l10n.callsGiftReceivedEarned(gift.noticeCoins, total))
              : (total == null
                    ? l10n.callsGiftReceivedNamed(name, gotGift.name)
                    : l10n.callsGiftReceivedNamedEarned(
                        name,
                        gotGift.name,
                        total,
                      )),
          type: AppToastType.success,
          tag: _alertTag,
        );
      case CallGiftNotice.incomingRequest:
        // The card on the call screen carries the details.
        unawaited(HapticFeedback.mediumImpact());
        final asked = gift.noticeGift;
        if (asked != null) {
          AppToast.show(
            context,
            l10n.callsGiftAsks(name, asked.name),
            tag: _alertTag,
          );
        }
      case CallGiftNotice.declined:
        AppToast.show(context, l10n.callsGiftDeclined(name), tag: _alertTag);
      case CallGiftNotice.expired:
        AppToast.show(context, l10n.callsGiftExpired, tag: _alertTag);
      case CallGiftNotice.requested:
        AppToast.show(
          context,
          l10n.callsGiftRequested,
          type: AppToastType.success,
          tag: _alertTag,
        );
      case CallGiftNotice.youDeclined:
        AppToast.show(
          context,
          l10n.callsGiftYouDeclined,
          type: AppToastType.success,
          tag: _alertTag,
        );
      case CallGiftNotice.cancelled:
        AppToast.show(
          context,
          l10n.callsGiftCancelled,
          type: AppToastType.success,
          tag: _alertTag,
        );
    }
  }

  /// A control the engine refused (the state was already put back).
  void _onControlIssue(CallControlIssue issue) {
    if (!_toastAllowed) return;
    final l10n = appText;
    final message = switch (issue) {
      CallControlIssue.none => null,
      CallControlIssue.microphone => l10n.callsLiveControlMicFailed,
      CallControlIssue.speaker => l10n.callsLiveControlSpeakerFailed,
      CallControlIssue.camera => l10n.callsLiveControlCameraFailed,
      CallControlIssue.flip => l10n.callsLiveControlFlipFailed,
      CallControlIssue.microphonePermission => l10n.callsPermissionAudioNeeded,
      CallControlIssue.cameraPermission => l10n.callsPermissionVideoNeeded,
    };
    if (message == null) return;
    AppToast.show(context, message, type: AppToastType.error, tag: _alertTag);
  }

  void _onGiftFailure(ActiveCallLive state) {
    // An open gift sheet shows the server's message inline.
    if (!_toastAllowed || _giftSheetOpen) return;
    final message = state.gift.failureMessage;
    AppToast.show(
      context,
      message == null || message.trim().isEmpty
          ? appText.callsGiftFailed
          : message,
      type: AppToastType.error,
      tag: _alertTag,
    );
  }

  /// Runs [show] (a gift sheet) once, while this screen is current. A call
  /// that ended under the sheet closes the screen afterwards.
  Future<void> _openGiftSheet(Future<void> Function() show) async {
    if (!mounted || _giftSheetOpen || _left || _walletOpen) return;
    if (ModalRoute.of(context)?.isCurrent != true) return;
    _giftSheetOpen = true;
    _syncPipEligibility();
    try {
      await show();
    } finally {
      _giftSheetOpen = false;
    }
    if (!mounted) return;
    _syncPipEligibility();
    if (_closePending && !_walletOpen) {
      _closePending = false;
      _close();
    }
  }

  /// Removes the sheets opened over this page (and only those).
  void _closeSafetySheets() {
    final page = ModalRoute.of(context);
    if (!_safetyOpen || page == null) return;
    final navigator = Navigator.of(context);
    while (true) {
      Route<dynamic>? top;
      navigator.popUntil((route) {
        top = route;
        return true;
      });
      final route = top;
      if (route == null || route == page) return;
      navigator.removeRoute(route);
    }
  }

  /// Report or block the other person, in sheets over the running call. Back
  /// closes a sheet only; the call is untouched.
  Future<void> _openSafety(CallRecord call) async {
    if (!mounted || _safetyOpen || _left || _walletOpen || _giftSheetOpen) {
      return;
    }
    if (ModalRoute.of(context)?.isCurrent != true) return;
    _safetyOpen = true;
    _syncPipEligibility();
    try {
      final choice = await showModalBottomSheet<_SafetyChoice>(
        context: context,
        builder: (_) => const _SafetyMenu(),
      );
      // The call may have ended meanwhile: nothing more to open.
      if (!mounted || _left || choice == null) return;
      switch (choice) {
        case _SafetyChoice.report:
          await reportCallPeer(context, call, sheet: widget.reportSheet);
        // The server ends a blocked call; the call-ended flow takes over.
        case _SafetyChoice.block:
          await blockCallPeer(context, call, sheet: widget.blockSheet);
      }
    } finally {
      _safetyOpen = false;
    }
    if (!mounted) return;
    _syncPipEligibility();
    if (_closePending && !_walletOpen) {
      _closePending = false;
      _close();
    }
  }

  @override
  Widget build(BuildContext context) => MultiBlocListener(
    listeners: [
      // The window was expanded after a call that never connected ended in
      // Picture-in-Picture: show its reason and close now.
      BlocListener<CallPipBloc, CallPipState>(
        listenWhen: (previous, next) =>
            previous is CallPipShowing && next is! CallPipShowing,
        listener: (context, state) {
          if (_leaveDeferred) _leave(_deferredEnd);
        },
      ),
      // Another call starts while this page shows a finished one (a summary):
      // the same page now shows the new call.
      BlocListener<ActiveCallBloc, ActiveCallState>(
        listenWhen: (previous, next) =>
            (_left || _leaveDeferred) && !previous.isActive && next.isActive,
        listener: (context, state) {
          final wasLeft = _left;
          _left = false;
          // A deferred end belongs to the old call: it must not close this one.
          _leaveDeferred = false;
          _deferredEnd = null;
          _closePending = false;
          if (wasLeft) {
            context.read<CallSummaryBloc>().add(const CallSummaryDismissed());
          }
        },
      ),
      BlocListener<ActiveCallBloc, ActiveCallState>(
        listenWhen: (previous, next) =>
            next is ActiveCallLive &&
            next.timeWarningAlert > 0 &&
            next.timeWarningAlert !=
                (previous is ActiveCallLive ? previous.timeWarningAlert : 0),
        listener: (context, state) {
          if (state is ActiveCallLive) _alert(context, state.timeWarning);
        },
      ),
      BlocListener<ActiveCallBloc, ActiveCallState>(
        listenWhen: (previous, next) =>
            next is ActiveCallLive &&
            next.gift.noticeSeq !=
                (previous is ActiveCallLive ? previous.gift.noticeSeq : 0),
        listener: (context, state) {
          if (state is ActiveCallLive) _onGiftNotice(state);
        },
      ),
      BlocListener<ActiveCallBloc, ActiveCallState>(
        listenWhen: (previous, next) =>
            next is ActiveCallLive &&
            next.controlSeq > 0 &&
            next.controlSeq !=
                (previous is ActiveCallLive ? previous.controlSeq : 0),
        listener: (context, state) {
          if (state is ActiveCallLive) {
            _onControlIssue(state.controlIssue);
          }
        },
      ),
      BlocListener<ActiveCallBloc, ActiveCallState>(
        listenWhen: (previous, next) =>
            next is ActiveCallLive &&
            next.gift.failureSeq !=
                (previous is ActiveCallLive ? previous.gift.failureSeq : 0),
        listener: (context, state) {
          if (state is ActiveCallLive) _onGiftFailure(state);
        },
      ),
    ],
    child: _consumer(),
  );

  Widget _consumer() => BlocConsumer<ActiveCallBloc, ActiveCallState>(
    // Leave when the call is over, or when it never got placed (the
    // server refused it; the app shows that reason).
    listenWhen: (previous, next) =>
        next is ActiveCallEnded ||
        (previous.isActive &&
            (next is ActiveCallIdle || next is ActiveCallStartFailed)),
    listener: (context, state) =>
        _leave(state is ActiveCallEnded ? state : null),
    builder: (context, state) =>
        BlocConsumer<CallSummaryBloc, CallSummaryState>(
          listenWhen: (previous, next) =>
              next is CallSummaryFinished ||
              (previous is CallSummarySubmitting &&
                  next is CallSummaryReady &&
                  next.failure != null &&
                  next.failure!.kind != FailureKind.validation),
          listener: _onSummaryChanged,
          builder: (context, summary) => BlocBuilder<CallPipBloc, CallPipState>(
            builder: (context, pip) => _screen(context, state, summary, pip),
          ),
        ),
  );

  Widget _screen(
    BuildContext context,
    ActiveCallState state,
    CallSummaryState summary,
    CallPipState pip,
  ) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncPipEligibility());
    if (summary is CallSummaryShown) {
      if (pip is CallPipShowing) {
        // The summary waits for the expanded window.
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: callOverlayStyle,
          child: Scaffold(
            backgroundColor: Palette.background,
            body: CallPipCard(
              name: callPeerName(context, summary.call.peer.name),
              photoUrl: summary.call.peer.photo,
              status: _endedLabel(summary.call.durationSeconds),
              muted: false,
            ),
          ),
        );
      }
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: callOverlayStyle,
        child: CallSummaryView(state: summary, onDone: _close),
      );
    }
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) unawaited(_onBack());
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: callOverlayStyle,
        child: Scaffold(
          // No text field here; a gift sheet's keyboard must not
          // squeeze the call layout behind it.
          resizeToAvoidBottomInset: false,
          backgroundColor: Palette.background,
          body: _body(context, _LiveView.of(state), pip),
        ),
      ),
    );
  }

  /// System Back never ends the call: it minimizes it into the floating call
  /// window over the app. Only End (here or in the window) hangs up.
  Future<void> _onBack() async {
    final state = _bloc.state;
    if (!state.isActive) {
      // Nothing is running on this screen any more: Back is never a dead end.
      if (!_left) _close();
      return;
    }
    if (state is! ActiveCallRinging && state is! ActiveCallOngoing) return;
    _minimize();
  }

  bool _minimizing = false;

  /// Asks the dock whether the rest of the app may be reached. With the lock
  /// screen up the phone is unlocked first; false means the member cancelled
  /// (or the unlock failed) and this screen must stay as it is.
  Future<bool> _unlock() {
    final answer = Completer<bool>();
    _dockBloc.add(CallDockMinimizeRequested(answer.complete));
    return answer.future;
  }

  /// Leaves this screen with the call still running. The dock shows the
  /// floating window once the page is gone. A cancelled unlock keeps this
  /// screen as it is (the rest of the app is never reachable behind a lock
  /// screen).
  void _minimize() {
    if (!mounted || _left || _minimizing) return;
    // Something (the wallet) covers this screen: Back belongs to it.
    if (ModalRoute.of(context)?.isCurrent != true) return;
    // A maintenance or update block waits for this call to end: the rest of
    // the app would only show errors, so the call screen stays.
    if (_dockBloc.minimizeBlockedByAppStatus) {
      AppToast.error(context, appText.callsDockMinimizeBlockedByAppStatus);
      return;
    }
    _minimizing = true;
    _dockBloc.add(
      CallDockMinimizeRequested((allowed) {
        _minimizing = false;
        if (!allowed || !mounted || _left) return;
        if (ModalRoute.of(context)?.isCurrent != true) return;
        _close();
      }),
    );
  }

  /// "Call ended", with the talk time when there was one.
  String _endedLabel(int seconds) {
    final text = appText.callsPipEnded;
    if (seconds <= 0) return text;
    final mm = (seconds ~/ 60).toString().padLeft(2, '0');
    final ss = (seconds % 60).toString().padLeft(2, '0');
    return '$text · $mm:$ss';
  }

  /// A rating went through or was skipped: close (a thank-you for a rating).
  /// A refused rating or skip that is not a field error says why.
  void _onSummaryChanged(BuildContext context, CallSummaryState summary) {
    if (summary is CallSummaryFinished) {
      if (summary.outcome == CallSummaryOutcome.rated) {
        AppToast.success(context, appText.callsRatingThanks);
      }
      _close();
    } else if (summary is CallSummaryReady && summary.failure != null) {
      AppToast.error(context, appText.failureMessage(summary.failure!));
    }
  }

  Widget _body(BuildContext context, _LiveView view, CallPipState pip) {
    final l10n = appText;
    final payload = view.call;
    final peer = payload?.peer;
    final peerName = peer == null ? '' : callPeerName(context, peer.name);
    final otherName = peer == null ? l10n.callsLiveOtherPerson : peerName;
    final video = view.video;
    final ringing = view.ringing;
    final engine = _bloc.engine;
    final views = engine is RtcVideoViews ? engine as RtcVideoViews : null;
    final remoteUid = view.remoteUid;
    final channel = view.channel;
    final remote =
        video &&
            !view.reconnecting &&
            !view.remoteCameraOff &&
            remoteUid != null &&
            channel != null
        ? views?.remoteView(uid: remoteUid, channel: channel)
        : null;
    final local = video && !view.cameraOff ? views?.localView() : null;
    final isCaller = payload != null && !payload.isIncoming;
    final billable = payload?.isBillable ?? false;
    final rate = payload?.rateCoinsPerMinute ?? 0;
    // An incoming call is already answered by us: it connects, it does not
    // ring.
    final connectingIncoming = ringing && payload != null && payload.isIncoming;
    final String chip;
    final Color chipColor;
    if (view.ending) {
      chip = l10n.callsLiveChipEnding;
      chipColor = callEndRed;
    } else if (connectingIncoming) {
      chip = l10n.callsLiveChipConnecting;
      chipColor = Palette.violet;
    } else if (ringing) {
      chip = l10n.callsLiveChipRinging;
      chipColor = Palette.gold;
    } else if (view.reconnecting) {
      chip = l10n.callsLiveChipReconnecting;
      chipColor = Palette.gold;
    } else {
      chip = l10n.callsLiveChipLive;
      chipColor = Palette.good;
    }
    final String headline;
    final String subline;
    if (connectingIncoming) {
      headline = l10n.callsScreenStatusConnecting;
      subline = l10n.callsLiveJoining(otherName);
    } else if (ringing) {
      headline = l10n.callsScreenHeadingCalling(peerName);
      subline = l10n.callsLiveWaitingAnswer;
    } else if (view.reconnecting) {
      headline = l10n.callsScreenStatusReconnecting;
      subline = l10n.callsLiveRestoring;
    } else if (video && view.remoteCameraOff) {
      // The peer's camera is off: their avatar instead of a black tile.
      headline = peerName;
      subline = l10n.callsLivePeerCameraOff(otherName);
    } else if (video) {
      headline = l10n.callsLiveWaitingVideo;
      subline = l10n.callsLiveConnectingTo(otherName);
    } else {
      headline = peerName;
      subline = l10n.callsLiveAudioInProgress;
    }
    final showRemote = remote != null && !ringing && !view.reconnecting;
    final mm = (view.elapsedSeconds ~/ 60).toString().padLeft(2, '0');
    final ss = (view.elapsedSeconds % 60).toString().padLeft(2, '0');
    final age = peer?.age;
    final subtitle = <String>[
      if (age != null) l10n.callsLiveAge(age),
      if (!ringing) '$mm:$ss',
      if (!ringing && isCaller && billable) l10n.callsLiveRatePerMinute(rate),
    ].join(' · ');
    final String footer;
    if (connectingIncoming) {
      footer = video
          ? l10n.callsLiveFooterConnectingVideo
          : l10n.callsLiveFooterConnectingAudio;
    } else if (ringing) {
      footer = isCaller && billable
          ? l10n.callsLiveFooterRingingPaid
          : l10n.callsLiveFooterRinging;
    } else {
      footer = video
          ? l10n.callsLiveFooterLiveVideo(otherName)
          : l10n.callsLiveFooterLiveAudio(otherName);
    }
    final String coinLine;
    if (!isCaller) {
      final earnings = payload?.earningsTotalAmount ?? payload?.earningsAmount;
      coinLine = earnings == null
          ? l10n.callsLiveCoinLineInProgress
          : l10n.callsLiveCoinLineEarned(earnings);
    } else if (!billable) {
      coinLine = l10n.callsLiveCoinLineFree;
    } else {
      final balance = view.balance;
      coinLine = l10n.callsLiveCoinLineBalance(
        balance == null ? '—' : formatCoins(l10n.localeName, balance),
        rate,
      );
    }
    final gift = view.gift;
    final giftOptions = gift?.options;
    final giftOpen =
        gift != null &&
        giftOptions != null &&
        payload != null &&
        !view.ringing &&
        !view.ending;
    String? giftLabel;
    String? giftSemantic;
    String? giftHint;
    var giftMuted = false;
    VoidCallback? onGift;
    if (giftOpen) {
      final String? reason;
      if (isCaller) {
        giftLabel = l10n.callsGiftButton;
        reason = !giftOptions.canSend ? giftLimitReason(giftOptions) : null;
        giftMuted = reason != null;
        giftHint = reason;
        onGift = reason != null
            ? () => _explainGift(reason!)
            : (!gift.isBusy
                  ? () => _openGiftSheet(
                      () => showGiftSendSheet(context, peerName: peerName),
                    )
                  : null);
        giftSemantic = reason == null
            ? l10n.callsGiftButtonSemantic
            : l10n.callsGiftButtonUnavailableShort(
                l10n.callsGiftButtonSemantic,
              );
      } else {
        giftLabel = l10n.callsGiftAskButton;
        final cooldown = giftOptions.cooldownUntil;
        reason = gift.request != null
            ? l10n.callsGiftUnavailableWaiting
            : (!giftOptions.canRequest
                  ? (giftOptions.callCapReached
                        ? l10n.callsGiftCallCapReached(
                            giftOptions.callGiftLimit,
                          )
                        : (cooldown != null
                              ? l10n.callsGiftUnavailableCooldown
                              : l10n.callsGiftUnavailable))
                  : null);
        onGift = reason == null && !gift.isBusy
            ? () => _openGiftSheet(
                () => showGiftRequestSheet(context, peerName: peerName),
              )
            : null;
        giftSemantic = reason == null
            ? l10n.callsGiftAskButtonSemantic
            : l10n.callsGiftButtonUnavailable(
                l10n.callsGiftAskButtonSemantic,
                reason,
              );
      }
    }
    return LayoutBuilder(
      builder: (context, box) {
        if (pip is CallPipShowing) {
          // Same Stack, same first child: the remote view stays mounted (a
          // second view for the same uid would black one of them out).
          final pipVideo = showRemote && !view.ending;
          final warn =
              view.lowBalance || view.timeWarning != CallTimeWarning.none;
          final String status;
          if (view.ending) {
            status = _endedLabel(
              view.elapsedSeconds > 0
                  ? view.elapsedSeconds
                  : (view.call?.durationSeconds ?? 0),
            );
          } else if (connectingIncoming) {
            status = l10n.callsScreenStatusConnecting;
          } else if (ringing) {
            // Before the remote-video check: an outgoing video call that still
            // rings has no remote uid yet either.
            status = l10n.callsPipRinging;
          } else if (video && remoteUid == null) {
            status = l10n.callsScreenStatusConnecting;
          } else if (view.reconnecting) {
            status = l10n.callsScreenStatusReconnecting;
          } else {
            status = '$mm:$ss';
          }
          return Stack(
            fit: StackFit.expand,
            children: [
              // PiP always shows the peer, whatever the swap says.
              if (pipVideo)
                KeyedSubtree(key: _remoteSlot, child: remote)
              else
                CallPipCard(
                  name: peerName,
                  photoUrl: peer?.photo,
                  status: status,
                  muted: view.muted,
                ),
              if (pipVideo && warn)
                Positioned(
                  top: 6,
                  left: 6,
                  right: 6,
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: CallPipWarningPill(
                      label:
                          view.timeWarning != CallTimeWarning.none &&
                              view.talkSecondsRemaining != null
                          ? l10n.callsTimeWarningTitle
                          : l10n.callsScreenLowBalance,
                    ),
                  ),
                ),
            ],
          );
        }
        final compact = box.maxHeight < 520;
        final scale =
            MediaQuery.textScalerOf(context).scale(14).clamp(14, 28) / 14;
        // Short phones with big text or a banner: drop the footer line and
        // use slightly smaller buttons so the controls always fit.
        final tight =
            box.maxHeight < 700 &&
            (scale > 1.15 ||
                view.lowBalance ||
                view.timeWarning != CallTimeWarning.none);
        final landscape = box.maxWidth > box.maxHeight;
        final basePreview = landscape
            ? (compact ? const Size(128, 88) : const Size(168, 116))
            : const Size(112, 158);
        // Shrink the preview (down to 60%) when the space between the
        // measured top and bottom sections is smaller than it.
        final insets = MediaQuery.paddingOf(context);
        final topHeight = _topHeight;
        final bottomHeight = _bottomHeight;
        final gap =
            box.maxHeight -
            insets.top -
            insets.bottom -
            (topHeight ?? 0) -
            (bottomHeight ?? 0) -
            24;
        final fit = (topHeight == null || bottomHeight == null)
            ? 1.0
            : (gap / basePreview.height).clamp(0.6, 1.0);
        final previewSize = basePreview * fit;
        WidgetsBinding.instance.addPostFrameCallback((_) => _measureSections());
        // Both videos exist: a tap on the small one swaps them (this device
        // only; nothing is sent to the engine or the other side).
        final canSwap = showRemote && local != null && !view.ending;
        final swapped = _swapped && canSwap;
        final Widget? remoteSlot = showRemote
            ? KeyedSubtree(key: _remoteSlot, child: remote)
            : null;
        final Widget? localSlot = local == null
            ? null
            : KeyedSubtree(key: _localSlot, child: local);
        return Stack(
          fit: StackFit.expand,
          children: [
            if (showRemote) ...[
              swapped ? localSlot! : remoteSlot!,
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xBB090B18),
                      Colors.transparent,
                      Color(0xDD090B18),
                    ],
                  ),
                ),
              ),
            ] else
              CallBackdrop(photoUrl: peer?.photo),
            SafeArea(
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: Column(
                    children: [
                      Column(
                        key: _topKey,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CallTopBar(
                            compact: compact,
                            name: peerName,
                            photoUrl: peer?.photo,
                            video: video,
                            subtitle: subtitle,
                            chip: chip,
                            chipColor: chipColor,
                            onMinimize: payload != null && !view.ending
                                ? _minimize
                                : null,
                            onSafety:
                                payload != null &&
                                    !view.ending &&
                                    canReportCallPeer(payload)
                                ? () => _openSafety(payload)
                                : null,
                          ),
                          CoinPill(
                            compact: compact,
                            text: coinLine,
                            low: view.lowBalance,
                            onAddCoins: isCaller && billable
                                ? _openWallet
                                : null,
                          ),
                          if (view.peerMuted && !ringing && !view.ending)
                            PeerMutedPill(name: otherName),
                          if (giftOpen)
                            _giftOverlay(
                              gift,
                              giftOptions,
                              peerName,
                              compact: compact,
                            ),
                        ],
                      ),
                      Expanded(
                        child: showRemote
                            ? const SizedBox.shrink()
                            : CallCenter(
                                name: peerName,
                                photoUrl: peer?.photo,
                                headline: headline,
                                subline: subline,
                                // The ripple belongs to ringing and
                                // connecting only.
                                pulse: ringing,
                                audioClock: !video && !ringing
                                    ? '$mm:$ss'
                                    : null,
                                compact: compact,
                              ),
                      ),
                      Column(
                        key: _bottomKey,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (view.lowBalance ||
                              view.timeWarning != CallTimeWarning.none)
                            LowBalanceBanner(
                              compact: compact,
                              maxWidth: compact && video && landscape
                                  ? box.maxWidth - 2 * (previewSize.width + 14)
                                  : double.infinity,
                              secondsRemaining: view.secondsRemaining,
                              talkSecondsRemaining: view.talkSecondsRemaining,
                              warn: view.timeWarning != CallTimeWarning.none,
                              onBuyCoins: isCaller && billable
                                  ? _openWallet
                                  : null,
                            ),
                          if (!compact && !tight)
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                              ),
                              child: Text(
                                footer,
                                textAlign: TextAlign.center,
                                style: callSecondaryText(11),
                              ),
                            ),
                          CallControls(
                            video: video,
                            muted: view.muted,
                            speakerOn: view.speakerOn,
                            cameraOff: view.cameraOff,
                            compact: compact,
                            tight: tight,
                            onMute: () =>
                                _bloc.add(const ActiveCallMuteToggled()),
                            onSpeaker: () =>
                                _bloc.add(const ActiveCallSpeakerToggled()),
                            onCamera: () =>
                                _bloc.add(const ActiveCallCameraToggled()),
                            // Nothing to flip while the camera is off or the
                            // call is still being set up.
                            onFlip:
                                view.cameraOff ||
                                    view.ending ||
                                    view.call == null
                                ? null
                                : () => _bloc.add(
                                    const ActiveCallCameraSwitched(),
                                  ),
                            onEnd: () =>
                                _bloc.add(const ActiveCallHangUpRequested()),
                            giftLabel: giftLabel,
                            giftSemantic: giftSemantic,
                            giftHint: giftHint,
                            giftMuted: giftMuted,
                            onGift: onGift,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Center(
              child: GiftBurstOverlay(seq: _burstSeq, gift: _burstGift),
            ),
            if (video)
              DraggablePreview(
                area: box.biggest,
                insets: insets,
                size: previewSize,
                // Measured sections (estimates until the first layout).
                topReserve: (topHeight ?? (compact ? 70 : 112) * scale) + 8,
                bottomReserve:
                    (bottomHeight ??
                        (compact ? 96 : 224) * (0.7 + 0.3 * scale)) +
                    8,
                onTap: canSwap
                    ? () => setState(() => _swapped = !_swapped)
                    : null,
                tapSemantic: canSwap ? l10n.callsVideoSwapSemantic : null,
                child: swapped
                    ? remoteSlot!
                    : (localSlot ??
                          PreviewPlaceholder(cameraOff: view.cameraOff)),
              ),
          ],
        );
      },
    );
  }
}

enum _SafetyChoice { report, block }

/// The two safety actions of a running call.
class _SafetyMenu extends StatelessWidget {
  const _SafetyMenu();

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          minTileHeight: 56,
          leading: const Icon(Icons.flag_outlined, color: Palette.gold),
          title: Text(appText.safetyMenuReport),
          onTap: () => Navigator.of(context).pop(_SafetyChoice.report),
        ),
        ListTile(
          minTileHeight: 56,
          leading: const Icon(Icons.block_rounded, color: Palette.danger),
          title: Text(appText.safetyMenuBlock),
          onTap: () => Navigator.of(context).pop(_SafetyChoice.block),
        ),
      ],
    ),
  );
}

extension on _LiveCallPageState {
  /// The request card (caller) or waiting chip (callee), if a request is on.
  Widget _giftOverlay(
    CallGiftPanel gift,
    CallGiftOptions options,
    String name, {
    required bool compact,
  }) {
    final request = gift.request;
    if (request == null) return const SizedBox.shrink();
    if (request.mine) {
      return PendingGiftRequestChip(
        key: ValueKey('gift-pending-${request.id}'),
        name: name,
        request: request,
        cancelling: gift.busy == CallGiftBusy.cancelling,
        compact: compact,
        onCancel: () => _bloc.add(CallGiftRequestCancelled(request.id)),
      );
    }
    return IncomingGiftRequestCard(
      key: ValueKey('gift-request-${request.id}'),
      name: name,
      request: request,
      options: options,
      busy: gift.isBusy,
      compact: compact,
      // The gift on the card, at the price he saw: the server charges the
      // request as asked.
      onSend: () => _bloc.add(CallGiftRequestAccepted(request.id)),
      onDecline: () => _bloc.add(CallGiftRequestDeclined(request.id)),
    );
  }
}

/// What the screen shows, read from any call state.
class _LiveView {
  const _LiveView({
    required this.call,
    required this.channel,
    required this.video,
    required this.ringing,
    required this.ending,
    required this.muted,
    required this.cameraOff,
    required this.speakerOn,
    required this.remoteUid,
    required this.reconnecting,
    required this.elapsedSeconds,
    required this.lowBalance,
    required this.secondsRemaining,
    required this.balance,
    this.remoteCameraOff = false,
    this.peerMuted = false,
    this.talkSecondsRemaining,
    this.timeWarning = CallTimeWarning.none,
    this.gift,
  });

  factory _LiveView.of(ActiveCallState state) => switch (state) {
    ActiveCallLive() => _LiveView(
      call: state.call,
      channel: state.rtc?.channel,
      video: state.call?.isVideo ?? true,
      ringing: state is ActiveCallRinging,
      ending: state is ActiveCallEnding,
      muted: state.muted,
      cameraOff: state.cameraOff,
      speakerOn: state.speakerOn,
      remoteUid: state.remoteUid,
      remoteCameraOff: state.remoteCameraOff,
      peerMuted: state.remoteMuted,
      reconnecting: state.reconnecting,
      elapsedSeconds: state.elapsedSeconds,
      lowBalance: state.lowBalance,
      secondsRemaining: state.secondsRemaining,
      balance: state.balance,
      talkSecondsRemaining: state.talkSecondsRemaining,
      timeWarning: state.timeWarning,
      gift: state.gift,
    ),
    ActiveCallStarting(
      :final video,
      :final speakerOn,
      :final muted,
      :final cameraOff,
    ) =>
      _LiveView(
        call: null,
        channel: null,
        video: video,
        ringing: true,
        ending: false,
        muted: muted,
        cameraOff: cameraOff,
        speakerOn: speakerOn,
        remoteUid: null,
        reconnecting: false,
        elapsedSeconds: 0,
        lowBalance: false,
        secondsRemaining: null,
        balance: null,
      ),
    ActiveCallEnded(:final call) => _LiveView.idle(call),
    _ => _LiveView.idle(null),
  };

  /// After the call: the last frame until the screen closes.
  factory _LiveView.idle(CallRecord? call) => _LiveView(
    call: call,
    channel: null,
    video: call?.isVideo ?? true,
    ringing: false,
    ending: true,
    muted: false,
    cameraOff: false,
    speakerOn: false,
    remoteUid: null,
    reconnecting: false,
    elapsedSeconds: 0,
    lowBalance: false,
    secondsRemaining: null,
    balance: null,
  );

  final CallRecord? call;
  final String? channel;
  final bool video;

  /// Starting or ringing.
  final bool ringing;
  final bool ending;
  final bool muted;
  final bool cameraOff;
  final bool speakerOn;
  final int? remoteUid;
  final bool remoteCameraOff;
  final bool peerMuted;
  final bool reconnecting;
  final int elapsedSeconds;
  final bool lowBalance;
  final int? secondsRemaining;
  final int? balance;
  final int? talkSecondsRemaining;
  final CallTimeWarning timeWarning;
  final CallGiftPanel? gift;
}
