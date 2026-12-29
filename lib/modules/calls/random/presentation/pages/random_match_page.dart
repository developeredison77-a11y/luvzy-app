import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/navigation/app_routes.dart';
import '../../../../../core/text/text.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../safety/block/presentation/widgets/block_member_sheet.dart';
import '../../../../safety/domain/entities/member_report.dart';
import '../../../../safety/report/presentation/widgets/report_member_sheet.dart';
import '../../../../safety/safety_module.dart';
import '../../../calls/presentation/widgets/call_peer_safety.dart';
import '../../../../wallet/domain/entities/coin_package.dart';
import '../../../../wallet/purchase/presentation/bloc/purchase_bloc.dart';
import '../../../../wallet/purchase/presentation/bloc/purchase_event.dart';
import '../../../../wallet/purchase/presentation/bloc/purchase_state.dart';
import '../../../../wallet/purchase/presentation/widgets/confirm_coin_pack.dart';
import '../../../../wallet/purchase/presentation/widgets/purchase_notice.dart';
import '../../../domain/entities/call_outcomes.dart';
import '../../../domain/entities/call_target.dart';
import '../../../domain/entities/random_match.dart';
import '../../../live_call/presentation/bloc/active_call_bloc.dart';
import '../../../live_call/presentation/bloc/active_call_state.dart';
import '../../../live_call/presentation/start_call.dart';
import '../random_call_action.dart' show randomCallBusy;
import '../bloc/random_match_bloc.dart';
import '../bloc/random_match_event.dart';
import '../bloc/random_match_state.dart';
import '../widgets/match_countdown_ring.dart';
import '../widgets/random_coins_sheet.dart';
import '../widgets/random_match_chrome.dart';
import '../widgets/random_match_orbit.dart';

/// The Random Call page: searching with the orbit animation, the countdown
/// with the matched host, and every way a search can end. It never charges
/// anything: at the end of the countdown it hands the call to the app's call
/// flow (already confirmed, so no confirmation sheet).
///
/// Needs a [RandomMatchBloc] and a [PurchaseBloc] above it, the app's
/// `ActiveCallBloc` and a `MediaAuth` for photos.
class RandomMatchPage extends StatefulWidget {
  const RandomMatchPage({
    this.reportSheet = SafetySheets.report,
    this.blockSheet = SafetySheets.block,
    super.key,
  });

  /// The safety module's sheets (tests pass fakes).
  final CallReportSheet reportSheet;
  final CallBlockSheet blockSheet;

  @override
  State<RandomMatchPage> createState() => _RandomMatchPageState();
}

/// How long a handed-off call may show no sign of starting.
const _handOffTimeout = Duration(seconds: 5);

class _RandomMatchPageState extends State<RandomMatchPage> {
  late final AppLifecycleListener _lifecycle;
  Timer? _handOffTimer;
  bool _appForeground = true;
  bool _routeCurrent = true;
  bool _sentForeground = true;
  bool _handedOff = false;
  bool _callSeen = false;
  bool _exitPending = false;
  bool _sheetOpen = false;

  RandomMatchBloc get _bloc => context.read<RandomMatchBloc>();

  @override
  void initState() {
    super.initState();
    final current = WidgetsBinding.instance.lifecycleState;
    // Only `resumed` counts: the app switcher and recents (`inactive`) must
    // not ring a call, so the countdown pauses there and re-checks on return.
    _appForeground = current == null || current == AppLifecycleState.resumed;
    _sentForeground = _appForeground;
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        final foreground = state == AppLifecycleState.resumed;
        if (foreground == _appForeground) return;
        setState(() => _appForeground = foreground);
        _syncForeground();
      },
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _routeCurrent = ModalRoute.isCurrentOf(context) ?? true;
    _syncForeground();
    _maybeExit();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _handOffTimer?.cancel();
    super.dispose();
  }

  /// The page counts as in front only while the app is and no other route
  /// (the wallet, a sheet, the live call) covers it.
  void _syncForeground() {
    final foreground = _appForeground && _routeCurrent;
    if (foreground == _sentForeground) return;
    _sentForeground = foreground;
    _bloc.add(RandomMatchForegroundChanged(foreground));
  }

  void _maybeExit() {
    if (!_exitPending || !_routeCurrent) return;
    _exitPending = false;
    _close();
  }

  void _close() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) context.pop();
  });

  void _openWallet() {
    context.push<void>(AppRoutes.wallet).then((_) {
      if (mounted) _bloc.add(const RandomMatchReturnedFromWallet());
    });
  }

  void _openSheet() {
    if (_sheetOpen) return;
    _sheetOpen = true;
    showRandomCoinsSheet(
      context,
      match: _bloc,
      purchase: context.read<PurchaseBloc>(),
      onBuy: _buy,
      onOpenWallet: _openWallet,
    ).whenComplete(() => _sheetOpen = false);
  }

  /// Reports the matched host; a report that also blocks looks for someone
  /// else.
  Future<void> _report(RandomMatchHost host, int userId) async {
    final outcome = await widget.reportSheet(
      context,
      ReportTarget(
        userId: userId,
        name: host.name,
        source: ReportSource.randomMatch,
      ),
    );
    if (mounted && (outcome?.blocked ?? false)) {
      _bloc.add(const RandomMatchShuffleRequested());
    }
  }

  Future<void> _block(RandomMatchHost host, int userId) async {
    final scope = await widget.blockSheet(
      context,
      BlockTarget(userId: userId, name: host.name),
    );
    if (mounted && scope != null) {
      _bloc.add(const RandomMatchShuffleRequested());
    }
  }

  Future<void> _buy(CoinPackage pack) async {
    final match = _bloc;
    final purchase = context.read<PurchaseBloc>();
    final state = match.state;
    if (state is! RandomMatchCoinsState) return;
    final yes = await confirmCoinPack(
      context,
      pack,
      testMode: state.testMode,
      play: state.play,
    );
    if (!mounted) return;
    if (state.play != null && state.play!.priceOf(pack) == null) {
      match.add(const RandomMatchPlayPricesRequested());
    }
    if (!yes) return;
    match.add(RandomMatchPurchaseStarted(pack.id));
    purchase.add(
      PurchaseRequested(
        pack,
        platform: state.platform,
        playBilling: state.playBilling,
        alternativeBilling: state.alternativeBilling,
      ),
    );
  }

  void _onPurchase(BuildContext context, PurchaseState state) {
    final notice = purchaseNotice(appText, state);
    if (notice == null) return;
    AppToast.show(context, notice.text, type: notice.type);
    final match = context.read<RandomMatchBloc>();
    if (state is PurchaseSucceeded) {
      match.add(const RandomMatchPurchaseCompleted(verified: true));
    } else if (state is PurchasePending) {
      match.add(const RandomMatchPurchaseCompleted(verified: false));
    } else {
      match.add(const RandomMatchPurchaseAbandoned());
    }
    context.read<PurchaseBloc>().add(const PurchaseAcknowledged());
  }

  void _handOff(RandomMatchCallReady ready) {
    final match = _bloc;
    // The call flow drops a request while it is busy (the same rule that
    // disables the random-call buttons): do not wait for a call that will
    // never start.
    if (randomCallBusy(context.read<ActiveCallBloc>().state)) {
      match.add(const RandomMatchCallFailed());
      return;
    }
    final host = ready.host;
    final free = !host.billable;
    _handedOff = true;
    _callSeen = false;
    startCall(
      context,
      StartCallRequest(
        type: match.type,
        target: CallTarget.randomMatch(host.profileKey),
        peerName: host.name,
        peerPhoto: host.photoUrl,
        peerAge: host.age,
        rate: free ? null : host.coinsPerMinute,
        free: free,
        balance: ready.balance,
        preconfirmed: true,
      ),
    );
    match.add(const RandomMatchCallHandedOff());
    _armHandOffTimer();
  }

  void _armHandOffTimer() {
    _handOffTimer?.cancel();
    _handOffTimer = Timer(_handOffTimeout, _onHandOffTimeout);
  }

  /// No call started in time. A call still being prepared (a permission
  /// prompt, the server) is not stuck: only an idle call flow is, because it
  /// dropped the request.
  void _onHandOffTimeout() {
    if (!mounted || !_handedOff || _callSeen) return;
    if (context.read<ActiveCallBloc>().state is! ActiveCallIdle) {
      _armHandOffTimer();
      return;
    }
    _handedOff = false;
    _bloc.add(const RandomMatchCallFailed());
  }

  void _onActiveCall(BuildContext context, ActiveCallState state) {
    if (!_handedOff) return;
    final match = context.read<RandomMatchBloc>();
    if (state is ActiveCallStartFailed) {
      _handedOff = false;
      _handOffTimer?.cancel();
      if (state.reason == CallStartFailureReason.permissionDenied ||
          state.reason == CallStartFailureReason.permissionBlocked) {
        // The app-wide `IncomingCallHost` already shows the permission toast or
        // settings dialog. A generic failure here would only offer a Retry that
        // hits the same wall, so close the page instead.
        _exitPending = true;
        _maybeExit();
        return;
      }
      // A 422 shows the coins panel here. The app-wide `IncomingCallHost`
      // also explains it with its own "not enough coins" dialog (and may
      // open the wallet); that double message is accepted.
      match.add(
        RandomMatchCallFailed(
          requiredCoins: state.requiredCoins ?? state.failure?.requiredCoins,
          balance: state.balance ?? state.failure?.balance,
          statusCode:
              state.failure?.statusCode ??
              switch (state.reason) {
                CallStartFailureReason.insufficientCoins => 422,
                CallStartFailureReason.busy => 409,
                _ => null,
              },
          code: state.failure?.code,
        ),
      );
    } else if (state.isActive) {
      if (!_callSeen) {
        _callSeen = true;
        _handOffTimer?.cancel();
        match.add(const RandomMatchCallStarted());
      }
    } else if (_callSeen &&
        (state is ActiveCallIdle || state is ActiveCallEnded)) {
      _handedOff = false;
      _callSeen = false;
      _exitPending = true;
      _maybeExit();
    }
  }

  @override
  Widget build(BuildContext context) {
    final match = context.read<RandomMatchBloc>();
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          final state = match.state;
          if (state is RandomMatchCallReady) return;
          if (state is RandomMatchCallInitiated) {
            // Back is allowed only while the call flow did nothing with the
            // request (it would otherwise ring with no page to show it).
            if (!_callSeen &&
                context.read<ActiveCallBloc>().state is ActiveCallIdle) {
              _handedOff = false;
              _handOffTimer?.cancel();
              match.add(const RandomMatchCancelRequested());
            }
            return;
          }
          match.add(const RandomMatchCancelRequested());
        },
        child: MultiBlocListener(
          listeners: [
            BlocListener<RandomMatchBloc, RandomMatchState>(
              listenWhen: (prev, next) =>
                  next is RandomMatchCallReady && prev is! RandomMatchCallReady,
              listener: (_, state) => _handOff(state as RandomMatchCallReady),
            ),
            BlocListener<RandomMatchBloc, RandomMatchState>(
              listenWhen: (prev, next) =>
                  next is RandomMatchCancelled && prev is! RandomMatchCancelled,
              listener: (_, _) => _close(),
            ),
            BlocListener<RandomMatchBloc, RandomMatchState>(
              listenWhen: (prev, next) =>
                  next is RandomMatchInsufficientCoins &&
                  prev is! RandomMatchCoinsState,
              listener: (_, _) => _openSheet(),
            ),
            BlocListener<PurchaseBloc, PurchaseState>(listener: _onPurchase),
            BlocListener<ActiveCallBloc, ActiveCallState>(
              listener: _onActiveCall,
            ),
          ],
          child: Scaffold(
            backgroundColor: Palette.background,
            body: Stack(
              fit: StackFit.expand,
              children: [
                const RandomMatchBackdrop(),
                SafeArea(
                  child: Column(
                    children: [
                      BlocSelector<RandomMatchBloc, RandomMatchState, int?>(
                        selector: (state) => state.balance,
                        builder: (context, balance) => RandomMatchHeader(
                          balance: balance,
                          onAddCoins: _openWallet,
                        ),
                      ),
                      Expanded(
                        child: BlocBuilder<RandomMatchBloc, RandomMatchState>(
                          builder: (context, state) => _Content(
                            state: state,
                            animate:
                                _appForeground &&
                                _routeCurrent &&
                                (state is RandomMatchSearching ||
                                    state is RandomMatchShuffling ||
                                    state is RandomMatchInitial),
                            onAddCoins: _openSheet,
                            onReport: _report,
                            onBlock: _block,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Everything under the header, for one [state]. Scrolls when the screen is
/// too small, and sizes the stage from the space that is left.
class _Content extends StatelessWidget {
  const _Content({
    required this.state,
    required this.animate,
    required this.onAddCoins,
    required this.onReport,
    required this.onBlock,
  });

  final RandomMatchState state;
  final bool animate;
  final VoidCallback onAddCoins;
  final void Function(RandomMatchHost host, int userId) onReport;
  final void Function(RandomMatchHost host, int userId) onBlock;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(
      context,
    ).scale(1).clamp(1.0, 1.6).toDouble();
    return LayoutBuilder(
      builder: (context, c) {
        final room = c.maxHeight - 340 * scale;
        final side = math.max(
          160.0,
          math.min(room, math.min(c.maxWidth - 16, 340.0)),
        );
        final bloc = context.read<RandomMatchBloc>();
        return SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: c.maxHeight),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                  child: Column(
                    children: [
                      _title(state),
                      const SizedBox(height: 14),
                      if (state is! RandomMatchCallInitiated)
                        const RandomMatchLabel(),
                    ],
                  ),
                ),
                SizedBox.square(
                  dimension: side,
                  child: Center(child: _stage(context, side)),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
                  child: _Bottom(
                    state: state,
                    animate: animate,
                    bloc: bloc,
                    onAddCoins: onAddCoins,
                    onReport: onReport,
                    onBlock: onBlock,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _title(RandomMatchState state) {
    final l10n = appText;
    return switch (state) {
      RandomMatchShuffling() => RandomMatchTitle(
        lead: l10n.randomMatchTitleNew,
      ),
      RandomMatchFound() ||
      RandomMatchCountdown() ||
      RandomMatchConnecting() ||
      RandomMatchCallReady() ||
      RandomMatchCallInitiated() => RandomMatchTitle(
        lead: l10n.randomMatchWaiting,
      ),
      _ => RandomMatchTitle(
        lead: l10n.randomMatchTitleLead,
        accent: l10n.randomMatchTitleAccent,
      ),
    };
  }

  Widget _stage(BuildContext context, double side) {
    final state = this.state;
    switch (state) {
      case RandomMatchInitial() ||
          RandomMatchSearching() ||
          RandomMatchShuffling():
        return RandomMatchOrbit(
          photos: state.orbitPhotos,
          animate: animate,
          size: side,
        );
      case RandomMatchFound(:final host):
        return _hostRing(host, side, null, 5);
      case RandomMatchCountdown(:final host, :final secondsLeft, :final paused):
        return Opacity(
          opacity: paused ? .55 : 1,
          child: _hostRing(
            host,
            side,
            secondsLeft,
            context.read<RandomMatchBloc>().countdownSeconds,
          ),
        );
      case RandomMatchConnecting(:final host) ||
          RandomMatchCallReady(:final host) ||
          RandomMatchCallInitiated(:final host):
        return _ConnectingPhoto(host: host, side: side);
      case RandomMatchInsufficientCoins() || RandomMatchPurchasing():
        return _PanelIcon(Icons.toll_rounded, side: side);
      case RandomMatchNoHosts():
        return _PanelIcon(Icons.person_search_rounded, side: side);
      case RandomMatchHostUnavailable():
        return _PanelIcon(Icons.person_off_rounded, side: side);
      case RandomMatchFailed(:final kind):
        return _PanelIcon(
          kind == RandomMatchFailureKind.network
              ? Icons.wifi_off_rounded
              : Icons.error_outline_rounded,
          side: side,
        );
      case RandomMatchCancelled():
        return SizedBox.square(dimension: side);
    }
  }

  Widget _hostRing(
    RandomMatchHost host,
    double side,
    int? secondsLeft,
    int total,
  ) => MatchCountdownRing(
    secondsLeft: secondsLeft ?? total,
    total: total,
    photoUrl: host.photoUrl ?? '',
    size: side,
  );
}

class _PanelIcon extends StatelessWidget {
  const _PanelIcon(this.icon, {required this.side});

  final IconData icon;
  final double side;

  @override
  Widget build(BuildContext context) {
    final size = side * .5;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const RadialGradient(
          colors: [Color(0x55A855F7), Color(0x0A7C3AED)],
        ),
        border: Border.all(color: const Color(0x66A855F7)),
      ),
      child: Icon(icon, size: size * .45, color: const Color(0xFFEBDDFF)),
    );
  }
}

class _ConnectingPhoto extends StatelessWidget {
  const _ConnectingPhoto({required this.host, required this.side});

  final RandomMatchHost host;
  final double side;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: side,
    child: Stack(
      alignment: Alignment.center,
      children: [
        MatchCountdownRing(
          secondsLeft: 0,
          total: 1,
          photoUrl: host.photoUrl ?? '',
          size: side,
        ),
        SizedBox.square(
          dimension: side * .78,
          child: const CircularProgressIndicator(
            strokeWidth: 3,
            color: Color(0xFFE040FB),
          ),
        ),
      ],
    ),
  );
}

/// The text and buttons under the stage.
class _Bottom extends StatelessWidget {
  const _Bottom({
    required this.state,
    required this.animate,
    required this.bloc,
    required this.onAddCoins,
    required this.onReport,
    required this.onBlock,
  });

  final void Function(RandomMatchHost host, int userId) onReport;
  final void Function(RandomMatchHost host, int userId) onBlock;

  final RandomMatchState state;
  final bool animate;
  final RandomMatchBloc bloc;
  final VoidCallback onAddCoins;

  void _cancel() => bloc.add(const RandomMatchCancelRequested());
  void _retry() => bloc.add(const RandomMatchRetryRequested());
  void _shuffle() => bloc.add(const RandomMatchShuffleRequested());

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final state = this.state;
    final cancel = RandomMatchOutlineButton(
      label: l10n.randomMatchCancel,
      onPressed: _cancel,
    );
    switch (state) {
      case RandomMatchInitial() ||
          RandomMatchSearching() ||
          RandomMatchShuffling():
        final shuffling = state is RandomMatchShuffling;
        return _Column(
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                RandomMatchEqualizer(animate: animate),
                const SizedBox(width: 12),
                Flexible(
                  child: Text(
                    l10n.randomMatchSearching,
                    textAlign: TextAlign.center,
                    style: Styles.quicksand18SemiBold.copyWith(
                      color: Palette.white,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              shuffling
                  ? l10n.randomMatchShuffling
                  : l10n.randomMatchFewSeconds,
              textAlign: TextAlign.center,
              style: Styles.quicksand15.copyWith(color: Palette.muted),
            ),
            const SizedBox(height: 26),
            cancel,
          ],
        );
      case RandomMatchFound(:final host):
        return _hostBottom(
          context,
          host,
          state.balance,
          line: l10n.callsRandomConnectingIn(bloc.countdownSeconds),
          buttons: true,
        );
      case RandomMatchCountdown(:final host, :final secondsLeft, :final paused):
        return _hostBottom(
          context,
          host,
          state.balance,
          line: paused
              ? l10n.randomMatchPaused
              : l10n.callsRandomConnectingIn(secondsLeft),
          hint: paused ? l10n.randomMatchPausedHint : null,
          buttons: true,
        );
      case RandomMatchConnecting(:final host):
        return _hostBottom(
          context,
          host,
          state.balance,
          line: l10n.randomMatchConnecting,
          buttons: false,
          cancel: cancel,
        );
      case RandomMatchCallReady(:final host) ||
          RandomMatchCallInitiated(:final host):
        return _hostBottom(
          context,
          host,
          state.balance,
          line: l10n.randomMatchConnecting,
          buttons: false,
        );
      case RandomMatchInsufficientCoins() || RandomMatchPurchasing():
        return _Column(
          children: [
            _Message(randomNotEnoughText(state)),
            const SizedBox(height: 22),
            _Primary(l10n.randomMatchAddCoins, onAddCoins),
            const SizedBox(height: 12),
            cancel,
          ],
        );
      case RandomMatchNoHosts(:final exhausted):
        return _Column(
          children: [
            _Message(
              exhausted
                  ? l10n.randomMatchNoHostsSeenAll
                  : l10n.randomMatchNoHosts,
            ),
            const SizedBox(height: 22),
            _Primary(l10n.randomMatchTryAgain, _retry),
            const SizedBox(height: 12),
            cancel,
          ],
        );
      case RandomMatchHostUnavailable():
        return _Column(
          children: [
            _Message(l10n.randomMatchHostGone),
            const SizedBox(height: 22),
            _Primary(l10n.randomMatchFindElse, _retry),
            const SizedBox(height: 12),
            cancel,
          ],
        );
      case RandomMatchFailed(:final kind, :final message):
        final text = switch (kind) {
          RandomMatchFailureKind.network => l10n.randomMatchNoConnection,
          RandomMatchFailureKind.unavailable =>
            message ?? l10n.randomMatchUnavailable,
          RandomMatchFailureKind.forbidden =>
            message ?? l10n.randomMatchForbidden,
          RandomMatchFailureKind.other => message ?? l10n.randomMatchError,
        };
        final forbidden = kind == RandomMatchFailureKind.forbidden;
        return _Column(
          children: [
            _Message(text),
            const SizedBox(height: 22),
            if (forbidden)
              _Primary(l10n.randomMatchClose, _cancel)
            else ...[
              _Primary(l10n.randomMatchTryAgain, _retry),
              const SizedBox(height: 12),
              cancel,
            ],
          ],
        );
      case RandomMatchCancelled():
        return const SizedBox.shrink();
    }
  }

  Widget _hostBottom(
    BuildContext context,
    RandomMatchHost host,
    int? balance, {
    required String line,
    required bool buttons,
    String? hint,
    Widget? cancel,
  }) {
    final l10n = appText;
    final String billing;
    if (!host.billable) {
      billing = l10n.callsConfirmBillingFree;
    } else if (balance != null) {
      billing = l10n.callsConfirmBillingRateBalance(
        balance,
        host.coinsPerMinute,
      );
    } else {
      billing = l10n.callsConfirmBillingRate(host.coinsPerMinute);
    }
    final age = host.age;
    final name = age == null
        ? host.name
        : l10n.randomMatchPersonAge(host.name, age);
    return _Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Styles.quicksand20SemiBold.copyWith(
                  color: Palette.white,
                ),
              ),
            ),
            const SizedBox(width: 10),
            const Icon(Icons.circle, size: 9, color: Palette.good),
            const SizedBox(width: 5),
            Text(
              l10n.randomMatchOnline,
              style: Styles.quicksand13.copyWith(color: Palette.muted),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          line,
          key: const ValueKey('random-countdown-line'),
          textAlign: TextAlign.center,
          style: Styles.quicksand16SemiBold.copyWith(
            color: const Color(0xFFF08BE0),
          ),
        ),
        if (hint != null) ...[
          const SizedBox(height: 4),
          Text(
            hint,
            textAlign: TextAlign.center,
            style: Styles.quicksand13.copyWith(color: Palette.muted),
          ),
        ],
        const SizedBox(height: 8),
        Text(
          billing,
          key: const ValueKey('random-billing-line'),
          textAlign: TextAlign.center,
          style: Styles.quicksand12.copyWith(color: Palette.muted),
        ),
        const SizedBox(height: 18),
        if (buttons) ...[
          _Primary(
            l10n.randomMatchShuffle,
            _shuffle,
            icon: Icons.shuffle_rounded,
          ),
          const SizedBox(height: 12),
          RandomMatchOutlineButton(
            label: l10n.randomMatchCancel,
            onPressed: _cancel,
          ),
          if (host.userId case final userId?) ...[
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              children: [
                TextButton.icon(
                  key: const ValueKey('random-report'),
                  onPressed: () => onReport(host, userId),
                  icon: const Icon(Icons.flag_outlined, color: Palette.gold),
                  label: Text(l10n.safetyMenuReport),
                ),
                TextButton.icon(
                  key: const ValueKey('random-block'),
                  onPressed: () => onBlock(host, userId),
                  icon: const Icon(Icons.block_rounded, color: Palette.danger),
                  label: Text(l10n.safetyMenuBlock),
                ),
              ],
            ),
          ],
        ] else if (cancel != null)
          cancel,
      ],
    );
  }
}

class _Column extends StatelessWidget {
  const _Column({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.center,
    children: children,
  );
}

class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    key: const ValueKey('random-message'),
    textAlign: TextAlign.center,
    style: Styles.quicksand16.copyWith(color: Palette.white),
  );
}

class _Primary extends StatelessWidget {
  const _Primary(this.label, this.onPressed, {this.icon});

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 300),
    child: GradientButton(label: label, onPressed: onPressed, icon: icon),
  );
}
