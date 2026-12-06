import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../data/services/rtc_video_views.dart';
import '../../../domain/entities/call_record.dart';
import '../bloc/active_call_bloc.dart';
import '../bloc/active_call_event.dart';
import '../bloc/active_call_state.dart';
import '../widgets/call_messages.dart';
import '../widgets/call_visuals.dart';
import '../widgets/live_call_sections.dart';

/// Full-screen live call. Renders the app-scoped [ActiveCallBloc]: ringing,
/// connecting, live, reconnecting and ending; leaves (with the reason) once
/// the call is over.
class LiveCallPage extends StatefulWidget {
  const LiveCallPage({super.key});

  @override
  State<LiveCallPage> createState() => _LiveCallPageState();
}

class _LiveCallPageState extends State<LiveCallPage> {
  late final ActiveCallBloc _bloc;
  bool _left = false;

  // The call ended while the wallet covered this screen.
  bool _closePending = false;
  bool _walletOpen = false;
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final state = _bloc.state;
      // Opened without a live call (for example after a restart): nothing to
      // show. A call that already failed to connect leaves with its reason.
      if (!state.isActive) {
        _leave(state is ActiveCallEnded ? state : null);
      }
    });
  }

  @override
  void dispose() {
    AppToast.dismiss(tag: _alertTag);
    // Never leave a call running without its screen. Deferred because state
    // must not change while the widget tree is being torn down.
    if (_bloc.state.isActive) {
      final bloc = _bloc;
      scheduleMicrotask(() {
        if (!bloc.isClosed) bloc.add(const ActiveCallHangUpRequested());
      });
    }
    super.dispose();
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

  /// Closes the screen once; [ended] carries the reason to show.
  void _leave(ActiveCallEnded? ended) {
    if (_left || !mounted) return;
    _left = true;
    AppToast.dismiss(tag: _alertTag);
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
    AppToast.dismiss(tag: _alertTag);
    try {
      await context.push(AppRoutes.wallet);
    } finally {
      _walletOpen = false;
    }
    if (!mounted) return;
    if (_closePending) {
      _closePending = false;
      _close();
      return;
    }
    if (_left) return;
    _bloc.add(const ActiveCallBalanceRefreshRequested());
  }

  void _alert(BuildContext context, CallTimeWarning stage) {
    if (ModalRoute.of(context)?.isCurrent != true) return;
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

  @override
  Widget build(BuildContext context) =>
      BlocListener<ActiveCallBloc, ActiveCallState>(
        listenWhen: (previous, next) =>
            next is ActiveCallLive &&
            next.timeWarningAlert > 0 &&
            next.timeWarningAlert !=
                (previous is ActiveCallLive ? previous.timeWarningAlert : 0),
        listener: (context, state) {
          if (state is ActiveCallLive) _alert(context, state.timeWarning);
        },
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
    builder: (context, state) => PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _bloc.add(const ActiveCallHangUpRequested());
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: callOverlayStyle,
        child: Scaffold(
          backgroundColor: Palette.background,
          body: _body(context, _LiveView.of(state)),
        ),
      ),
    ),
  );

  Widget _body(BuildContext context, _LiveView view) {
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
        video && !view.reconnecting && remoteUid != null && channel != null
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
      final earnings = payload?.earningsAmount;
      coinLine = earnings == null
          ? l10n.callsLiveCoinLineInProgress
          : l10n.callsLiveCoinLineEarned(earnings);
    } else if (!billable) {
      coinLine = l10n.callsLiveCoinLineFree;
    } else {
      coinLine = l10n.callsLiveCoinLineBalance(view.balance ?? '—', rate);
    }
    return LayoutBuilder(
      builder: (context, box) {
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
        return Stack(
          fit: StackFit.expand,
          children: [
            if (showRemote) ...[
              remote,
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
                          ),
                          CoinPill(
                            compact: compact,
                            text: coinLine,
                            low: view.lowBalance,
                            onAddCoins: isCaller && billable
                                ? _openWallet
                                : null,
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
                            onFlip: () =>
                                _bloc.add(const ActiveCallCameraSwitched()),
                            onEnd: () =>
                                _bloc.add(const ActiveCallHangUpRequested()),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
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
                child: local ?? PreviewPlaceholder(cameraOff: view.cameraOff),
              ),
          ],
        );
      },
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
    this.talkSecondsRemaining,
    this.timeWarning = CallTimeWarning.none,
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
      reconnecting: state.reconnecting,
      elapsedSeconds: state.elapsedSeconds,
      lowBalance: state.lowBalance,
      secondsRemaining: state.secondsRemaining,
      balance: state.balance,
      talkSecondsRemaining: state.talkSecondsRemaining,
      timeWarning: state.timeWarning,
    ),
    ActiveCallStarting(:final video, :final speakerOn) => _LiveView(
      call: null,
      channel: null,
      video: video,
      ringing: true,
      ending: false,
      muted: false,
      cameraOff: false,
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
  final bool reconnecting;
  final int elapsedSeconds;
  final bool lowBalance;
  final int? secondsRemaining;
  final int? balance;
  final int? talkSecondsRemaining;
  final CallTimeWarning timeWarning;
}
