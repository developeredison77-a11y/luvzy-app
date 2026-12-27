import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/text/text.dart';
import '../../../../../core/lifecycle/call_block.dart';
import '../../../../../core/navigation/app_back_handler.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/confirm_dialog.dart';
import '../../../call_dock/presentation/bloc/call_dock_bloc.dart';
import '../../../call_dock/presentation/bloc/call_dock_state.dart';
import '../../../call_dock/presentation/widgets/call_dock_host.dart';
import '../../../domain/entities/call_outcomes.dart';
import '../../../domain/entities/call_record.dart';
import '../../../live_call/presentation/bloc/active_call_bloc.dart';
import '../../../live_call/presentation/bloc/active_call_event.dart';
import '../../../live_call/presentation/bloc/active_call_state.dart';
import '../../../live_call/presentation/widgets/call_confirm_sheet.dart';
import '../bloc/incoming_call_bloc.dart';
import '../bloc/incoming_call_event.dart';
import '../bloc/incoming_call_state.dart';
import 'incoming_call_view.dart';

/// Wraps the whole app (calls module `wrapApp`):
/// - shows the full-screen ring over any screen and answers it;
/// - pauses incoming polling in the background and during a call;
/// - drives the outgoing flow's dialogs (confirmation, coin packs,
///   permissions) and opens the live call screen the moment a call starts,
///   so a call always has a screen to end it, whatever the launching widget
///   does meanwhile.
///
/// It sits above the router's navigator; dialogs use [navigatorKey].
class IncomingCallHost extends StatefulWidget {
  const IncomingCallHost({
    required this.router,
    required this.navigatorKey,
    required this.child,
    this.backBlockers,
    this.callBlock,
    super.key,
  });

  /// Swallows the system Back button while the ring screen shows, so Back
  /// never accepts or declines a call by accident.
  final AppBackBlockers? backBlockers;

  /// While it says blocked, a call answered from the notification is
  /// rejected instead of accepted.
  final CallBlock? callBlock;
  final GoRouter router;
  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  @override
  State<IncomingCallHost> createState() => _IncomingCallHostState();
}

class _IncomingCallHostState extends State<IncomingCallHost> {
  late final AppLifecycleListener _lifecycle;
  VoidCallback? _removeBackBlocker;
  VoidCallback? _removeExitHook;
  bool _liveOpen = false;

  /// A call is starting or ringing and no call page has opened for it yet: the
  /// next time no page is on screen, opening one is retried.
  bool _needsPage = false;

  /// Completes when the live call screen is closed again.
  Future<void>? _livePush;

  @override
  void initState() {
    super.initState();
    _removeBackBlocker = widget.backBlockers?.add(
      () => context.read<IncomingCallBloc>().state is IncomingCallRinging,
    );
    // Back on Home never exits while a call is active. It does not reopen the
    // call screen either: the floating call window is the way back to it.
    _removeExitHook = widget.backBlockers?.addExitHook(() {
      if (!context.read<ActiveCallBloc>().state.isActive) return false;
      final toastContext = _navigatorContext;
      if (toastContext != null) {
        AppToast.info(toastContext, appText.callsBackOnHomeInCallToast);
      }
      return true;
    });
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) => context.read<IncomingCallBloc>().add(
        IncomingCallForegroundChanged(_listensIn(state)),
      ),
    );
  }

  /// `inactive` (notification shade, app switcher, split screen without
  /// focus) still listens: the window is alive, so the in-app ring must not
  /// go silent there. Only `hidden`, `paused` and `detached` stop.
  static bool _listensIn(AppLifecycleState state) =>
      state == AppLifecycleState.resumed || state == AppLifecycleState.inactive;

  @override
  void dispose() {
    _removeBackBlocker?.call();
    _removeExitHook?.call();
    _lifecycle.dispose();
    super.dispose();
  }

  /// A context inside the app navigator's overlay (this host sits above
  /// the navigator), for dialogs, sheets and toasts.
  BuildContext? get _navigatorContext {
    final overlay = widget.navigatorKey.currentState?.overlay;
    if (overlay == null || !overlay.mounted) return null;
    BuildContext? inside;
    overlay.context.visitChildElements((child) => inside ??= child);
    return inside;
  }

  void _openLiveCall() {
    if (_liveOpen) return;
    // The call page is already on screen (opened by another route).
    if (context.read<CallDockBloc>().state is CallDockScreenShown) return;
    _liveOpen = true;
    _livePush = widget.router
        .push<void>(AppRoutes.liveCall)
        .whenComplete(() => _liveOpen = false);
  }

  Future<void> _confirm(ActiveCallAwaitingConfirmation state) async {
    final bloc = context.read<ActiveCallBloc>();
    final dialogContext = _navigatorContext;
    final start = dialogContext == null
        ? false
        : await showCallConfirmSheet(dialogContext, state.request);
    if (bloc.isClosed) return;
    bloc.add(
      start == true
          ? const OutgoingCallConfirmed()
          : const OutgoingCallDismissed(),
    );
  }

  void _onStartFailed(ActiveCallStartFailed state) {
    final incomingId = state.incomingCallId;
    if (incomingId != null) {
      // Still ringing on the server (for example permission denied): it may
      // surface again on the next poll.
      context.read<IncomingCallBloc>().add(IncomingCallReleased(incomingId));
    }
    // Only once the live call screen has closed itself (it was opened for
    // this very call): a dialog shown earlier would be popped instead.
    final closing = _liveOpen ? _livePush : null;
    (closing ?? Future<void>.value()).then((_) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _explain(state);
      });
    });
  }

  Future<void> _explain(ActiveCallStartFailed state) async {
    final dialogContext = _navigatorContext;
    if (dialogContext == null || !dialogContext.mounted) return;
    final l10n = appText;
    final incoming = state.incomingCallId != null;
    switch (state.reason) {
      case CallStartFailureReason.insufficientCoins when !incoming:
        final needed = state.requiredCoins;
        final balance = state.balance;
        final buy = await showConfirmDialog(
          dialogContext,
          title: l10n.callsFlowNotEnoughTitle,
          message: switch ((needed, balance)) {
            (final coins?, final have?) => l10n.callsFlowNotEnoughBoth(
              have,
              coins,
            ),
            (final coins?, null) => l10n.callsFlowNotEnoughCoins(coins),
            (null, final have?) => l10n.callsFlowNotEnoughBalance(have),
            (null, null) => l10n.callsFlowNotEnoughUnknown,
          },
          confirm: l10n.callsFlowViewPacks,
        );
        if (buy == true) widget.router.go(AppRoutes.wallet);
      case CallStartFailureReason.permissionBlocked when !incoming:
        final bloc = context.read<ActiveCallBloc>();
        final open = await showConfirmDialog(
          dialogContext,
          title: l10n.callsFlowPermissionTitle,
          message: state.video
              ? l10n.callsPermissionVideoBlocked
              : l10n.callsPermissionAudioBlocked,
          confirm: l10n.callsFlowOpenSettings,
        );
        if (open == true && !bloc.isClosed) {
          bloc.add(const ActiveCallPermissionSettingsRequested());
        }
      case _:
        AppToast.error(dialogContext, _failureText(l10n, state));
    }
  }

  static String _failureText(AppText l10n, ActiveCallStartFailed state) {
    final failure = state.failure;
    return switch (state.reason) {
      CallStartFailureReason.permissionDenied =>
        state.video
            ? l10n.callsPermissionVideoNeeded
            : l10n.callsPermissionAudioNeeded,
      CallStartFailureReason.permissionBlocked =>
        state.video
            ? l10n.callsPermissionVideoBlocked
            : l10n.callsPermissionAudioBlocked,
      _ when failure != null => l10n.failureMessage(failure),
      CallStartFailureReason.unavailable => l10n.callsUnavailableMessage,
      CallStartFailureReason.busy => l10n.callsSessionAlreadyOnCall,
      CallStartFailureReason.insufficientCoins =>
        l10n.callsFlowNotEnoughUnknown,
      CallStartFailureReason.rejected ||
      CallStartFailureReason.other => l10n.errorsUnknown,
    };
  }

  void _accept(CallRecord call) {
    context.read<IncomingCallBloc>().add(IncomingCallAnswered(call.id));
    context.read<ActiveCallBloc>().add(IncomingCallAcceptRequested(call));
  }

  void _decline() =>
      context.read<IncomingCallBloc>().add(const IncomingCallDeclined());

  @override
  Widget build(BuildContext context) => MultiBlocListener(
    listeners: [
      // A page left by `go` never completes its push future: the dock says
      // when no call page is open any more.
      BlocListener<CallDockBloc, CallDockState>(
        listenWhen: (previous, next) => previous != next,
        listener: (context, state) {
          if (state is CallDockScreenShown) {
            _needsPage = false;
            return;
          }
          _liveOpen = false;
          final call = context.read<ActiveCallBloc>().state;
          if (_needsPage &&
              (call is ActiveCallStarting || call is ActiveCallRinging)) {
            _openLiveCall();
          }
        },
      ),
      BlocListener<ActiveCallBloc, ActiveCallState>(
        listenWhen: (previous, next) => previous.isActive != next.isActive,
        listener: (context, state) {
          if (!state.isActive) _needsPage = false;
          context.read<IncomingCallBloc>().add(
            IncomingCallActiveCallChanged(state.isActive),
          );
        },
      ),
      BlocListener<ActiveCallBloc, ActiveCallState>(
        listenWhen: (previous, next) =>
            next is ActiveCallStarting && previous is! ActiveCallStarting,
        listener: (context, state) {
          final dock = context.read<CallDockBloc>();
          // A page that is closing cannot show this call; a page that stays
          // (a finished call's summary) takes over by itself.
          _needsPage = dock.state is CallDockScreenHidden || dock.leaving;
          _openLiveCall();
        },
      ),
      BlocListener<ActiveCallBloc, ActiveCallState>(
        listenWhen: (previous, next) =>
            next is ActiveCallAwaitingConfirmation &&
            previous is! ActiveCallAwaitingConfirmation,
        listener: (context, state) =>
            _confirm(state as ActiveCallAwaitingConfirmation),
      ),
      BlocListener<ActiveCallBloc, ActiveCallState>(
        listenWhen: (previous, next) =>
            next is ActiveCallStartFailed && previous != next,
        listener: (context, state) =>
            _onStartFailed(state as ActiveCallStartFailed),
      ),
      // Answered from the system notification: the same accept path as the
      // Accept button, without the ring screen.
      BlocListener<IncomingCallBloc, IncomingCallState>(
        listenWhen: (previous, next) => next is IncomingCallAnswering,
        listener: (context, state) {
          if (widget.callBlock?.blocked ?? false) {
            _decline();
          } else {
            _accept((state as IncomingCallAnswering).call);
          }
        },
      ),
      BlocListener<IncomingCallBloc, IncomingCallState>(
        listenWhen: (previous, next) => next is IncomingCallAnswerUnavailable,
        listener: (context, state) {
          final toastContext = _navigatorContext;
          if (toastContext != null) {
            AppToast.error(toastContext, appText.callsUnavailableMessage);
          }
        },
      ),
      BlocListener<IncomingCallBloc, IncomingCallState>(
        listenWhen: (previous, next) =>
            previous is IncomingCallIdle && next is IncomingCallRinging,
        // A ring covers whatever was being typed: close the keyboard and
        // stop keystrokes reaching the field hidden behind the ring screen.
        listener: (context, state) =>
            WidgetsBinding.instance.addPostFrameCallback(
              (_) => FocusManager.instance.primaryFocus?.unfocus(),
            ),
      ),
    ],
    child: BlocBuilder<IncomingCallBloc, IncomingCallState>(
      builder: (context, state) => Stack(
        fit: StackFit.expand,
        children: [
          CallDockHost(
            onExpand: _openLiveCall,
            navigatorContext: () => _navigatorContext,
            child: widget.child,
          ),
          if (state case IncomingCallRinging(:final call))
            Positioned.fill(
              child: IncomingCallView(
                call: call,
                onAccept: () => _accept(call),
                onDecline: _decline,
              ),
            ),
        ],
      ),
    ),
  );
}
