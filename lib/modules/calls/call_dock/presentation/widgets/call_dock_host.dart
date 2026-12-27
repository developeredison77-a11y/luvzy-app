import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/confirm_dialog.dart';
import '../../../../../shared/widgets/member_avatar.dart';
import '../../../../app_status/gate/presentation/bloc/app_status_bloc.dart';
import '../../../../app_status/gate/presentation/bloc/app_status_state.dart';
import '../../../data/services/rtc_video_views.dart';
import '../../../domain/entities/call_record.dart';
import '../../../live_call/presentation/bloc/active_call_bloc.dart';
import '../../../live_call/presentation/bloc/active_call_event.dart';
import '../../../live_call/presentation/bloc/active_call_state.dart';
import '../../../live_call/presentation/widgets/call_messages.dart';
import '../../../live_call/presentation/widgets/call_pip_view.dart';
import '../../../live_call/presentation/widgets/call_visuals.dart';
import '../bloc/call_dock_bloc.dart';
import '../bloc/call_dock_state.dart';

/// Wraps the router's child (inside `IncomingCallHost`) and floats a small,
/// draggable call window over every screen while a call is active and the
/// full-screen call page is not on screen.
///
/// The router subtree is always the first child of one fixed [Stack], so it
/// is never rebuilt from scratch when the window appears or goes away.
class CallDockHost extends StatefulWidget {
  const CallDockHost({
    required this.child,
    required this.onExpand,
    required this.navigatorContext,
    super.key,
  });

  final Widget child;

  /// Opens the full-screen call page.
  final VoidCallback onExpand;

  /// A context inside the app navigator (dialogs and toasts), or null.
  final BuildContext? Function() navigatorContext;

  @override
  State<CallDockHost> createState() => _CallDockHostState();
}

class _CallDockHostState extends State<CallDockHost> {
  /// The window was tapped: it stays away until the page is on screen, so the
  /// peer's video is never mounted in both places at once.
  bool _expanding = false;
  Timer? _expandGuard;

  // The End confirm: its route (to close it when the call ends or the page
  // opens) and a guard against a second one.
  bool _endAsked = false;
  NavigatorState? _endNavigator;
  Route<dynamic>? _endRoute;

  /// A call page mounted at least once for the current call. A call that is
  /// still starting shows no window before that (no flash while its page is
  /// about to open).
  bool _pageSeen = false;

  // Where the window rests (kept for the whole session) and where the finger
  // holds it while dragging.
  bool _atRight = true;
  double _y = 132;
  Offset? _drag;

  @override
  void dispose() {
    _expandGuard?.cancel();
    super.dispose();
  }

  /// Closes the End confirm (and only that route) if it is open.
  void _closeEndDialog() {
    final navigator = _endNavigator;
    final route = _endRoute;
    _endNavigator = null;
    _endRoute = null;
    if (navigator != null && route != null && route.isActive) {
      navigator.removeRoute(route);
    }
  }

  void _expand() {
    // The member is answering the End question: tapping through is ignored.
    if (_expanding || _endAsked) return;
    setState(() => _expanding = true);
    // Hide first; the page opens once the window is gone from the tree.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onExpand();
    });
    _expandGuard?.cancel();
    // The page never opened (the call ended, a refused push): show again.
    _expandGuard = Timer(const Duration(milliseconds: 1500), () {
      if (mounted && _expanding) setState(() => _expanding = false);
    });
  }

  /// True while the floating window is what shows the call.
  bool _windowShown(ActiveCallState call, CallDockState dock) =>
      call.isActive &&
      dock is CallDockScreenHidden &&
      !_expanding &&
      (call is! ActiveCallStarting || _pageSeen);

  /// A maintenance or update block turned on (deferred) while the call is
  /// minimized: the rest of the app would only show errors, so the call page
  /// comes back, as if the window was tapped.
  void _onBlockDeferred() {
    final call = context.read<ActiveCallBloc>().state;
    if (!_windowShown(call, context.read<CallDockBloc>().state)) return;
    _expand();
    final toastContext = widget.navigatorContext();
    if (toastContext != null && toastContext.mounted) {
      AppToast.error(toastContext, appText.callsDockMinimizeBlockedByAppStatus);
    }
  }

  void _pageShown() {
    _pageSeen = true;
    _closeEndDialog();
    _expandGuard?.cancel();
    if (_expanding) setState(() => _expanding = false);
  }

  /// The call ended while only the floating window showed it.
  void _onEnded(ActiveCallBloc bloc) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || bloc.isClosed) return;
      final state = bloc.state;
      // A session end resets at once: no summary for a signed-out member.
      if (state is! ActiveCallEnded) return;
      if (context.read<CallDockBloc>().state is CallDockScreenShown) return;
      final call = state.call;
      final ran =
          call != null &&
          (call.answeredAt != null || call.status == CallStatus.ongoing);
      if (ran) {
        // The call page shows the summary and the rating.
        widget.onExpand();
        return;
      }
      final message = appText.callEndMessage(state.reason, call);
      final toastContext = widget.navigatorContext();
      if (message != null && toastContext != null && toastContext.mounted) {
        AppToast.info(toastContext, message);
      }
      bloc.add(const ActiveCallReset());
    });
  }

  Future<void> _end(ActiveCallBloc bloc) async {
    if (_endAsked) return;
    final dialogContext = widget.navigatorContext();
    if (dialogContext == null || !dialogContext.mounted) return;
    _endAsked = true;
    final l10n = appText;
    final answer = showConfirmDialog(
      dialogContext,
      title: l10n.callsBackEndTitle,
      message: l10n.callsDockEndConfirmMessage,
      confirm: l10n.callsScreenEndCall,
    );
    // The dialog's route is the top route right after it was pushed.
    final navigator = Navigator.of(dialogContext, rootNavigator: true);
    navigator.popUntil((route) {
      _endRoute = route;
      return true;
    });
    _endNavigator = navigator;
    final end = await answer;
    _endAsked = false;
    _endNavigator = null;
    _endRoute = null;
    if (end == true && !bloc.isClosed && bloc.state.isActive) {
      bloc.add(const ActiveCallHangUpRequested());
    }
  }

  @override
  Widget build(BuildContext context) => MultiBlocListener(
    listeners: [
      BlocListener<CallDockBloc, CallDockState>(
        listenWhen: (previous, next) => next is CallDockScreenShown,
        listener: (context, state) => _pageShown(),
      ),
      BlocListener<AppStatusBloc, AppStatusState>(
        listenWhen: (previous, next) =>
            !(previous is AppStatusBlocked && previous.deferred) &&
            next is AppStatusBlocked &&
            next.deferred,
        listener: (context, state) => _onBlockDeferred(),
      ),
      // The call is over: no End question about it, and the next call starts
      // with no page seen.
      BlocListener<ActiveCallBloc, ActiveCallState>(
        listenWhen: (previous, next) => previous.isActive && !next.isActive,
        listener: (context, state) {
          _pageSeen = false;
          _closeEndDialog();
        },
      ),
      BlocListener<ActiveCallBloc, ActiveCallState>(
        listenWhen: (previous, next) =>
            next is ActiveCallEnded &&
            previous is! ActiveCallEnded &&
            context.read<CallDockBloc>().state is CallDockScreenHidden &&
            !_expanding,
        listener: (context, state) => _onEnded(context.read<ActiveCallBloc>()),
      ),
    ],
    child: BlocBuilder<CallDockBloc, CallDockState>(
      builder: (context, dock) => BlocBuilder<ActiveCallBloc, ActiveCallState>(
        buildWhen: (previous, next) =>
            previous.isActive != next.isActive ||
            (previous is ActiveCallStarting) != (next is ActiveCallStarting),
        builder: (context, call) {
          final show = _windowShown(call, dock);
          return Stack(
            fit: StackFit.expand,
            children: [
              widget.child,
              if (show)
                Positioned.fill(
                  key: const ValueKey('call-dock-layer'),
                  child: _layer(context),
                ),
            ],
          );
        },
      ),
    ),
  );

  Widget _layer(BuildContext context) =>
      BlocBuilder<ActiveCallBloc, ActiveCallState>(
        builder: (context, state) {
          final view = _DockView.of(state);
          final media = MediaQuery.of(context);
          return LayoutBuilder(
            builder: (context, box) {
              final size = view.size;
              final pad = media.padding;
              final keyboard = media.viewInsets.bottom;
              const margin = 8.0;
              final left = pad.left + margin;
              final right = math.max(
                left,
                box.maxWidth - pad.right - margin - size.width,
              );
              final top = pad.top + margin;
              // Clear of the bottom navigation, or of the keyboard.
              final bottomReserve = keyboard > 0
                  ? keyboard + margin
                  : math.max(pad.bottom, 0) + 84;
              final bottom = math.max(
                top,
                box.maxHeight - bottomReserve - size.height,
              );
              final dragging = _drag;
              final y = (dragging?.dy ?? _y).clamp(top, bottom).toDouble();
              final x = dragging != null
                  ? dragging.dx.clamp(left, right).toDouble()
                  : (_atRight ? right : left);
              final animate =
                  dragging == null && !MediaQuery.disableAnimationsOf(context);
              return Stack(
                children: [
                  AnimatedPositioned(
                    key: const ValueKey('call-dock-position'),
                    duration: animate
                        ? const Duration(milliseconds: 200)
                        : Duration.zero,
                    curve: Curves.easeOutCubic,
                    left: x,
                    top: y,
                    width: size.width,
                    height: size.height,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onPanStart: (_) => setState(() => _drag = Offset(x, y)),
                      onPanUpdate: (details) => setState(
                        () => _drag = (_drag ?? Offset(x, y)) + details.delta,
                      ),
                      onPanEnd: (_) => _snap(box.maxWidth, size, left, right),
                      onPanCancel: () => _snap(box.maxWidth, size, left, right),
                      child: _DockWindow(
                        view: view,
                        onExpand: _expand,
                        onMute: () => context.read<ActiveCallBloc>().add(
                          const ActiveCallMuteToggled(),
                        ),
                        onEnd: () =>
                            unawaited(_end(context.read<ActiveCallBloc>())),
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      );

  void _snap(double width, Size size, double left, double right) {
    final held = _drag;
    if (held == null) return;
    setState(() {
      _y = held.dy;
      _atRight = held.dx + size.width / 2 >= width / 2;
      _drag = null;
    });
  }
}

/// What the floating window shows, read from any call state.
class _DockView {
  const _DockView({
    required this.call,
    required this.video,
    required this.ringing,
    required this.ending,
    required this.muted,
    required this.reconnecting,
    required this.elapsedSeconds,
    required this.warn,
    required this.giftAsked,
    required this.cameraOn,
    required this.remote,
  });

  factory _DockView.of(ActiveCallState state) {
    if (state is ActiveCallLive) {
      final call = state.call;
      final video = call?.isVideo ?? true;
      final ringing = state is ActiveCallRinging;
      final channel = state.rtc?.channel;
      final uid = state.remoteUid;
      final ending = state is ActiveCallEnding;
      final showsRemote =
          video &&
          !ringing &&
          !ending &&
          !state.reconnecting &&
          !state.remoteCameraOff &&
          uid != null &&
          channel != null;
      final request = state.gift.request;
      return _DockView(
        call: call,
        video: video,
        ringing: ringing,
        ending: ending,
        muted: state.muted,
        reconnecting: state.reconnecting,
        elapsedSeconds: state.elapsedSeconds,
        warn: state.lowBalance || state.timeWarning != CallTimeWarning.none,
        giftAsked: request != null && !request.mine,
        cameraOn: video && !ending && !state.cameraOff,
        remote: showsRemote ? (uid, channel) : null,
      );
    }
    final video = state is ActiveCallStarting ? state.video : true;
    return _DockView(
      call: null,
      video: video,
      ringing: true,
      ending: false,
      muted: state is ActiveCallStarting && state.muted,
      reconnecting: false,
      elapsedSeconds: 0,
      warn: false,
      giftAsked: false,
      cameraOn: video && state is ActiveCallStarting && !state.cameraOff,
      remote: null,
    );
  }

  final CallRecord? call;
  final bool video;
  final bool ringing;
  final bool ending;
  final bool muted;
  final bool reconnecting;
  final int elapsedSeconds;
  final bool warn;
  final bool giftAsked;

  /// A video call whose own camera is on: the peer sees the member.
  final bool cameraOn;

  /// The peer's video (uid, channel) when it is on.
  final (int, String)? remote;

  Size get size => video ? const Size(110, 160) : const Size(156, 96);

  String get status {
    final l10n = appText;
    if (ending) return l10n.callsPipEnded;
    final incoming = call?.isIncoming ?? false;
    if (ringing && incoming) return l10n.callsScreenStatusConnecting;
    if (ringing) return l10n.callsPipRinging;
    if (reconnecting) return l10n.callsScreenStatusReconnecting;
    final mm = (elapsedSeconds ~/ 60).toString().padLeft(2, '0');
    final ss = (elapsedSeconds % 60).toString().padLeft(2, '0');
    return '$mm:$ss';
  }
}

class _DockWindow extends StatelessWidget {
  const _DockWindow({
    required this.view,
    required this.onExpand,
    required this.onMute,
    required this.onEnd,
  });

  final _DockView view;
  final VoidCallback onExpand;
  final VoidCallback onMute;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final peer = view.call?.peer;
    final name = callPeerName(context, peer?.name ?? '');
    final remote = view.remote;
    final engine = context.read<ActiveCallBloc>().engine;
    final views = engine is RtcVideoViews ? engine as RtcVideoViews : null;
    final remoteView = remote == null
        ? null
        : views?.remoteView(uid: remote.$1, channel: remote.$2);
    final canControl = !view.ending;
    final Widget body;
    if (view.video) {
      body = Stack(
        fit: StackFit.expand,
        children: [
          if (remoteView != null)
            remoteView
          else
            CallPipCard(
              name: name,
              photoUrl: peer?.photo,
              status: view.status,
              muted: view.muted,
            ),
          if (remoteView != null)
            Positioned(
              top: 6,
              left: 6,
              child: _Chip(
                label: view.status,
                key: const ValueKey('dock-chip'),
              ),
            ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 6,
            child: _Controls(
              muted: view.muted,
              enabled: canControl,
              onMute: onMute,
              onEnd: onEnd,
            ),
          ),
        ],
      );
    } else {
      body = Stack(
        fit: StackFit.expand,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
            child: Align(
              alignment: Alignment.topLeft,
              child: Row(
                children: [
                  MemberAvatar(name: name, photoUrl: peer?.photo, size: 34),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Styles.quicksandDynamic(
                            size: 13,
                            weight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          view.status,
                          key: const ValueKey('dock-status'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Styles.quicksandDynamic(
                                size: 12,
                                color: Palette.white.withValues(alpha: 0.7),
                              ).copyWith(
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 6,
            child: _Controls(
              muted: view.muted,
              enabled: canControl,
              onMute: onMute,
              onEnd: onEnd,
            ),
          ),
        ],
      );
    }
    return Material(
      type: MaterialType.transparency,
      child: Semantics(
        container: true,
        label: l10n.callsDockWindowSemantic(name),
        hint: l10n.callsDockTapToReturn,
        button: true,
        onTap: onExpand,
        child: GestureDetector(
          key: const ValueKey('call-dock-window'),
          behavior: HitTestBehavior.opaque,
          onTap: onExpand,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Palette.background,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: view.warn ? Palette.gold : Glass.border,
                width: 1.5,
              ),
              boxShadow: Glass.glow(alpha: .45, blur: 18),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16.5),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (!view.video) ...[
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Palette.surface3, Palette.surface],
                        ),
                      ),
                    ),
                  ],
                  body,
                  if (view.cameraOn)
                    Positioned(
                      top: remoteView != null ? 30 : 6,
                      left: 6,
                      child: Semantics(
                        label: l10n.callsDockCameraOnSemantic,
                        excludeSemantics: true,
                        child: const _CameraChip(
                          key: ValueKey('dock-camera-on'),
                        ),
                      ),
                    ),
                  if (view.giftAsked)
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Semantics(
                        label: l10n.callsDockGiftRequest,
                        child: const DecoratedBox(
                          key: ValueKey('dock-gift-dot'),
                          decoration: BoxDecoration(
                            color: Palette.gold,
                            shape: BoxShape.circle,
                          ),
                          child: SizedBox(width: 10, height: 10),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, super.key});

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
    decoration: BoxDecoration(
      color: Glass.pillFill,
      borderRadius: BorderRadius.circular(Glass.pillRadius),
    ),
    child: Text(
      label,
      maxLines: 1,
      style: Styles.quicksandDynamic(
        size: 11,
        weight: FontWeight.w700,
      ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
    ),
  );
}

class _Controls extends StatelessWidget {
  const _Controls({
    required this.muted,
    required this.enabled,
    required this.onMute,
    required this.onEnd,
  });

  final bool muted;
  final bool enabled;
  final VoidCallback onMute;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _RoundButton(
          key: const ValueKey('dock-mute'),
          icon: muted ? Icons.mic_off_rounded : Icons.mic_rounded,
          background: muted ? Palette.white : Glass.pillFill,
          foreground: muted ? Palette.background : Palette.white,
          semantic: muted ? l10n.callsDockUnmute : l10n.callsDockMute,
          onTap: enabled ? onMute : null,
        ),
        const SizedBox(width: 14),
        _RoundButton(
          key: const ValueKey('dock-end'),
          icon: Icons.call_end_rounded,
          background: callEndRed,
          foreground: Palette.white,
          semantic: l10n.callsScreenEndCall,
          onTap: enabled ? onEnd : null,
        ),
      ],
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.background,
    required this.foreground,
    required this.semantic,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final Color background;
  final Color foreground;
  final String semantic;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    label: semantic,
    excludeSemantics: true,
    onTap: onTap,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Opacity(
        opacity: onTap == null ? 0.5 : 1,
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(color: background, shape: BoxShape.circle),
          child: Icon(icon, color: foreground, size: 18),
        ),
      ),
    ),
  );
}

/// "Camera on": the member's own camera is sending video.
class _CameraChip extends StatelessWidget {
  const _CameraChip({super.key});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      color: Glass.pillFill,
      borderRadius: BorderRadius.circular(Glass.pillRadius),
      border: Border.all(color: Palette.good.withValues(alpha: 0.7)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.videocam_rounded, color: Palette.good, size: 11),
        const SizedBox(width: 3),
        Text(
          appText.callsDockCameraOn,
          maxLines: 1,
          style: Styles.quicksandDynamic(size: 9, weight: FontWeight.w700),
        ),
      ],
    ),
  );
}
