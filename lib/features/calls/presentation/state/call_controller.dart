import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/text/english_text.dart';
import '../../../../core/network/customer_api.dart';
import '../../../../core/utils/uuid.dart';
import '../../../profile/presentation/state/profile_providers.dart';
import '../../../session/session_controller.dart';
import '../../../wallet/presentation/state/wallet_providers.dart';
import '../../data/call_background_service.dart';
import '../../data/call_models.dart';
import '../../data/call_permissions.dart';
import '../../data/call_repository.dart';
import '../../data/rtc_engine_gateway.dart';

/// Server call settings. Errors (including 503) read as "unavailable".
final callConfigProvider = FutureProvider<CallConfig>((ref) {
  final signedIn = ref.watch(
    sessionControllerProvider.select((session) => session.isAuthenticated),
  );
  if (!signedIn) return const CallConfig(enabled: false);
  return ref.watch(callRepositoryProvider).config();
});

/// Online hosts that can be called now (video/audio merged).
final callableProfilesProvider =
    FutureProvider.autoDispose<List<CallableProfile>>(
      (ref) => ref.watch(callRepositoryProvider).callableProfiles(),
    );

/// Recent calls for the call log.
final callHistoryProvider = FutureProvider.autoDispose<CallsPage>(
  (ref) => ref.watch(callRepositoryProvider).history(),
);

enum CallPhase { idle, starting, ringing, ongoing, ending, ended }

@immutable
class ActiveCallState {
  const ActiveCallState({
    this.phase = CallPhase.idle,
    this.call,
    this.rtc,
    this.muted = false,
    this.cameraOff = false,
    this.speakerOn = false,
    this.remoteUid,
    this.reconnecting = false,
    this.elapsedSeconds = 0,
    this.lowBalance = false,
    this.secondsRemaining,
    this.balance,
    this.endMessage,
  });

  final CallPhase phase;
  final CallPayload? call;
  final RtcCredentials? rtc;
  final bool muted;
  final bool cameraOff;

  /// Loudspeaker (true) or earpiece (false); headsets are routed by the OS.
  final bool speakerOn;
  final int? remoteUid;
  final bool reconnecting;
  final int elapsedSeconds;
  final bool lowBalance;
  final int? secondsRemaining;

  /// Caller's coin balance as last reported by the server.
  final int? balance;

  /// Why the call finished, for a one-time message on the previous screen.
  final String? endMessage;

  bool get active =>
      phase == CallPhase.starting ||
      phase == CallPhase.ringing ||
      phase == CallPhase.ongoing ||
      phase == CallPhase.ending;

  ActiveCallState copyWith({
    CallPhase? phase,
    CallPayload? call,
    RtcCredentials? rtc,
    bool? muted,
    bool? cameraOff,
    bool? speakerOn,
    Object? remoteUid = _keep,
    bool? reconnecting,
    int? elapsedSeconds,
    bool? lowBalance,
    Object? secondsRemaining = _keep,
    int? balance,
    String? endMessage,
  }) => ActiveCallState(
    phase: phase ?? this.phase,
    call: call ?? this.call,
    rtc: rtc ?? this.rtc,
    muted: muted ?? this.muted,
    cameraOff: cameraOff ?? this.cameraOff,
    speakerOn: speakerOn ?? this.speakerOn,
    remoteUid: identical(remoteUid, _keep) ? this.remoteUid : remoteUid as int?,
    reconnecting: reconnecting ?? this.reconnecting,
    elapsedSeconds: elapsedSeconds ?? this.elapsedSeconds,
    lowBalance: lowBalance ?? this.lowBalance,
    secondsRemaining: identical(secondsRemaining, _keep)
        ? this.secondsRemaining
        : secondsRemaining as int?,
    balance: balance ?? this.balance,
    endMessage: endMessage ?? this.endMessage,
  );
}

const Object _keep = Object();

enum CallStartFailure {
  permissionDenied,
  permissionBlocked,
  insufficientCoins,
  unavailable,
  rejected,
  busy,
  other,
}

class CallStartException implements Exception {
  const CallStartException(
    this.failure,
    this.message, {
    this.requiredCoins,
    this.balance,
  });
  final CallStartFailure failure;
  final String message;
  final int? requiredCoins;
  final int? balance;
  @override
  String toString() => message;
}

@immutable
class CallTimings {
  const CallTimings({
    this.ringPoll = const Duration(seconds: 2),
    this.tick = const Duration(seconds: 1),
  });
  final Duration ringPoll;
  final Duration tick;
}

final callTimingsProvider = Provider<CallTimings>((ref) => const CallTimings());

final activeCallProvider =
    NotifierProvider<ActiveCallController, ActiveCallState>(
      ActiveCallController.new,
    );

/// Owns the one live call: server state (ring polling, heartbeat, billing) and
/// the Agora engine. The call screen only renders this state.
class ActiveCallController extends Notifier<ActiveCallState> {
  RtcEngineGateway? _engine;
  StreamSubscription<RtcEvent>? _engineEvents;
  Timer? _ringTimer;
  Timer? _heartbeatTimer;
  Timer? _tickTimer;
  Timer? _peerGraceTimer;
  Timer? _renewRetryTimer;
  CallBackgroundService? _background;
  bool _busy = false;
  bool _ending = false;
  bool _concluding = false;
  bool _renewActive = false;
  bool _disposed = false;

  // Our own link and the peer's presence are tracked apart; the
  // `reconnecting` state is their union.
  bool _ownReconnecting = false;
  bool _peerReconnecting = false;
  int? _droppedPeerUid;

  // Running for 1 s after an exhaustion heartbeat so they cannot come in a burst.
  Timer? _exhaustionCooldown;

  // Fires at the exact end of the paid time of a low-balance call.
  Timer? _exhaustionTimer;

  /// Minimum gap between two exhaustion heartbeats.
  static const _exhaustionGap = Duration(seconds: 1);

  /// How long a dropped peer gets to come back before the server is asked.
  static const _peerGrace = Duration(seconds: 20);

  /// Waits between token renewal retries (one retry per entry).
  static const _renewBackoff = [
    Duration(seconds: 2),
    Duration(seconds: 5),
    Duration(seconds: 10),
  ];

  @override
  ActiveCallState build() {
    _disposed = false;
    ref.onDispose(() {
      _disposed = true;
      _cancelTimers();
      _engineEvents?.cancel();
      final engine = _engine;
      _engine = null;
      if (engine != null) unawaited(engine.release());
      _stopBackground();
    });
    return const ActiveCallState();
  }

  /// Whether a call is live (usable from widget `dispose`, where `ref` is not).
  bool get isActive => state.active;

  CallRepository get _repository => ref.read(callRepositoryProvider);

  /// Places a call. Throws [CallStartException]; nothing is left running then.
  Future<void> startOutgoing({
    required CallType type,
    required CallTarget target,
  }) async {
    if (state.active || _busy) {
      throw CallStartException(
        CallStartFailure.busy,
        'You are already on a call.',
      );
    }
    _busy = true;
    try {
      await _requirePermissions(video: type == CallType.video);
      state = ActiveCallState(
        phase: CallPhase.starting,
        speakerOn: type == CallType.video,
      );
      final CallSession session;
      try {
        session = await _repository.create(
          type: type,
          target: target,
          idempotencyKey: uuidV4(),
        );
      } on CustomerApiException catch (error) {
        state = const ActiveCallState();
        throw _startFailure(error);
      }
      _applyBalance(session.call.billing?.balance);
      state = ActiveCallState(
        phase: CallPhase.ringing,
        call: session.call,
        rtc: session.rtc,
        balance: session.call.billing?.balance,
        cameraOff: false,
        speakerOn: session.call.isVideo,
      );
      await _joinChannel(session);
      if (state.phase == CallPhase.ringing) _startRingPolling();
    } finally {
      _busy = false;
    }
  }

  /// Accepts a ringing call as the callee. Throws [CallStartException].
  Future<void> acceptIncoming(CallPayload incoming) async {
    if (state.active || _busy) {
      throw CallStartException(
        CallStartFailure.busy,
        'You are already on a call.',
      );
    }
    _busy = true;
    try {
      await _requirePermissions(video: incoming.isVideo);
      state = ActiveCallState(
        phase: CallPhase.starting,
        speakerOn: incoming.isVideo,
      );
      final CallSession session;
      try {
        session = await _repository.accept(incoming.id);
      } on CustomerApiException catch (error) {
        state = const ActiveCallState();
        throw _startFailure(error);
      }
      state = ActiveCallState(
        phase: CallPhase.ongoing,
        call: session.call,
        rtc: session.rtc,
        balance: session.call.billing?.balance,
        elapsedSeconds: session.call.durationSeconds,
        speakerOn: session.call.isVideo,
      );
      await _joinChannel(session);
      if (state.phase == CallPhase.ongoing) _startOngoingTimers();
    } finally {
      _busy = false;
    }
  }

  Future<void> _requirePermissions({required bool video}) async {
    final result = await ref
        .read(callPermissionsProvider)
        .request(video: video);
    switch (result) {
      case CallPermissionResult.granted:
        return;
      case CallPermissionResult.denied:
        throw CallStartException(
          CallStartFailure.permissionDenied,
          EnglishText.instance.t(
            video
                ? 'calls.permission.video_needed'
                : 'calls.permission.audio_needed',
          ),
        );
      case CallPermissionResult.permanentlyDenied:
        throw CallStartException(
          CallStartFailure.permissionBlocked,
          EnglishText.instance.t(
            video
                ? 'calls.permission.video_blocked'
                : 'calls.permission.audio_blocked',
          ),
        );
    }
  }

  CallStartException _startFailure(CustomerApiException error) {
    if (error.statusCode == 422 && error.requiredCoins != null) {
      return CallStartException(
        CallStartFailure.insufficientCoins,
        error.message,
        requiredCoins: error.requiredCoins,
        balance: error.balance,
      );
    }
    return switch (error.statusCode) {
      503 => CallStartException(CallStartFailure.unavailable, error.message),
      409 => CallStartException(CallStartFailure.busy, error.message),
      403 => CallStartException(CallStartFailure.rejected, error.message),
      _ => CallStartException(CallStartFailure.other, error.message),
    };
  }

  Future<void> _joinChannel(CallSession session) async {
    final engine = ref.read(rtcEngineFactoryProvider)();
    _engine = engine;
    _engineEvents = engine.events.listen(_onRtcEvent);
    await _startBackground(video: session.call.isVideo);
    try {
      await engine.join(
        appId: session.rtc.appId,
        token: session.rtc.token,
        channel: session.rtc.channel,
        uid: session.rtc.uid,
        video: session.call.isVideo,
      );
    } catch (error) {
      debugPrint('Agora join failed: $error');
      await _finish(
        message:
            'The call could not connect. Check your connection and try again.',
        notifyServer: true,
      );
    }
  }

  void _startRingPolling() {
    _ringTimer?.cancel();
    final interval = ref.read(callTimingsProvider).ringPoll;
    _ringTimer = Timer.periodic(interval, (_) => unawaited(_pollRinging()));
  }

  Future<void> _pollRinging() async {
    final call = state.call;
    if (call == null || state.phase != CallPhase.ringing || _ending) return;
    try {
      final latest = await _repository.get(call.id);
      if (_disposed ||
          state.phase != CallPhase.ringing ||
          state.call?.id != call.id) {
        return;
      }
      _applyServerCall(latest);
    } on CustomerApiException catch (error) {
      if (error.isUnauthorized) {
        await _finish(message: 'Your session expired.', notifyServer: false);
      }
    }
  }

  /// Shared by ring polling and heartbeats.
  void _applyServerCall(CallPayload latest) {
    if (latest.status.isTerminal) {
      unawaited(_finish(message: _endMessage(latest), notifyServer: false));
      return;
    }
    final billing = latest.billing;
    _applyBalance(billing?.balance);
    final wasRinging = state.phase == CallPhase.ringing;
    state = state.copyWith(
      call: latest,
      phase: latest.status == CallStatus.ongoing
          ? CallPhase.ongoing
          : state.phase,
      balance: billing?.balance,
      lowBalance: billing?.lowBalance ?? false,
      secondsRemaining: billing?.secondsRemaining,
      elapsedSeconds: latest.status == CallStatus.ongoing
          ? (wasRinging ? latest.durationSeconds : state.elapsedSeconds)
          : null,
    );
    if (wasRinging && latest.status == CallStatus.ongoing) {
      _ringTimer?.cancel();
      _startOngoingTimers();
    }
    _armExhaustionTimer(latest);
  }

  /// Schedules the server check for the exact moment the paid time of a call
  /// whose balance cannot pay the next minute runs out (the server rounds
  /// `seconds_remaining` up, so this is never early); the per-second tick is
  /// the fallback.
  void _armExhaustionTimer(CallPayload latest) {
    _exhaustionTimer?.cancel();
    _exhaustionTimer = null;
    final billing = latest.billing;
    final seconds = billing?.secondsRemaining;
    if (latest.status != CallStatus.ongoing ||
        latest.isIncoming ||
        !latest.isBillable ||
        billing == null ||
        !billing.lowBalance ||
        seconds == null) {
      return;
    }
    final callId = latest.id;
    _exhaustionTimer = Timer(
      seconds > 0 ? Duration(seconds: seconds) : _exhaustionGap,
      () {
        if (state.call?.id == callId) _checkExhausted();
      },
    );
  }

  void _startOngoingTimers() {
    _heartbeatTimer?.cancel();
    _tickTimer?.cancel();
    final tick = ref.read(callTimingsProvider).tick;
    _tickTimer = Timer.periodic(tick, (_) => _onTick());
    unawaited(_scheduleHeartbeat());
  }

  Future<void> _scheduleHeartbeat() async {
    var seconds = 15;
    try {
      seconds = (await ref.read(
        callConfigProvider.future,
      )).heartbeatIntervalSeconds;
    } catch (_) {
      // Fall back to the documented default cadence.
    }
    if (_disposed || state.phase != CallPhase.ongoing) return;
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(
      Duration(seconds: seconds < 1 ? 15 : seconds),
      (_) => unawaited(_heartbeat()),
    );
  }

  void _onTick() {
    if (state.phase != CallPhase.ongoing) return;
    final remaining = state.secondsRemaining;
    final next = remaining == null ? null : (remaining > 0 ? remaining - 1 : 0);
    state = state.copyWith(
      elapsedSeconds: state.elapsedSeconds + 1,
      secondsRemaining: next,
    );
    if (next == 0) _checkExhausted();
  }

  /// The paid horizon ran out while the balance is low: nothing more is
  /// funded, so ask the server now (at most once a second) instead of
  /// waiting for the next periodic heartbeat; it ends the call at once.
  /// `secondsRemaining` also reaches 0 at every minute boundary of a
  /// well-funded call, hence the low-balance condition.
  void _checkExhausted() {
    final call = state.call;
    if (state.phase != CallPhase.ongoing ||
        !state.lowBalance ||
        (_exhaustionCooldown?.isActive ?? false) ||
        call == null ||
        !call.isBillable ||
        call.isIncoming) {
      return;
    }
    _exhaustionCooldown = Timer(_exhaustionGap, () {});
    unawaited(_heartbeat());
  }

  Future<void> _heartbeat() async {
    final call = state.call;
    if (call == null || state.phase != CallPhase.ongoing || _ending) return;
    try {
      final latest = await _repository.heartbeat(call.id);
      if (_disposed ||
          state.phase != CallPhase.ongoing ||
          state.call?.id != call.id) {
        return;
      }
      _applyServerCall(latest);
    } on CustomerApiException catch (error) {
      if (error.isUnauthorized) {
        await _finish(message: 'Your session expired.', notifyServer: false);
      }
      // Other failures: the next heartbeat retries; the server ends the call
      // itself if heartbeats stay missing.
    }
  }

  void _onRtcEvent(RtcEvent event) {
    if (_ending || !state.active) return;
    switch (event) {
      case RtcJoined():
        // Video views become available once joined; rebuild to show them.
        state = state.copyWith();
      case RtcRemoteJoined(:final uid):
        if (uid == _droppedPeerUid) _clearPeerDrop();
        state = state.copyWith(remoteUid: uid);
        _syncReconnecting();
      case RtcRemoteOffline(:final uid, :final dropped):
        state = state.copyWith(remoteUid: null);
        if (state.phase != CallPhase.ongoing) return;
        if (dropped) {
          // Connection loss, not a hang-up: give the peer time to come back.
          _startPeerGrace(uid);
        } else {
          // The peer left, or the server ended the call and banned the
          // channel: the server tells which, and decides the message.
          unawaited(
            _concludeFromServer(
              fallbackMessage: EnglishText.instance.t(
                'calls.session.ended_by_peer_left',
              ),
              fallbackReason: 'hangup',
            ),
          );
        }
      case RtcLinkChanged():
        _onLinkChanged(event);
      case RtcTokenWillExpire() || RtcTokenExpired():
        unawaited(_renewToken());
      case RtcFailure(:final message):
        debugPrint('Agora error: $message');
    }
  }

  void _onLinkChanged(RtcLinkChanged event) {
    switch (event.state) {
      case RtcLinkState.reconnecting:
        _ownReconnecting = true;
        _syncReconnecting();
      case RtcLinkState.connected:
        _ownReconnecting = false;
        _syncReconnecting();
      case RtcLinkState.failed:
        unawaited(_concludeFromServer());
      case RtcLinkState.disconnected:
        switch (event.reason) {
          case RtcLinkReason.bannedByServer ||
              RtcLinkReason.invalidToken ||
              RtcLinkReason.tokenExpired ||
              RtcLinkReason.rejectedByServer:
            unawaited(_concludeFromServer());
          case RtcLinkReason.leftChannel ||
              RtcLinkReason.lost ||
              RtcLinkReason.other:
            break;
        }
      case RtcLinkState.connecting:
        break;
    }
  }

  void _syncReconnecting() {
    final value = _ownReconnecting || _peerReconnecting;
    if (value != state.reconnecting) {
      state = state.copyWith(reconnecting: value);
    }
  }

  void _startPeerGrace(int uid) {
    _droppedPeerUid = uid;
    _peerReconnecting = true;
    _syncReconnecting();
    _peerGraceTimer ??= Timer(_peerGrace, () {
      _peerGraceTimer = null;
      unawaited(_concludeFromServer());
    });
  }

  void _clearPeerDrop() {
    _peerGraceTimer?.cancel();
    _peerGraceTimer = null;
    _droppedPeerUid = null;
    _peerReconnecting = false;
  }

  /// The connection to the other side is gone or the engine was kicked out.
  /// The server decides what that means: when it already ended the call (the
  /// other side hung up, coins ran out, account suspended) we show its reason
  /// and send nothing; otherwise (or when it cannot be asked) we end the call
  /// ourselves with the given fallback, a lost connection by default.
  Future<void> _concludeFromServer({
    String? fallbackMessage,
    String fallbackReason = 'connection_lost',
  }) async {
    fallbackMessage ??= 'Call ended because the connection was lost.';
    if (_ending || _concluding || _disposed) return;
    _concluding = true;
    try {
      final call = state.call;
      CallPayload? latest;
      if (call != null) {
        try {
          latest = await _repository.get(call.id);
        } catch (_) {
          // Unreachable server: treat the connection as lost below.
        }
      }
      // A local hang-up or another conclusion may have won while waiting.
      if (_ending || _disposed || state.call?.id != call?.id) return;
      if (latest != null && latest.status.isTerminal) {
        await _finish(message: _endMessage(latest), notifyServer: false);
      } else {
        await _finish(
          message: fallbackMessage,
          notifyServer: true,
          reason: fallbackReason,
        );
      }
    } finally {
      _concluding = false;
    }
  }

  /// Fetches a fresh token and hands it to the engine. Network and 5xx
  /// failures are retried with a backoff; a call the server no longer knows or
  /// allows (404/409/403) is concluded through the server check.
  Future<void> _renewToken([int attempt = 0]) async {
    if (attempt == 0) {
      if (_renewActive) return;
      _renewActive = true;
    }
    final call = state.call;
    final engine = _engine;
    if (call == null || engine == null || _ending || _disposed) {
      _renewActive = false;
      return;
    }
    bool stillCurrent() =>
        !_disposed &&
        !_ending &&
        _engine == engine &&
        state.call?.id == call.id;
    try {
      final rtc = await _repository.token(call.id);
      if (stillCurrent()) await engine.renewToken(rtc.token);
      _renewActive = false;
      return;
    } catch (error) {
      if (!stillCurrent()) {
        _renewActive = false;
        return;
      }
      final status = error is CustomerApiException ? error.statusCode : null;
      if (status == 404 || status == 409 || status == 403) {
        _renewActive = false;
        unawaited(_concludeFromServer());
        return;
      }
      final retryable =
          error is! CustomerApiException ||
          status == null ||
          status >= 500 ||
          status == 429;
      if (!retryable || attempt >= _renewBackoff.length) {
        // A later onTokenPrivilegeWillExpire / onRequestToken tries again.
        _renewActive = false;
        return;
      }
      _renewRetryTimer = Timer(_renewBackoff[attempt], () {
        _renewRetryTimer = null;
        unawaited(_renewToken(attempt + 1));
      });
    }
  }

  Future<void> toggleMute() async {
    final muted = !state.muted;
    state = state.copyWith(muted: muted);
    await _engine?.setMuted(muted);
  }

  Future<void> toggleSpeaker() async {
    final on = !state.speakerOn;
    state = state.copyWith(speakerOn: on);
    await _engine?.setSpeakerphone(on);
  }

  Future<void> toggleCamera() async {
    final off = !state.cameraOff;
    state = state.copyWith(cameraOff: off);
    await _engine?.setCameraOff(off);
  }

  Future<void> switchCamera() async => _engine?.switchCamera();

  /// Local hang-up (also used by the back button).
  Future<void> hangUp() async {
    if (!state.active || _ending) return;
    await _finish(notifyServer: true);
  }

  /// Declines or cancels on the server, then tears everything down.
  Future<void> _finish({
    String? message,
    required bool notifyServer,
    String reason = 'hangup',
  }) async {
    if (_ending || _disposed) return;
    _ending = true;
    final call = state.call;
    final phaseBefore = state.phase;
    state = state.copyWith(phase: CallPhase.ending);
    _cancelTimers();
    _ownReconnecting = _peerReconnecting = false;
    _droppedPeerUid = null;
    if (notifyServer && call != null) {
      try {
        if (phaseBefore == CallPhase.ringing && !call.isIncoming) {
          await _repository.cancel(call.id);
        } else {
          await _repository.end(call.id, reason: reason);
        }
      } on CustomerApiException {
        // The server also ends calls by itself (timeout / stale heartbeat).
      }
    }
    await _releaseEngine();
    if (_disposed) return;
    ref.read(walletProvider.notifier).refresh().ignore();
    if (ref.exists(callHistoryProvider)) ref.invalidate(callHistoryProvider);
    _ending = false;
    state = ActiveCallState(
      phase: CallPhase.ended,
      call: state.call,
      endMessage: message,
    );
  }

  Future<void> _releaseEngine() async {
    unawaited(_engineEvents?.cancel());
    _engineEvents = null;
    final engine = _engine;
    _engine = null;
    if (engine != null) {
      await engine.leave();
      await engine.release();
    }
    _stopBackground();
  }

  Future<void> _startBackground({required bool video}) async {
    final service = ref.read(callBackgroundServiceProvider);
    _background = service;
    try {
      await service.start(video: video);
    } catch (error) {
      debugPrint('Call background service failed to start: $error');
    }
  }

  void _stopBackground() {
    final service = _background;
    _background = null;
    if (service == null) return;
    unawaited(
      Future<void>.sync(service.stop).catchError((Object error) {
        debugPrint('Call background service failed to stop: $error');
      }),
    );
  }

  /// The call screen calls this once it has left, so the next call starts clean.
  void reset() {
    if (state.phase == CallPhase.ended) state = const ActiveCallState();
  }

  void _applyBalance(int? balance) {
    if (balance != null) {
      ref.read(walletProvider.notifier).applyBalance(balance);
    }
  }

  void _cancelTimers() {
    _ringTimer?.cancel();
    _heartbeatTimer?.cancel();
    _tickTimer?.cancel();
    _peerGraceTimer?.cancel();
    _renewRetryTimer?.cancel();
    _exhaustionCooldown?.cancel();
    _exhaustionTimer?.cancel();
    _ringTimer = _heartbeatTimer = _tickTimer = null;
    _peerGraceTimer = _renewRetryTimer = _exhaustionCooldown = null;
    _exhaustionTimer = null;
    _renewActive = false;
  }

  Widget? localView() => _engine?.localView();
  Widget? remoteView() {
    final uid = state.remoteUid;
    final channel = state.rtc?.channel;
    if (uid == null || channel == null) return null;
    return _engine?.remoteView(uid: uid, channel: channel);
  }

  String _endMessage(CallPayload call) {
    final name = call.peer.name;
    return switch (call.endReason) {
      'insufficient_balance' =>
        call.isIncoming
            ? 'The call ended.'
            : 'Call ended because your coin balance ran out.',
      'connection_lost' => 'Call ended because the connection was lost.',
      'timeout' => EnglishText.instance.t('calls.session.no_answer_message', {
        'name': name,
      }),
      'rejected' => EnglishText.instance.t('calls.end.declined', {
        'name': name,
      }),
      'cancelled' => 'The call was cancelled.',
      'blocked' || 'ineligible' => 'This call could not be connected.',
      _ => switch (call.status) {
        CallStatus.missed => EnglishText.instance.t(
          'calls.session.no_answer_message',
          {'name': name},
        ),
        CallStatus.rejected => EnglishText.instance.t('calls.end.declined', {
          'name': name,
        }),
        CallStatus.cancelled => EnglishText.instance.t(
          'calls.session.cancelled_mine',
        ),
        CallStatus.failed => 'The call could not be connected.',
        _ => 'Call ended.',
      },
    };
  }
}

/// Foreground/background of the app; incoming-call polling pauses in the
/// background.
final appForegroundProvider = StateProvider<bool>((ref) => true);

final incomingCallProvider =
    NotifierProvider<IncomingCallController, CallPayload?>(
      IncomingCallController.new,
    );

class IncomingCallController extends Notifier<CallPayload?> {
  Timer? _timer;
  final Set<int> _handled = {};
  bool _polling = false;
  // Bumped on every rebuild and dispose so a poll that was in flight when the
  // session changed (sign-out) cannot publish its result afterwards.
  int _generation = 0;

  static const pollInterval = Duration(seconds: 3);

  @override
  CallPayload? build() {
    _generation++;
    _polling = false;
    final session = ref.watch(sessionControllerProvider);
    final foreground = ref.watch(appForegroundProvider);
    final inCall = ref.watch(activeCallProvider.select((call) => call.active));
    ref.onDispose(() {
      _generation++;
      _timer?.cancel();
      _timer = null;
    });
    // Calls are boy -> girl, so only girl accounts can receive them.
    final listening =
        session.isAuthenticated &&
        session.user?.profileType == 'girl' &&
        foreground &&
        !inCall;
    if (!listening) return null;
    // Coming (back) to the foreground or out of a call: re-read her status,
    // which the server may have switched offline after three unanswered
    // calls while polling was paused (this app has no realtime channel).
    unawaited(
      Future<void>.microtask(
        () => ref.read(myProfileProvider.notifier).reload(),
      ),
    );
    _timer = Timer.periodic(pollInterval, (_) => unawaited(_poll()));
    unawaited(Future<void>.microtask(_poll));
    return null;
  }

  Future<void> _poll() async {
    if (_polling) return;
    _polling = true;
    final generation = _generation;
    try {
      final call = await ref.read(callRepositoryProvider).incoming();
      if (generation != _generation) return;
      if (call == null || _handled.contains(call.id)) {
        if (call == null && state != null) {
          state = null;
          // It rang out or the caller hung up. The server sets a girl offline
          // after three unanswered calls in a row: re-read her status so the
          // Online switch shows it.
          unawaited(ref.read(myProfileProvider.notifier).reload());
        }
      } else if (state?.id != call.id) {
        state = call;
      }
    } on CustomerApiException {
      // Keep polling; a 401 is handled by the session controller.
    } finally {
      if (generation == _generation) _polling = false;
    }
  }

  /// Returns normally on success; throws [CallStartException] otherwise.
  Future<void> accept() async {
    final call = state;
    if (call == null) return;
    _handled.add(call.id);
    state = null;
    try {
      await ref.read(activeCallProvider.notifier).acceptIncoming(call);
    } catch (_) {
      // Still ringing on the server (e.g. permission denied): allow it to
      // surface again on the next poll.
      _handled.remove(call.id);
      rethrow;
    }
  }

  Future<void> decline() async {
    final call = state;
    if (call == null) return;
    _handled.add(call.id);
    state = null;
    try {
      await ref.read(callRepositoryProvider).reject(call.id);
    } on CustomerApiException {
      // The call expires on its own if the rejection could not be recorded.
    }
  }
}
