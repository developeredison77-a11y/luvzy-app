import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../../core/text/text.dart';
import '../../../../../core/utils/uuid.dart';
import '../../../domain/entities/call_activity.dart';
import '../../../domain/entities/call_config.dart';
import '../../../domain/entities/call_gift.dart';
import '../../../domain/entities/call_outcomes.dart';
import '../../../domain/entities/call_record.dart';
import '../../../domain/entities/call_target.dart';
import '../../../domain/entities/gift_catalog_item.dart';
import '../../../domain/entities/ongoing_call_ui.dart';
import '../../../domain/services/call_device_services.dart';
import '../../../domain/services/rtc_engine.dart';
import '../../../domain/usecases/accept_call.dart';
import '../../../domain/usecases/cancel_call.dart';
import '../../../domain/usecases/cancel_call_gift_request.dart';
import '../../../domain/usecases/end_call.dart';
import '../../../domain/usecases/get_call.dart';
import '../../../domain/usecases/get_call_config.dart';
import '../../../domain/usecases/get_gift_catalog.dart';
import '../../../domain/usecases/open_call_permission_settings.dart';
import '../../../domain/usecases/renew_call_token.dart';
import '../../../domain/usecases/request_call_gift.dart';
import '../../../domain/usecases/respond_to_call_gift_request.dart';
import '../../../domain/usecases/report_call_activity.dart';
import '../../../domain/usecases/request_call_permissions.dart';
import '../../../domain/usecases/send_call_gift.dart';
import '../../../domain/usecases/send_call_heartbeat.dart';
import '../../../domain/usecases/start_call.dart';
import '../../../domain/usecases/watch_call_changes.dart';
import 'active_call_event.dart';
import 'active_call_state.dart';

/// Poll and clock cadence of a call (shorter in some tests).
class CallTimings {
  const CallTimings({
    this.ringPoll = const Duration(seconds: 2),
    this.tick = const Duration(seconds: 1),
  });

  final Duration ringPoll;
  final Duration tick;
}

enum _Phase { idle, starting, ringing, ongoing, ending, ended }

/// Owns the one live call: server state (ring polling, heartbeat, billing
/// reported by the server) and the media engine. App-scoped; the live call
/// screen only renders its state.
///
/// Money is server-authoritative: balance, low balance, paid seconds and
/// the end of an exhausted call all come from heartbeat/poll answers. The
/// local countdown only decides when to ask the server again.
class ActiveCallBloc extends Bloc<ActiveCallEvent, ActiveCallState> {
  ActiveCallBloc({
    required GetCallConfig getConfig,
    required StartCall startCall,
    required AcceptCall acceptCall,
    required GetCall getCall,
    required CancelCall cancelCall,
    required EndCall endCall,
    required SendCallHeartbeat sendHeartbeat,
    required RenewCallToken renewToken,
    required WatchCallChanges watchChanges,
    required ReportCallActivity reportActivity,
    required RequestCallPermissions requestPermissions,
    required OpenCallPermissionSettings openPermissionSettings,
    required RtcEngineGatewayFactory engineFactory,
    required CallBackgroundService backgroundService,
    required OngoingCallControls systemControls,
    required CallPictureInPicture pictureInPicture,
    required CallRingback ringback,
    required GetGiftCatalog getGiftCatalog,
    required SendCallGift sendGift,
    required RequestCallGift requestGift,
    required RespondToCallGiftRequest respondToGiftRequest,
    required CancelCallGiftRequest cancelGiftRequest,
    CallTimings timings = const CallTimings(),
    String Function() newKey = uuidV4,
    DateTime Function() now = DateTime.now,
    int Function()? monotonicMs,
  }) : _getConfig = getConfig,
       _startCall = startCall,
       _acceptCall = acceptCall,
       _getCall = getCall,
       _cancelCall = cancelCall,
       _endCall = endCall,
       _sendHeartbeat = sendHeartbeat,
       _renewCallToken = renewToken,
       _watchChanges = watchChanges,
       _reportActivity = reportActivity,
       _requestPermissions = requestPermissions,
       _openPermissionSettings = openPermissionSettings,
       _engineFactory = engineFactory,
       _background = backgroundService,
       _systemControls = systemControls,
       _pictureInPicture = pictureInPicture,
       _ringback = ringback,
       _getGiftCatalog = getGiftCatalog,
       _sendGift = sendGift,
       _requestGift = requestGift,
       _respondToGiftRequest = respondToGiftRequest,
       _cancelGiftRequest = cancelGiftRequest,
       _timings = timings,
       _newKey = newKey,
       clock = now,
       _monotonicMs = monotonicMs,
       super(const ActiveCallIdle()) {
    on<ActiveCallStarted>(_onStarted);
    on<OutgoingCallRequested>(_onOutgoingRequested);
    on<OutgoingCallConfirmed>(_onOutgoingConfirmed);
    on<OutgoingCallDismissed>(_onOutgoingDismissed);
    on<IncomingCallAcceptRequested>(_onAcceptRequested);
    on<ActiveCallHangUpRequested>(_onHangUp);
    on<ActiveCallMuteToggled>(_onMuteToggled);
    on<ActiveCallSpeakerToggled>(_onSpeakerToggled);
    on<ActiveCallCameraToggled>(_onCameraToggled);
    on<ActiveCallCameraSwitched>(_onCameraSwitched);
    on<ActiveCallReset>(_onReset);
    on<ActiveCallSessionEnded>(_onSessionEnded);
    on<ActiveCallPermissionSettingsRequested>(_onOpenSettings);
    on<ActiveCallRingPollDue>(_onRingPollDue);
    on<ActiveCallTicked>(_onTicked);
    on<ActiveCallHeartbeatDue>(_onHeartbeatDue);
    on<ActiveCallBalanceRefreshRequested>(_onBalanceRefreshRequested);
    on<ActiveCallExhaustionDue>(_onExhaustionDue);
    on<ActiveCallPeerGraceExpired>(_onPeerGraceExpired);
    on<ActiveCallTokenRenewalDue>(_onTokenRenewalDue);
    on<ActiveCallTokenRecoveryDue>(_onTokenRecoveryDue);
    on<ActiveCallTokenRecoveryExpired>(_onTokenRecoveryExpired);
    on<ActiveCallRtcEventReceived>(_onRtcEvent);
    on<ActiveCallServerChanged>(_onServerChanged);
    on<ActiveCallGiftCatalogRequested>(_onGiftCatalog);
    on<CallGiftSendRequested>(_onGiftSend);
    on<CallGiftRequestAccepted>(_onGiftAccept);
    on<CallGiftRequestDeclined>(_onGiftDecline);
    on<CallGiftRequestSubmitted>(_onGiftSubmit);
    on<CallGiftRequestCancelled>(_onGiftCancel);
    on<ActiveCallGiftRequestExpiryDue>(_onGiftExpiry);
    on<ActiveCallGiftCooldownDue>(_onGiftCooldownDue);
  }

  final GetCallConfig _getConfig;
  final StartCall _startCall;
  final AcceptCall _acceptCall;
  final GetCall _getCall;
  final CancelCall _cancelCall;
  final EndCall _endCall;
  final SendCallHeartbeat _sendHeartbeat;
  final RenewCallToken _renewCallToken;
  final WatchCallChanges _watchChanges;
  final ReportCallActivity _reportActivity;
  final RequestCallPermissions _requestPermissions;
  final OpenCallPermissionSettings _openPermissionSettings;
  final RtcEngineGatewayFactory _engineFactory;
  final CallBackgroundService _background;
  final OngoingCallControls _systemControls;
  final CallPictureInPicture _pictureInPicture;
  final CallRingback _ringback;
  final GetGiftCatalog _getGiftCatalog;
  final SendCallGift _sendGift;
  final RequestCallGift _requestGift;
  final RespondToCallGiftRequest _respondToGiftRequest;
  final CancelCallGiftRequest _cancelGiftRequest;
  final CallTimings _timings;
  final String Function() _newKey;

  /// The device clock; sheets read it too so countdowns can be tested.
  final DateTime Function() clock;

  // Milliseconds from a clock that never jumps (tests inject it). The call
  // timer uses it so a device time change or a slow reply cannot move it.
  final int Function()? _monotonicMs;
  late final Stopwatch _watch = Stopwatch()..start();
  int _mono() => _monotonicMs?.call() ?? _watch.elapsedMilliseconds;

  /// Minimum gap between two exhaustion heartbeats.
  static const _exhaustionGap = Duration(seconds: 1);

  /// How long a dropped peer gets to come back before the server is asked.
  static const _peerGrace = Duration(seconds: 20);

  /// A token that ends this much before `funded_until` gets renewed.
  static const _fundedSlack = Duration(seconds: 1);

  /// Renew a token (callee, or a caller without billing) this close to its end.
  static const _expiryLead = Duration(seconds: 35);

  /// Waits between token renewal retries (one retry per entry).
  static const _renewBackoff = [
    Duration(seconds: 2),
    Duration(seconds: 5),
    Duration(seconds: 10),
  ];

  /// How long the app tries to bring the media link back after its token
  /// expired (a short network drop across the expiry) before it asks the
  /// server to conclude. Within the server's 60 s heartbeat-silence rule.
  static const _tokenRecoveryWindow = Duration(seconds: 30);

  /// Wait after a renewal for the link to come back before rejoining.
  static const _recoveryVerifyWait = Duration(seconds: 6);

  /// Wait before another recovery round after a failed server or engine call.
  static const _recoveryRetryGap = Duration(seconds: 3);

  /// Wait before trying to conclude again while another conclusion runs.
  static const _recoveryConcludeGap = Duration(seconds: 1);

  // ---- The call (the state is built from these) ----
  _Phase _phase = _Phase.idle;
  CallRecord? _call;
  RtcCredentials? _rtc;
  bool _video = true;
  bool _muted = false;
  bool _cameraOff = false;
  bool _speakerOn = false;
  int? _remoteUid;
  bool _remoteCameraOff = false;
  bool _remoteMuted = false;
  CallControlIssue _controlIssue = CallControlIssue.none;
  int _controlSeq = 0;
  bool _reconnecting = false;
  int _elapsed = 0;
  bool _lowBalance = false;
  int? _secondsRemaining;
  int? _balance;
  int? _talk;
  CallTimeWarning _warning = CallTimeWarning.none;
  CallTimeWarning _alertedStage = CallTimeWarning.none;
  int _alertSeq = 0;
  int _engineRevision = 0;

  // ---- Gifts ----
  CallGiftBusy _giftBusy = CallGiftBusy.none;
  String? _giftFailureMessage;
  FailureKind? _giftFailureKind;
  int _giftFailureSeq = 0;
  CallGiftNotice _giftNotice = CallGiftNotice.none;
  int _giftNoticeCoins = 0;
  CallGiftInfo? _giftNoticeGift;
  int _giftNoticeSeq = 0;
  List<GiftCatalogItem> _giftCatalog = const [];
  CallGiftCatalogStatus _giftCatalogStatus = CallGiftCatalogStatus.idle;

  // The request the expiry timer is armed for, and the call clock
  // (`_elapsed`) at which it ends.
  int? _armedRequestId;
  int _requestEndsAt = 0;

  // Refetches the call when her cooldown passes.
  Timer? _cooldownTimer;

  // A request that ran out locally; the panel hides it.
  int? _hiddenRequestId;

  // Last incoming request already announced.
  int? _announcedRequestId;
  Timer? _giftExpiryTimer;

  // Key of the last attempt that got no answer, what it was for, the coins
  // it moves, the coins already sent when it was made and the call clock at
  // which it stops being reused.
  String? _giftKey;
  String? _giftKeyFor;
  int _giftKeyCoins = 0;
  int _giftKeyBaseSent = 0;
  int _giftKeyUntil = 0;

  /// How long (call seconds) a key survives a failed attempt.
  static const _giftKeySeconds = 30;

  // ---- Machinery ----
  StartCallRequest? _pending;
  RtcEngineGateway? _engine;

  // Public Agora app id of the calls config (null when it has none) and the
  // one the ringing preview engine was started with.
  String? _configAppId;
  String? _previewAppId;
  Future<bool>? _previewTask;
  StreamSubscription<RtcEvent>? _engineEvents;
  StreamSubscription<void>? _serverChanges;
  StreamSubscription<CallControlAction>? _controlActions;
  StreamSubscription<CallPipChange>? _pipChanges;

  // What the system side (notification, Picture-in-Picture) last got, and
  // when the call was answered (for its chronometer).
  OngoingCallSnapshot _systemSnapshot = OngoingCallSnapshot.none;
  DateTime? _ongoingSince;
  // The call timer's server anchor: answer time and (server minus device
  // clock) offset, both from the call payload. Null on an older backend,
  // where the timer counts locally.
  int? _anchorMs;
  int? _clockOffsetMs;
  // True once a payload carried the precise millisecond fields.
  bool _preciseClock = false;
  Timer? _ringTimer;
  Timer? _heartbeatTimer;
  Timer? _tickTimer;
  Timer? _peerGraceTimer;
  Timer? _renewRetryTimer;
  bool _backgroundRunning = false;
  bool _ringbackOn = false;
  bool _busy = false;
  bool _ending = false;

  // The session ended while a call ran: whichever end is under way finishes
  // as idle, never as an ended call with a summary.
  bool _sessionEnded = false;
  bool _concluding = false;
  bool _renewActive = false;

  // Recovery from an expired media token: open while the window runs.
  bool _recovering = false;
  bool _recoveryBusy = false;
  bool _recoveryRejoin = false;
  // The engine is busy joining or reconnecting: it must not be left now.
  bool _linkSettling = false;
  String? _recoveryToken;
  DateTime? _recoveryTokenExpires;
  Timer? _recoveryWindowTimer;
  Timer? _recoveryRoundTimer;

  // When the token the engine holds stops working, and the funded_until a
  // renewal was already started for (one renewal per change of it).
  DateTime? _tokenExpiresAt;
  DateTime? _fundedRenewalFor;
  bool _serverCheck = false;
  bool _serverCheckPending = false;

  // Our own link and the peer's presence are tracked apart; `reconnecting`
  // is their union.
  bool _ownReconnecting = false;
  bool _peerReconnecting = false;
  // The server cannot be reached: heartbeats keep failing on the network.
  bool _serverUnreachable = false;
  int _heartbeatMisses = 0;
  int? _droppedPeerUid;

  // Running for 1 s after an exhaustion heartbeat so they cannot come in a
  // burst.
  Timer? _exhaustionCooldown;

  // Fires at the exact end of the paid time of a low-balance call.
  Timer? _exhaustionTimer;

  // A wallet-return refresh waiting for the cooldown to end.
  Timer? _refreshTimer;

  /// The media engine of the running call, for its video views.
  RtcEngineGateway? get engine => _engine;

  bool get _active =>
      _phase == _Phase.starting ||
      _phase == _Phase.ringing ||
      _phase == _Phase.ongoing ||
      _phase == _Phase.ending;

  void _dispatch(ActiveCallEvent event) {
    if (!isClosed) add(event);
  }

  // ---- Start ----

  void _onStarted(ActiveCallStarted event, Emitter<ActiveCallState> emit) {
    _serverChanges ??= _watchChanges().listen(
      (_) => _dispatch(const ActiveCallServerChanged()),
    );
    _controlActions ??= _systemControls.actions.listen(
      _onSystemAction,
      onError: (Object error) =>
          debugPrint('Call control actions failed: $error'),
    );
    _pipChanges ??= _pictureInPicture.changes.listen(
      _onPipChange,
      onError: (Object error) => debugPrint('Call PiP changes failed: $error'),
    );
  }

  /// The floating window was dismissed (or the app went to the background
  /// without one): nobody sees the self-view any more, and before Android 12
  /// there is no camera indicator, so a video call stops sending the camera.
  /// Only the member turns it back on (screen, PiP or notification button).
  void _onPipChange(CallPipChange change) {
    if (!change.dismissed || !_active || _ending) return;
    if (_video && !_cameraOff) _dispatch(const ActiveCallCameraToggled());
  }

  /// A notification or Picture-in-Picture action goes through the same
  /// handlers as the on-screen buttons. Mute and camera are set-actions, so
  /// one that matches the current state is ignored.
  void _onSystemAction(CallControlAction action) {
    switch (action) {
      case CallControlAction.hangUp:
        _dispatch(const ActiveCallHangUpRequested());
      case CallControlAction.mute:
        if (!_muted) _dispatch(const ActiveCallMuteToggled());
      case CallControlAction.unmute:
        if (_muted) _dispatch(const ActiveCallMuteToggled());
      case CallControlAction.cameraOff:
        if (_video && !_cameraOff) _dispatch(const ActiveCallCameraToggled());
      case CallControlAction.cameraOn:
        if (_video && _cameraOff) _dispatch(const ActiveCallCameraToggled());
    }
  }

  @override
  void onChange(Change<ActiveCallState> change) {
    super.onChange(change);
    _syncSystemControls(change.nextState);
  }

  /// Tells the system side what the call looks like, only when that differs
  /// from what it last got (never per clock tick).
  void _syncSystemControls(ActiveCallState next) {
    final phase = switch (next) {
      ActiveCallRinging() => OngoingCallPhase.ringing,
      ActiveCallOngoing() => OngoingCallPhase.ongoing,
      ActiveCallEnding() => OngoingCallPhase.ending,
      _ => OngoingCallPhase.none,
    };
    final OngoingCallSnapshot snapshot;
    if (next is ActiveCallLive && phase != OngoingCallPhase.none) {
      if (next is ActiveCallOngoing) {
        // Anchored calls set it in `_syncCallClock`.
        if (!_anchored) {
          _ongoingSince ??= clock().subtract(
            Duration(seconds: next.elapsedSeconds),
          );
        }
      }
      snapshot = OngoingCallSnapshot(
        phase: phase,
        video: next.call?.isVideo ?? _video,
        muted: next.muted,
        cameraOff: next.cameraOff,
        peerName: next.call?.peer.name ?? '',
        ongoingSince: _ongoingSince,
      );
    } else {
      snapshot = OngoingCallSnapshot.none;
    }
    _pushSystemSnapshot(snapshot);
  }

  void _pushSystemSnapshot(OngoingCallSnapshot snapshot) {
    if (snapshot == _systemSnapshot) return;
    _systemSnapshot = snapshot;
    unawaited(
      Future<void>.sync(() => _systemControls.update(snapshot)).catchError((
        Object error,
      ) {
        debugPrint('Call system controls failed to update: $error');
      }),
    );
  }

  Future<void> _onOutgoingRequested(
    OutgoingCallRequested event,
    Emitter<ActiveCallState> emit,
  ) async {
    // The start flow tells the member they are already on a call.
    if (_active || _busy) return;
    _busy = true;
    final request = event.request;
    _pending = request;
    emit(ActiveCallPreparing(request));
    CallConfig config;
    try {
      config = await _getConfig();
    } on Object {
      config = const CallConfig(enabled: false);
    }
    if (isClosed || !identical(_pending, request)) return;
    if (!config.enabled) {
      _abandon(request);
      emit(
        ActiveCallStartFailed(
          reason: CallStartFailureReason.unavailable,
          video: request.isVideo,
        ),
      );
      return;
    }
    final rate = request.rate;
    final balance = request.balance;
    if (!request.free && rate != null && balance != null && balance < rate) {
      _abandon(request);
      emit(
        ActiveCallStartFailed(
          reason: CallStartFailureReason.insufficientCoins,
          video: request.isVideo,
          requiredCoins: rate,
          balance: balance,
        ),
      );
      return;
    }
    _configAppId = config.appId;
    if (request.preconfirmed) {
      // The member already confirmed (Random Call countdown): place the call
      // now. The balance check above still ran.
      _pending = null;
      try {
        await _placeOutgoing(request, emit);
      } finally {
        _busy = false;
      }
      return;
    }
    emit(ActiveCallAwaitingConfirmation(request));
  }

  void _abandon(StartCallRequest request) {
    if (identical(_pending, request)) _pending = null;
    _busy = false;
  }

  void _onOutgoingDismissed(
    OutgoingCallDismissed event,
    Emitter<ActiveCallState> emit,
  ) {
    final request = _pending;
    if (request == null || state is! ActiveCallAwaitingConfirmation) return;
    _abandon(request);
    emit(const ActiveCallIdle());
  }

  Future<void> _onOutgoingConfirmed(
    OutgoingCallConfirmed event,
    Emitter<ActiveCallState> emit,
  ) async {
    final request = _pending;
    if (request == null || state is! ActiveCallAwaitingConfirmation) return;
    _pending = null;
    try {
      await _placeOutgoing(request, emit);
    } finally {
      _busy = false;
    }
  }

  Future<void> _placeOutgoing(
    StartCallRequest request,
    Emitter<ActiveCallState> emit,
  ) async {
    final video = request.isVideo;
    if (!await _permissionsGranted(video, emit)) return;
    _resetCall(video: video);
    _phase = _Phase.starting;
    emit(_starting());
    final CallSession session;
    try {
      session = await _startCall(type: request.type, target: request.target);
    } on Failure catch (failure) {
      if (_phase == _Phase.starting) _phase = _Phase.idle;
      emit(
        _startFailed(
          failure,
          video: video,
          fallbackCoins: request.rate,
          fallbackBalance: request.balance,
        ),
      );
      return;
    }
    if (isClosed) return;
    if (_phase != _Phase.starting) {
      // Hung up while the call was being created: withdraw it.
      await _withdraw(session.call.id);
      return;
    }
    _reportBalance(session.call.billing?.balance);
    _call = session.call;
    _balance = session.call.billing?.balance;
    _phase = _Phase.ringing;
    emit(_live());
    _startRingback();
    // The service starts while the app is still in front: Android refuses
    // (12+) or mutes the microphone (14+) for one started from the
    // background, and a paid call only joins after the answer.
    await _startBackground(video: video);
    if (_ending || !_active) {
      // Hung up while the service was starting: its stop may have come first.
      await _stopBackgroundNow();
      return;
    }
    // Answered while the service was starting: the call goes on.
    if (_phase != _Phase.ringing) return;
    // The caller sees their own camera while it rings (free and paid): a
    // local preview needs only the public app id. Nothing is sent before the
    // channel is joined.
    if (video) await _startRingingPreview(emit);
    if (_ending || !_active || _phase != _Phase.ringing) return;
    // A paid call gets no media credentials while it rings (nothing can be
    // seen or heard before the callee accepts and the first minute is paid):
    // the channel is joined once the call is answered (_joinAfterAnswer).
    if (session.rtc.isUsable) {
      _rtc = session.rtc;
      _tokenExpiresAt = session.rtc.expiresAt;
      await _joinChannel(session, emit);
    }
    if (_phase == _Phase.ringing) _startRingPolling();
  }

  Future<void> _onAcceptRequested(
    IncomingCallAcceptRequested event,
    Emitter<ActiveCallState> emit,
  ) async {
    if (_active || _busy) return;
    _busy = true;
    final incoming = event.call;
    final video = incoming.isVideo;
    try {
      if (!await _permissionsGranted(
        video,
        emit,
        incomingCallId: incoming.id,
      )) {
        return;
      }
      _resetCall(video: video);
      _phase = _Phase.starting;
      emit(_starting());
      final CallSession session;
      try {
        session = await _acceptWithRetry(incoming.id);
      } on Failure catch (failure) {
        if (_phase == _Phase.starting) _phase = _Phase.idle;
        emit(_startFailed(failure, video: video, incomingCallId: incoming.id));
        return;
      }
      if (isClosed) return;
      if (_phase != _Phase.starting) {
        // Hung up while the call was being accepted: end it.
        await _withdraw(session.call.id);
        return;
      }
      _elapsed = session.call.durationSeconds;
      _syncCallClock(session.call);
      _trackGifts(null, session.call);
      _call = session.call;
      _rtc = session.rtc;
      _tokenExpiresAt = session.rtc.expiresAt;
      _balance = session.call.billing?.balance;
      _phase = _Phase.ongoing;
      emit(_live());
      await _joinChannel(session, emit);
      if (_phase == _Phase.ongoing) _startOngoingTimers();
    } finally {
      _busy = false;
    }
  }

  /// Accepts the call, trying once more after a network or server failure:
  /// the server may have committed the accept before its reply was lost, and
  /// a repeat accept by the same callee returns the ongoing call again.
  Future<CallSession> _acceptWithRetry(int callId) async {
    try {
      return await _acceptCall(callId);
    } on Failure catch (failure) {
      final retryable =
          failure.isConnectionFailure || failure.kind == FailureKind.server;
      if (!retryable) rethrow;
      await Future<void>.delayed(_acceptRetryDelay);
      if (isClosed) rethrow;
      return _acceptCall(callId);
    }
  }

  Future<bool> _permissionsGranted(
    bool video,
    Emitter<ActiveCallState> emit, {
    int? incomingCallId,
  }) async {
    final result = await _requestPermissions(video: video);
    if (result == CallPermissionResult.granted) return true;
    if (isClosed) return false;
    _phase = _Phase.idle;
    emit(
      ActiveCallStartFailed(
        reason: result == CallPermissionResult.permanentlyDenied
            ? CallStartFailureReason.permissionBlocked
            : CallStartFailureReason.permissionDenied,
        video: video,
        incomingCallId: incomingCallId,
      ),
    );
    return false;
  }

  ActiveCallStartFailed _startFailed(
    Failure failure, {
    required bool video,
    int? fallbackCoins,
    int? fallbackBalance,
    int? incomingCallId,
  }) {
    if (failure.statusCode == 422 && failure.requiredCoins != null) {
      return ActiveCallStartFailed(
        reason: CallStartFailureReason.insufficientCoins,
        video: video,
        failure: failure,
        requiredCoins: failure.requiredCoins ?? fallbackCoins,
        balance: failure.balance ?? fallbackBalance,
        incomingCallId: incomingCallId,
      );
    }
    return ActiveCallStartFailed(
      reason: switch (failure.statusCode) {
        503 => CallStartFailureReason.unavailable,
        409 => CallStartFailureReason.busy,
        403 => CallStartFailureReason.rejected,
        _ => CallStartFailureReason.other,
      },
      video: video,
      failure: failure,
      incomingCallId: incomingCallId,
    );
  }

  /// Shows the caller's own camera while an outgoing video call rings. Needs
  /// only the public app id; no token, no channel, nothing is sent. Without an
  /// app id (or when the engine refuses) the call goes on without a preview.
  Future<void> _startRingingPreview(Emitter<ActiveCallState> emit) async {
    final appId = _configAppId;
    if (appId == null || appId.isEmpty || _engine != null) return;
    final engine = _engineFactory();
    _engine = engine;
    _previewAppId = appId;
    _engineEvents = engine.events.listen(
      (event) => _dispatch(ActiveCallRtcEventReceived(event)),
    );
    final task = _runPreview(engine, appId);
    _previewTask = task;
    final started = await task;
    if (!started || isClosed || !identical(_engine, engine)) return;
    _engineRevision++;
    _emitCurrent(emit);
  }

  Future<bool> _runPreview(RtcEngineGateway engine, String appId) async {
    try {
      await engine.startPreview(appId: appId, cameraOff: _cameraOff);
      return true;
    } on Object catch (error) {
      debugPrint('Starting the camera preview failed: $error');
      if (identical(_engine, engine)) _dropPreviewEngine();
      return false;
    }
  }

  /// Frees an engine that only ran the preview (never joined).
  void _dropPreviewEngine() {
    unawaited(_engineEvents?.cancel());
    _engineEvents = null;
    final engine = _engine;
    _engine = null;
    _previewAppId = null;
    if (engine == null) return;
    unawaited(
      engine.release().timeout(_engineTeardownTimeout).catchError((
        Object error,
      ) {
        debugPrint('Releasing the preview engine failed: $error');
      }),
    );
  }

  Future<void> _joinChannel(
    CallSession session,
    Emitter<ActiveCallState> emit,
  ) async {
    // The preview of the ringing call has to be settled before its engine is
    // reused.
    if (_previewTask != null) {
      await _previewTask;
      // Hung up while the preview was starting: the teardown already ran.
      if (isClosed || _ending || !_active) return;
    }
    if (_engine != null && _previewAppId != session.rtc.appId) {
      _dropPreviewEngine();
    }
    var engine = _engine;
    if (engine == null) {
      engine = _engineFactory();
      _engine = engine;
      _engineEvents = engine.events.listen(
        (event) => _dispatch(ActiveCallRtcEventReceived(event)),
      );
    }
    // Already running when the call rang (outgoing).
    if (!_backgroundRunning) {
      await _startBackground(video: session.call.isVideo);
    }
    if (!identical(_engine, engine) || _ending || !_active) {
      // Hung up while the foreground service was starting: the teardown
      // already ran and its stop may have come before the start finished.
      await _stopBackgroundNow();
      return;
    }
    try {
      await engine.join(
        appId: session.rtc.appId,
        token: session.rtc.token,
        channel: session.rtc.channel,
        uid: session.rtc.uid,
        video: session.call.isVideo,
        muted: _muted,
        cameraOff: _cameraOff,
        speakerOn: _speakerOn,
      );
    } catch (error) {
      debugPrint('Agora join failed: $error');
      // A hang-up released the engine under the join: that is not a failure.
      if (!identical(_engine, engine) ||
          _ending ||
          !_active ||
          _phase == _Phase.ended) {
        return;
      }
      await _finish(
        emit,
        reason: CallEndReason.connectFailed,
        notifyServer: true,
      );
    }
  }

  // ---- Ringing ----

  void _startRingPolling() {
    _ringTimer?.cancel();
    _ringTimer = Timer.periodic(
      _timings.ringPoll,
      (_) => _dispatch(const ActiveCallRingPollDue()),
    );
  }

  Future<void> _onRingPollDue(
    ActiveCallRingPollDue event,
    Emitter<ActiveCallState> emit,
  ) => _pollRinging(emit);

  Future<void> _pollRinging(Emitter<ActiveCallState> emit) async {
    final call = _call;
    if (call == null || _phase != _Phase.ringing || _ending) return;
    try {
      final latest = await _getCall(call.id);
      _serverAnswered(emit);
      if (isClosed || _phase != _Phase.ringing || _call?.id != call.id) {
        return;
      }
      await _applyServerCall(latest, emit);
    } on Failure catch (failure) {
      if (failure.kind == FailureKind.unauthenticated) {
        await _finish(
          emit,
          reason: CallEndReason.sessionExpired,
          notifyServer: false,
        );
      }
    }
  }

  /// Shared by ring polling and heartbeats.
  Future<void> _applyServerCall(
    CallRecord latest,
    Emitter<ActiveCallState> emit, {
    bool giftQuiet = false,
    CallGiftNotice? doneNotice,
  }) async {
    if (latest.status.isTerminal) {
      // The ended screen shows the server's last word (answered or not).
      _call = latest;
      await _finish(emit, reason: _endReason(latest), notifyServer: false);
      return;
    }
    final billing = latest.billing;
    _reportBalance(billing?.balance);
    final wasRinging = _phase == _Phase.ringing;
    final ongoing = latest.status == CallStatus.ongoing;
    _trackGifts(_call, latest, quiet: giftQuiet);
    // The action's own confirmation wins the single notice slot; a gift
    // received in the same update is still counted in the call summary.
    if (doneNotice != null) _setNotice(doneNotice, 0);
    _call = latest;
    if (ongoing) {
      _phase = _Phase.ongoing;
      _stopRingback();
      if (wasRinging) _elapsed = latest.durationSeconds;
      _syncCallClock(latest);
    }
    if (billing != null) _balance = billing.balance;
    _lowBalance = billing?.lowBalance ?? false;
    _secondsRemaining = billing?.secondsRemaining;
    _talk = ongoing && !latest.isIncoming && latest.isBillable
        ? billing?.talkSecondsRemaining
        : null;
    _updateWarning();
    emit(_live());
    if (wasRinging && ongoing) {
      _ringTimer?.cancel();
      _startOngoingTimers();
    }
    _armExhaustionTimer(latest);
    _renewTokenIfNeeded(latest);
    if (wasRinging && ongoing && _rtc == null) {
      await _joinAfterAnswer(latest, emit);
    }
  }

  /// Joins the channel of a paid call that was answered while this caller
  /// had no credentials yet (see [_placeOutgoing]). A failed fetch is tried
  /// once more; after that the call cannot connect and is ended.
  Future<void> _joinAfterAnswer(
    CallRecord answered,
    Emitter<ActiveCallState> emit,
  ) async {
    bool stillCurrent() =>
        !isClosed &&
        !_ending &&
        _rtc == null &&
        _phase == _Phase.ongoing &&
        _call?.id == answered.id;
    RtcCredentials? rtc;
    for (var attempt = 0; attempt < 2 && rtc == null; attempt++) {
      if (attempt > 0) await Future<void>.delayed(_joinRetryDelay);
      if (!stillCurrent()) return;
      try {
        final fetched = await _renewCallToken(answered.id);
        if (fetched.isUsable) rtc = fetched;
      } on Object catch (error) {
        debugPrint('Fetching the call credentials failed: $error');
      }
    }
    if (!stillCurrent()) return;
    if (rtc == null) {
      // The server decides when it already ended the call (coins, hang-up).
      await _concludeFromServer(
        emit,
        fallback: CallEndReason.connectFailed,
        fallbackServerReason: 'hangup',
      );
      return;
    }
    _rtc = rtc;
    _tokenExpiresAt = rtc.expiresAt;
    await _joinChannel(CallSession(call: _call ?? answered, rtc: rtc), emit);
  }

  /// Pause before the second credentials fetch after an answer.
  static const _joinRetryDelay = Duration(seconds: 1);
  static const _acceptRetryDelay = Duration(milliseconds: 500);

  /// Renews the RTC token when it would end before the paid time does. The
  /// server funds the next minute shortly before the current one ends (and
  /// after a top-up or a lifted pause) and caps each token at `funded_until`,
  /// so a token made earlier can run out while the caller still has coins.
  /// The callee has no billing block: she renews when her token is close to
  /// its end. Runs on every server update (heartbeats included).
  void _renewTokenIfNeeded(CallRecord latest) {
    final expires = _tokenExpiresAt;
    if (latest.status != CallStatus.ongoing ||
        _ending ||
        _rtc == null ||
        _renewActive ||
        expires == null) {
      return;
    }
    final funded = latest.billing?.fundedUntil;
    final bool due;
    if (!latest.isIncoming && latest.isBillable && funded != null) {
      due =
          funded != _fundedRenewalFor &&
          funded.difference(expires) > _fundedSlack;
      if (due) _fundedRenewalFor = funded;
    } else {
      due = expires.difference(clock()) < _expiryLead;
    }
    if (due) _dispatch(const ActiveCallTokenRenewalDue(0));
  }

  /// Schedules the server check for the exact moment the paid time of a call
  /// whose balance cannot pay the next minute runs out (the server rounds
  /// `seconds_remaining` up, so this is never early); the per-second tick is
  /// the fallback.
  void _armExhaustionTimer(CallRecord latest) {
    _exhaustionTimer?.cancel();
    _exhaustionTimer = null;
    final billing = latest.billing;
    final seconds =
        _talk ??
        (billing?.lowBalance ?? false ? billing?.secondsRemaining : null);
    if (latest.status != CallStatus.ongoing ||
        latest.isIncoming ||
        !latest.isBillable ||
        billing == null ||
        seconds == null) {
      return;
    }
    final callId = latest.id;
    _exhaustionTimer = Timer(
      seconds > 0 ? Duration(seconds: seconds) : _exhaustionGap,
      () => _dispatch(ActiveCallExhaustionDue(callId)),
    );
  }

  void _onExhaustionDue(
    ActiveCallExhaustionDue event,
    Emitter<ActiveCallState> emit,
  ) {
    if (_call?.id == event.callId) _checkExhausted();
  }

  // ---- Running ----

  void _startOngoingTimers() {
    _heartbeatTimer?.cancel();
    _tickTimer?.cancel();
    if (_anchored) {
      _phaseTicks();
    } else {
      _tickTimer = Timer.periodic(
        _timings.tick,
        (_) => _dispatch(const ActiveCallTicked()),
      );
    }
    unawaited(_scheduleHeartbeat());
  }

  bool get _anchored => _anchorMs != null && _clockOffsetMs != null;

  int _sinceAnswerMs() => _mono() + _clockOffsetMs! - _anchorMs!;

  /// Whole seconds since the call was answered, on the server's clock.
  int _anchoredElapsed() {
    final ms = _sinceAnswerMs();
    return ms < 0 ? 0 : ms ~/ 1000;
  }

  /// Takes the answer time and clock offset from [call] so both phones count
  /// the same second. The least delayed sample (largest offset) is the best
  /// estimate, so the offset only grows and the timer never goes backwards.
  /// [call] must be the current call.
  void _syncCallClock(CallRecord call) {
    if (call.status != CallStatus.ongoing) return;
    final preciseAnchor = call.answeredAtMs;
    final serverTimeMs = call.serverTimeMs;
    final int anchor;
    final int serverNowMs;
    if (preciseAnchor != null && serverTimeMs != null) {
      anchor = preciseAnchor;
      serverNowMs = serverTimeMs;
      if (!_preciseClock) {
        // Switch from the whole-second estimate to the precise one, once.
        _preciseClock = true;
        _clockOffsetMs = null;
      }
    } else {
      // An older backend: the answer time in whole seconds plus the server's
      // whole-second duration give the server's time truncated to a second.
      // Truncation and latency both make the sample low, so the largest one
      // over the heartbeats converges on the true offset.
      final answeredAt = call.answeredAt;
      if (_preciseClock || answeredAt == null) return;
      anchor = answeredAt.millisecondsSinceEpoch;
      serverNowMs = anchor + call.durationSeconds * 1000;
    }
    final sample = serverNowMs - _mono();
    final offset = _clockOffsetMs;
    _clockOffsetMs = offset == null || sample > offset ? sample : offset;
    _anchorMs = anchor;
    _elapsed = _anchoredElapsed();
    final since = clock().subtract(Duration(milliseconds: _sinceAnswerMs()));
    final current = _ongoingSince;
    if (current == null ||
        current.difference(since).inMilliseconds.abs() > 500) {
      _ongoingSince = since;
    }
    if (_tickTimer != null && _phase == _Phase.ongoing) _phaseTicks();
  }

  /// Fires ticks just after each anchored second boundary.
  void _phaseTicks() {
    _tickTimer?.cancel();
    final intoSecond = _sinceAnswerMs() % 1000;
    _tickTimer = Timer(Duration(milliseconds: 1030 - intoSecond), () {
      _dispatch(const ActiveCallTicked());
      _tickTimer = Timer.periodic(
        const Duration(seconds: 1),
        (_) => _dispatch(const ActiveCallTicked()),
      );
    });
  }

  Future<void> _scheduleHeartbeat() async {
    var seconds = 15;
    try {
      seconds = (await _getConfig()).heartbeatIntervalSeconds;
    } on Object {
      // Fall back to the documented default cadence.
    }
    if (isClosed || _phase != _Phase.ongoing) return;
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(
      Duration(seconds: seconds < 1 ? 15 : seconds),
      (_) => _dispatch(const ActiveCallHeartbeatDue()),
    );
  }

  void _onTicked(ActiveCallTicked event, Emitter<ActiveCallState> emit) {
    if (_phase != _Phase.ongoing) return;
    final remaining = _secondsRemaining;
    final next = remaining == null ? null : (remaining > 0 ? remaining - 1 : 0);
    _elapsed = _anchored ? _anchoredElapsed() : _elapsed + 1;
    _secondsRemaining = next;
    final talk = _talk;
    if (talk != null) _talk = talk > 0 ? talk - 1 : 0;
    _updateWarning();
    emit(_live());
    // `next == 0` with a low balance also counts when the server reported
    // talk time: coins spent elsewhere mid-call make that figure stale.
    if (_talk == 0 || (next == 0 && _lowBalance)) _checkExhausted();
  }

  /// Moves the warning stage with the remaining talk time. A more severe
  /// stage raises the alert counter once; a milder one (after a top-up) only
  /// lowers the remembered stage so dropping again alerts again.
  void _updateWarning() {
    final talk = _talk;
    final stage = talk == null
        ? CallTimeWarning.none
        : talk <= 30
        ? CallTimeWarning.thirtySeconds
        : talk <= 60
        ? CallTimeWarning.oneMinute
        : talk <= 120
        ? CallTimeWarning.twoMinutes
        : CallTimeWarning.none;
    _warning = stage;
    if (stage.index > _alertedStage.index) {
      _alertedStage = stage;
      _alertSeq++;
    } else if (stage.index < _alertedStage.index &&
        talk != null &&
        talk > _stageLimit(_alertedStage) + _warningHysteresis) {
      // Only a clear rise (a top-up) re-arms; heartbeat jitter of a second
      // or two around a threshold must not alert twice.
      _alertedStage = stage;
    }
  }

  /// Largest talk time (seconds) that still belongs to [stage].
  static int _stageLimit(CallTimeWarning stage) => switch (stage) {
    CallTimeWarning.thirtySeconds => 30,
    CallTimeWarning.oneMinute => 60,
    CallTimeWarning.twoMinutes => 120,
    CallTimeWarning.none => 0,
  };

  /// How far above a stage limit the talk time must rise to re-arm it.
  static const _warningHysteresis = 5;

  void _onBalanceRefreshRequested(
    ActiveCallBalanceRefreshRequested event,
    Emitter<ActiveCallState> emit,
  ) {
    final call = _call;
    if (_phase != _Phase.ongoing ||
        _ending ||
        call == null ||
        !call.isBillable ||
        call.isIncoming) {
      return;
    }
    if (_exhaustionCooldown?.isActive ?? false) {
      // Too soon after the last beat: ask again once the cooldown is over so
      // the return from the wallet is never left with a stale countdown.
      _refreshTimer ??= Timer(_exhaustionGap, () {
        _refreshTimer = null;
        _dispatch(const ActiveCallBalanceRefreshRequested());
      });
      return;
    }
    _exhaustionCooldown = Timer(_exhaustionGap, () {});
    _dispatch(const ActiveCallHeartbeatDue());
  }

  /// The paid horizon ran out while the balance is low: nothing more is
  /// funded, so ask the server now (at most once a second) instead of
  /// waiting for the next periodic heartbeat; it ends the call at once.
  /// `secondsRemaining` also reaches 0 at every minute boundary of a
  /// well-funded call, hence the low-balance condition. When the server
  /// reports the whole talk time, only that reaching 0 counts.
  void _checkExhausted() {
    final call = _call;
    if (_phase != _Phase.ongoing ||
        !(_talk == 0 ||
            (_lowBalance && (_talk == null || _secondsRemaining == 0))) ||
        (_exhaustionCooldown?.isActive ?? false) ||
        call == null ||
        !call.isBillable ||
        call.isIncoming) {
      return;
    }
    _exhaustionCooldown = Timer(_exhaustionGap, () {});
    _dispatch(const ActiveCallHeartbeatDue());
  }

  Future<void> _onHeartbeatDue(
    ActiveCallHeartbeatDue event,
    Emitter<ActiveCallState> emit,
  ) async {
    final call = _call;
    if (call == null || _phase != _Phase.ongoing || _ending) return;
    try {
      final latest = await _sendHeartbeat(call.id);
      _serverAnswered(emit);
      if (isClosed || _phase != _Phase.ongoing || _call?.id != call.id) {
        return;
      }
      await _applyServerCall(latest, emit);
    } on Failure catch (failure) {
      if (failure.kind == FailureKind.unauthenticated) {
        await _finish(
          emit,
          reason: CallEndReason.sessionExpired,
          notifyServer: false,
        );
      }
      debugPrint('Call heartbeat failed: ${failure.kind}');
      // Other failures: the next heartbeat retries; the server ends the call
      // itself if heartbeats stay missing. Two network failures in a row show
      // Reconnecting; the call is never ended here, the server decides.
      if (failure.kind == FailureKind.network ||
          failure.kind == FailureKind.timeout) {
        if (++_heartbeatMisses >= 2 && !_serverUnreachable && !isClosed) {
          _serverUnreachable = true;
          _syncReconnecting(emit);
        }
      } else {
        // The server answered (4xx/409/5xx): it is reachable.
        _serverAnswered(emit);
      }
    }
  }

  /// Any successful server answer: the server is reachable again.
  void _serverAnswered(Emitter<ActiveCallState> emit) {
    _heartbeatMisses = 0;
    if (!_serverUnreachable || isClosed) return;
    _serverUnreachable = false;
    _syncReconnecting(emit);
  }

  Future<void> _onServerChanged(
    ActiveCallServerChanged event,
    Emitter<ActiveCallState> emit,
  ) async {
    final call = _call;
    if (call == null || _ending) return;
    if (_phase == _Phase.ringing) {
      await _pollRinging(emit);
      return;
    }
    if (_phase != _Phase.ongoing) return;
    if (_serverCheck) {
      // A change arrived while a fetch is running: fetch once more after it.
      _serverCheckPending = true;
      return;
    }
    // An end, and gift and billing changes, come from here.
    _serverCheck = true;
    try {
      do {
        _serverCheckPending = false;
        final latest = await _getCall(call.id);
        _serverAnswered(emit);
        if (isClosed || _phase != _Phase.ongoing || _call?.id != call.id) {
          return;
        }
        await _applyServerCall(latest, emit);
      } while (_serverCheckPending && _phase == _Phase.ongoing && !isClosed);
    } on Failure {
      // Heartbeats keep checking.
    } finally {
      _serverCheck = false;
      _serverCheckPending = false;
    }
  }

  // ---- Gifts ----

  CallGiftPanel _panel(CallRecord? call) {
    final request = call?.giftRequest;
    return CallGiftPanel(
      request: request != null && request.id == _hiddenRequestId
          ? null
          : request,
      options: call?.giftOptions,
      summary: call?.gifts,
      busy: _giftBusy,
      failureMessage: _giftFailureMessage,
      failureKind: _giftFailureKind,
      failureSeq: _giftFailureSeq,
      notice: _giftNotice,
      noticeCoins: _giftNoticeCoins,
      noticeGift: _giftNoticeGift,
      noticeSeq: _giftNoticeSeq,
      catalog: _giftCatalog,
      catalogStatus: _giftCatalogStatus,
    );
  }

  void _resetGifts() {
    _giftBusy = CallGiftBusy.none;
    _giftFailureMessage = null;
    _giftFailureKind = null;
    _giftFailureSeq = 0;
    _giftNotice = CallGiftNotice.none;
    _giftNoticeCoins = 0;
    _giftNoticeGift = null;
    _giftNoticeSeq = 0;
    _giftCatalog = const [];
    _giftCatalogStatus = CallGiftCatalogStatus.idle;
    _armedRequestId = null;
    _requestEndsAt = 0;
    _cooldownTimer?.cancel();
    _cooldownTimer = null;
    _hiddenRequestId = null;
    _announcedRequestId = null;
    _giftExpiryTimer?.cancel();
    _giftExpiryTimer = null;
    _giftKey = null;
    _giftKeyFor = null;
    _giftKeyCoins = 0;
    _giftKeyBaseSent = 0;
    _giftKeyUntil = 0;
  }

  void _setNotice(CallGiftNotice notice, int coins, [CallGiftInfo? gift]) {
    _giftNotice = notice;
    _giftNoticeCoins = coins;
    _giftNoticeGift = gift;
    _giftNoticeSeq++;
  }

  /// The gift [latest] reports as newest, when it is not the one [before]
  /// already showed.
  static CallGiftInfo? _newGift(CallRecord? before, CallRecord latest) {
    final newest = latest.gifts?.latest;
    if (newest == null || newest.id == before?.gifts?.latest?.id) return null;
    return newest.gift;
  }

  /// The call, when this member can take a gift action on it now.
  CallRecord? _giftCall({required bool caller}) {
    final call = _call;
    if (call == null ||
        _giftBusy != CallGiftBusy.none ||
        _phase != _Phase.ongoing ||
        _ending ||
        call.status != CallStatus.ongoing ||
        call.isIncoming == caller) {
      return null;
    }
    return call;
  }

  /// Compares gift data before and after a server update, raises the
  /// notices and arms the expiry timer for a new request. [quiet] mutes the
  /// "request gone" notice (the member withdrew or declined it).
  void _trackGifts(
    CallRecord? before,
    CallRecord latest, {
    bool quiet = false,
  }) {
    // Her own cancel is never reported back to her, even when a refresh
    // lands before the cancel's answer.
    quiet = quiet || _giftBusy == CallGiftBusy.cancelling;
    final previous = before?.giftRequest;
    final next = latest.giftRequest;
    final received =
        (latest.gifts?.coinsReceived ?? 0) -
        (before?.gifts?.coinsReceived ?? 0);
    if (before != null && received > 0) {
      _setNotice(CallGiftNotice.received, received, _newGift(before, latest));
    }
    if (next != null &&
        !next.mine &&
        next.id != previous?.id &&
        next.id != _announcedRequestId) {
      _announcedRequestId = next.id;
      _setNotice(CallGiftNotice.incomingRequest, next.coins, next.gift);
    }
    if (before != null &&
        !quiet &&
        previous != null &&
        previous.mine &&
        next?.id != previous.id &&
        received <= 0 &&
        previous.id != _hiddenRequestId) {
      // Gone at (or just before) the time it was due to end: expired.
      final ranOut = _elapsed >= _requestEndsAt - 1;
      _setNotice(
        ranOut ? CallGiftNotice.expired : CallGiftNotice.declined,
        previous.coins,
      );
    }
    if (next == null) {
      _giftExpiryTimer?.cancel();
      _giftExpiryTimer = null;
      _armedRequestId = null;
      _hiddenRequestId = null;
    } else if (next.id != _armedRequestId) {
      _armedRequestId = next.id;
      final seconds = next.expiresInSeconds ?? _giftRequestSeconds;
      _requestEndsAt = _elapsed + (seconds < 0 ? 0 : seconds);
      _hiddenRequestId = null;
      _giftExpiryTimer?.cancel();
      final callId = latest.id;
      final requestId = next.id;
      _giftExpiryTimer = Timer(
        Duration(seconds: seconds < 0 ? 0 : seconds),
        () {
          if (_call?.id == callId) {
            _dispatch(ActiveCallGiftRequestExpiryDue(requestId));
          }
        },
      );
    }
    // A retained key is dropped once the gift it guarded shows up as sent.
    if (_giftKey != null &&
        _giftBusy == CallGiftBusy.none &&
        _giftKeyCoins > 0 &&
        (latest.gifts?.coinsSent ?? 0) - _giftKeyBaseSent >= _giftKeyCoins) {
      // The attempt that looked failed did land. Say so (the open sheet
      // closes on this notice), or he would send it again.
      _setNotice(CallGiftNotice.sent, _giftKeyCoins, _newGift(before, latest));
      _giftKey = null;
      _giftKeyFor = null;
    }
    _armCooldown(latest);
    // Gifts are on for this call: the picker needs the catalog.
    if (_giftCatalogStatus == CallGiftCatalogStatus.idle &&
        latest.giftOptions != null &&
        latest.status == CallStatus.ongoing) {
      _dispatch(const ActiveCallGiftCatalogRequested());
    }
  }

  Future<void> _onGiftCatalog(
    ActiveCallGiftCatalogRequested event,
    Emitter<ActiveCallState> emit,
  ) async {
    final call = _call;
    if (call == null ||
        _giftCatalogStatus == CallGiftCatalogStatus.loading ||
        _phase != _Phase.ongoing ||
        _ending) {
      return;
    }
    _giftCatalogStatus = CallGiftCatalogStatus.loading;
    emit(_live());
    List<GiftCatalogItem>? items;
    try {
      items = await _getGiftCatalog();
    } on Failure {
      items = null;
    }
    // The call ended (or another began) while the list was on its way.
    if (isClosed || _call?.id != call.id || _phase != _Phase.ongoing) return;
    if (items == null) {
      _giftCatalogStatus = CallGiftCatalogStatus.failed;
    } else {
      _giftCatalog = items;
      _giftCatalogStatus = CallGiftCatalogStatus.loaded;
    }
    emit(_live());
  }

  /// A refused send or request that means the member's list is out of date:
  /// the gift is gone, or its price changed.
  /// The server tags these refusals with a `code`; the status-based guess is
  /// only for a server that sends no code at all.
  static bool _catalogStale(Failure failure) {
    final code = failure.code;
    if (code != null) {
      return code == 'gift_unknown' || code == 'gift_price_changed';
    }
    return (failure.statusCode == 409 && failure.fieldErrors.isEmpty) ||
        (failure.statusCode == 422 &&
            failure.fieldError('gift_id') != null &&
            failure.balance == null);
  }

  /// Refetches the call just after her cooldown ends, so asking is offered
  /// again at once instead of at the next heartbeat.
  void _armCooldown(CallRecord latest) {
    _cooldownTimer?.cancel();
    _cooldownTimer = null;
    final until = latest.giftOptions?.cooldownUntil;
    if (until == null || latest.status != CallStatus.ongoing) return;
    final wait = until.difference(clock());
    if (wait <= Duration.zero) return;
    final callId = latest.id;
    _cooldownTimer = Timer(wait + const Duration(milliseconds: 300), () {
      _cooldownTimer = null;
      if (_call?.id == callId) _dispatch(ActiveCallGiftCooldownDue(callId));
    });
  }

  Future<void> _onGiftCooldownDue(
    ActiveCallGiftCooldownDue event,
    Emitter<ActiveCallState> emit,
  ) async {
    if (_call?.id != event.callId || _phase != _Phase.ongoing || _ending) {
      return;
    }
    await _refetchCall(event.callId, emit);
  }

  /// The server refused a gift because the call already holds the most it
  /// allows; the refetch that follows shows the send button as unavailable.
  static const _giftCallLimitCode = 'gift_call_limit_reached';

  /// Used when the server gave no expiry for a request.
  static const _giftRequestSeconds = 60;

  Future<void> _onGiftExpiry(
    ActiveCallGiftRequestExpiryDue event,
    Emitter<ActiveCallState> emit,
  ) async {
    final call = _call;
    final request = call?.giftRequest;
    if (call == null ||
        request == null ||
        request.id != event.requestId ||
        _hiddenRequestId == request.id ||
        _phase != _Phase.ongoing ||
        _ending) {
      return;
    }
    _hiddenRequestId = request.id;
    if (request.mine) _setNotice(CallGiftNotice.expired, request.coins);
    emit(_live());
    await _refetchCall(call.id, emit);
  }

  /// Fetches the call again so limits, cooldown and totals are current.
  Future<void> _refetchCall(int id, Emitter<ActiveCallState> emit) async {
    try {
      final latest = await _getCall(id);
      _serverAnswered(emit);
      if (isClosed || _phase != _Phase.ongoing || _call?.id != id) return;
      await _applyServerCall(latest, emit);
    } on Failure {
      // The next heartbeat or realtime change refreshes it.
    }
  }

  /// The key for the attempt [kind]: reused only when the previous attempt
  /// for the same thing failed without an answer.
  String _keyFor(String kind, int coins) {
    if (_giftKey == null || _giftKeyFor != kind || _elapsed >= _giftKeyUntil) {
      _giftKey = _newKey();
      _giftKeyFor = kind;
      _giftKeyCoins = coins;
      _giftKeyBaseSent = _call?.gifts?.coinsSent ?? 0;
      _giftKeyUntil = _elapsed + _giftKeySeconds;
    }
    return _giftKey!;
  }

  /// Runs one gift action; [action] returns the updated call. [sentCoins] is
  /// set when the action sends coins (a send or an accept). [quiet] mutes
  /// the "request gone" notice for withdrawing or declining.
  Future<void> _runGift(
    CallRecord call,
    CallGiftBusy busy,
    Emitter<ActiveCallState> emit,
    Future<CallRecord> Function() action, {
    int? sentCoins,
    CallGiftInfo? sentGift,
    CallGiftNotice? doneNotice,
    bool quiet = false,
  }) async {
    _giftBusy = busy;
    emit(_live());
    final CallRecord latest;
    try {
      latest = await action();
    } on Failure catch (failure) {
      if (isClosed) return;
      _giftBusy = CallGiftBusy.none;
      if (failure.isConnectionFailure) {
        // The gift may have landed: retry with the same key, but not forever.
        _giftKeyUntil = _elapsed + _giftKeySeconds;
      } else {
        _giftKey = null;
        _giftKeyFor = null;
      }
      if (failure.kind == FailureKind.unauthenticated) {
        await _finish(
          emit,
          reason: CallEndReason.sessionExpired,
          notifyServer: false,
        );
        return;
      }
      _giftFailureMessage = failure.code == _giftCallLimitCode
          ? (failure.serverMessage ??
                failure.fieldError('gift_id') ??
                appText.callsGiftCallCapReached(
                  call.giftOptions?.callGiftLimit,
                ))
          : failure.serverMessage;
      _giftFailureKind = failure.kind;
      _giftFailureSeq++;
      if (_phase == _Phase.ongoing) emit(_live());
      // The gift was gone or its price moved: show the member the real list.
      if ((busy == CallGiftBusy.sending || busy == CallGiftBusy.requesting) &&
          _catalogStale(failure)) {
        _dispatch(const ActiveCallGiftCatalogRequested());
      }
      if (const {409, 422, 429}.contains(failure.statusCode)) {
        await _refetchCall(call.id, emit);
      }
      return;
    }
    if (isClosed) return;
    _giftBusy = CallGiftBusy.none;
    _giftKey = null;
    _giftKeyFor = null;
    if (_call?.id != call.id || _phase != _Phase.ongoing) return;
    if (sentCoins != null) {
      final delta =
          (latest.gifts?.coinsSent ?? 0) - (_call?.gifts?.coinsSent ?? 0);
      _setNotice(
        CallGiftNotice.sent,
        delta > 0 ? delta : sentCoins,
        _newGift(_call, latest) ?? sentGift,
      );
    }
    await _applyServerCall(
      latest,
      emit,
      giftQuiet: quiet,
      doneNotice: doneNotice,
    );
  }

  Future<void> _onGiftSend(
    CallGiftSendRequested event,
    Emitter<ActiveCallState> emit,
  ) async {
    final call = _giftCall(caller: true);
    if (call == null) return;
    final gift = event.gift;
    final key = _keyFor('send:${gift.id}', gift.coinPrice);
    await _runGift(
      call,
      CallGiftBusy.sending,
      emit,
      () => _sendGift(
        call.id,
        giftId: gift.id,
        expectedCoins: gift.coinPrice,
        idempotencyKey: key,
      ),
      sentCoins: gift.coinPrice,
      sentGift: CallGiftInfo(
        giftId: gift.id,
        name: gift.name,
        coins: gift.coinPrice,
        imageUrl: gift.imageUrl,
      ),
    );
  }

  Future<void> _onGiftAccept(
    CallGiftRequestAccepted event,
    Emitter<ActiveCallState> emit,
  ) async {
    final call = _giftCall(caller: true);
    if (call == null) return;
    final request = call.giftRequest;
    final key = _keyFor('accept:${event.requestId}', request?.coins ?? 0);
    await _runGift(
      call,
      CallGiftBusy.responding,
      emit,
      () => _respondToGiftRequest.accept(
        call.id,
        event.requestId,
        idempotencyKey: key,
      ),
      sentCoins: request?.coins ?? 0,
      sentGift: request?.gift,
    );
  }

  Future<void> _onGiftDecline(
    CallGiftRequestDeclined event,
    Emitter<ActiveCallState> emit,
  ) async {
    final call = _giftCall(caller: true);
    if (call == null) return;
    await _runGift(
      call,
      CallGiftBusy.responding,
      emit,
      () => _respondToGiftRequest.decline(call.id, event.requestId),
      doneNotice: CallGiftNotice.youDeclined,
      quiet: true,
    );
  }

  Future<void> _onGiftSubmit(
    CallGiftRequestSubmitted event,
    Emitter<ActiveCallState> emit,
  ) async {
    final call = _giftCall(caller: false);
    if (call == null) return;
    await _runGift(
      call,
      CallGiftBusy.requesting,
      emit,
      () => _requestGift(call.id, giftId: event.gift.id),
      doneNotice: CallGiftNotice.requested,
    );
  }

  Future<void> _onGiftCancel(
    CallGiftRequestCancelled event,
    Emitter<ActiveCallState> emit,
  ) async {
    final call = _giftCall(caller: false);
    if (call == null) return;
    await _runGift(
      call,
      CallGiftBusy.cancelling,
      emit,
      () => _cancelGiftRequest(call.id, event.requestId),
      doneNotice: CallGiftNotice.cancelled,
      quiet: true,
    );
  }

  // ---- Media engine ----

  Future<void> _onRtcEvent(
    ActiveCallRtcEventReceived event,
    Emitter<ActiveCallState> emit,
  ) async {
    if (_ending || !_active) return;
    switch (event.event) {
      case RtcJoined():
        // Video views become available once joined; rebuild to show them.
        _engineRevision++;
        _emitCurrent(emit);
      case RtcRemoteJoined(:final uid):
        if (uid == _droppedPeerUid) _clearPeerDrop();
        // A free call joins the channel while it rings: the callee is here,
        // so the tone must not overlap their voice until the next poll.
        if (_phase == _Phase.ringing) _stopRingback();
        _remoteUid = uid;
        _remoteCameraOff = false;
        _remoteMuted = false;
        _emitCurrent(emit);
        _syncReconnecting(emit);
      case RtcRemoteVideoChanged(:final uid, :final off):
        if (uid != _remoteUid || off == _remoteCameraOff) return;
        _remoteCameraOff = off;
        _emitCurrent(emit);
      case RtcRemoteAudioChanged(:final uid, :final muted):
        if (uid != _remoteUid || muted == _remoteMuted) return;
        _remoteMuted = muted;
        _emitCurrent(emit);
      case RtcMuteStateChanged(:final muted):
        // The engine could not apply the mute: show what is really sent.
        if (muted == _muted) return;
        _muted = muted;
        _emitCurrent(emit);
      case RtcAudioRouteChanged(:final speaker):
        // A headset (un)plugged or a Bluetooth device connected: show the
        // real output instead of what was last asked for.
        if (speaker == _speakerOn) return;
        _speakerOn = speaker;
        _restartRingback();
        _emitCurrent(emit);
      case RtcRemoteOffline(:final uid, :final dropped):
        _remoteUid = null;
        _remoteCameraOff = false;
        _remoteMuted = false;
        _emitCurrent(emit);
        if (_phase != _Phase.ongoing) return;
        if (dropped) {
          // Connection loss, not a hang-up: give the peer time to come back.
          _startPeerGrace(uid, emit);
        } else {
          // The peer left, or the server ended the call and banned the
          // channel: the server tells which, and decides the reason.
          await _concludeFromServer(
            emit,
            fallback: CallEndReason.peerLeft,
            fallbackServerReason: 'hangup',
          );
        }
      case final RtcLinkChanged change:
        await _onLinkChanged(change, emit);
      case RtcTokenWillExpire() || RtcTokenExpired():
        await _renewToken(emit);
      case RtcFailure(:final code):
        debugPrint('Agora error: $code');
    }
  }

  Future<void> _onLinkChanged(
    RtcLinkChanged event,
    Emitter<ActiveCallState> emit,
  ) async {
    switch (event.state) {
      case RtcLinkState.reconnecting:
        _linkSettling = true;
        _ownReconnecting = true;
        _syncReconnecting(emit);
      case RtcLinkState.connected:
        _linkSettling = false;
        _stopTokenRecovery();
        _ownReconnecting = false;
        _syncReconnecting(emit);
      case RtcLinkState.failed:
        // An expired token (or a failed rejoin during its recovery) is not a
        // reason to hang up: the server still runs the call.
        _linkSettling = false;
        final serverCut =
            event.reason == RtcLinkReason.bannedByServer ||
            event.reason == RtcLinkReason.rejectedByServer;
        if (event.reason == RtcLinkReason.tokenExpired ||
            (_recovering && !serverCut)) {
          _startTokenRecovery(emit, rejoin: true);
        } else {
          await _concludeFromServer(emit);
        }
      case RtcLinkState.disconnected:
        _linkSettling = false;
        switch (event.reason) {
          case RtcLinkReason.tokenExpired:
            _startTokenRecovery(emit, rejoin: false);
          case RtcLinkReason.bannedByServer ||
              RtcLinkReason.invalidToken ||
              RtcLinkReason.rejectedByServer:
            await _concludeFromServer(emit);
          case RtcLinkReason.leftChannel ||
              RtcLinkReason.lost ||
              RtcLinkReason.other:
            break;
        }
      case RtcLinkState.connecting:
        _linkSettling = true;
    }
  }

  void _syncReconnecting(Emitter<ActiveCallState> emit) {
    final value = _ownReconnecting || _peerReconnecting || _serverUnreachable;
    if (value != _reconnecting) {
      _reconnecting = value;
      _emitCurrent(emit);
    }
  }

  void _startPeerGrace(int uid, Emitter<ActiveCallState> emit) {
    _droppedPeerUid = uid;
    _peerReconnecting = true;
    _syncReconnecting(emit);
    _peerGraceTimer ??= Timer(_peerGrace, () {
      _peerGraceTimer = null;
      _dispatch(const ActiveCallPeerGraceExpired());
    });
  }

  /// Agora's own wait for the peer is over. The app never ends the call on
  /// that alone: only the server decides a genuine connection loss (60 s
  /// heartbeat silence or the Agora "left" webhook). A terminal server status
  /// is shown with the server's reason; a call the server still runs (or a
  /// server that cannot be reached) keeps the call screen, the heartbeat and
  /// the realtime/poll flow going, and the check is repeated every grace.
  Future<void> _onPeerGraceExpired(
    ActiveCallPeerGraceExpired event,
    Emitter<ActiveCallState> emit,
  ) async {
    final call = _call;
    if (_ending || _concluding || isClosed || call == null) return;
    if (_droppedPeerUid == null || _phase != _Phase.ongoing) return;
    _concluding = true;
    try {
      CallRecord? latest;
      try {
        latest = await _getCall(call.id);
        _serverAnswered(emit);
      } on Object {
        // Unreachable server: stay in the call, ask again below.
      }
      if (_ending || isClosed || _call?.id != call.id) return;
      if (latest != null && latest.status.isTerminal) {
        _call = latest;
        await _finish(emit, reason: _endReason(latest), notifyServer: false);
        return;
      }
    } finally {
      _concluding = false;
    }
    // Still ongoing on the server and the peer has not come back: keep
    // waiting and ask again later.
    if (!_ending && !isClosed && _droppedPeerUid != null) {
      _peerGraceTimer ??= Timer(_peerGrace, () {
        _peerGraceTimer = null;
        _dispatch(const ActiveCallPeerGraceExpired());
      });
    }
  }

  void _clearPeerDrop() {
    _peerGraceTimer?.cancel();
    _peerGraceTimer = null;
    _droppedPeerUid = null;
    _peerReconnecting = false;
  }

  /// The connection to the other side is gone or the engine was kicked out.
  /// The server decides what that means: when it already ended the call (the
  /// other side hung up, coins ran out, account suspended) its reason is
  /// shown and nothing is sent; otherwise (or when it cannot be asked) the
  /// call is ended here with [fallback], a lost connection by default.
  Future<void> _concludeFromServer(
    Emitter<ActiveCallState> emit, {
    CallEndReason fallback = CallEndReason.connectionLost,
    String fallbackServerReason = 'connection_lost',
  }) async {
    if (_ending || _concluding || isClosed) return;
    _concluding = true;
    try {
      final call = _call;
      CallRecord? latest;
      if (call != null) {
        try {
          latest = await _getCall(call.id);
          _serverAnswered(emit);
        } on Object {
          // Unreachable server: treat the connection as lost below.
        }
      }
      // A local hang-up or another conclusion may have won while waiting.
      if (_ending || isClosed || _call?.id != call?.id) return;
      if (latest != null && latest.status.isTerminal) {
        _call = latest;
        await _finish(emit, reason: _endReason(latest), notifyServer: false);
      } else {
        // The server may settle the call a moment after the check above (for
        // example at the funded horizon, when the media token also expires),
        // so its answer to `end` decides the reason when it already had one.
        await _finish(
          emit,
          reason: fallback,
          notifyServer: true,
          serverReason: fallbackServerReason,
          preferServerReason: true,
        );
      }
    } finally {
      _concluding = false;
    }
  }

  /// The media token expired while the link was down (a short network drop
  /// across the expiry). The server may still run the call, so the link is
  /// recovered with a fresh token instead of hanging up; the server decides
  /// when the call is over. After [_tokenRecoveryWindow] without a link the
  /// server conclusion runs as for any lost connection.
  void _startTokenRecovery(
    Emitter<ActiveCallState> emit, {
    required bool rejoin,
  }) {
    // A server check running elsewhere (peer grace) must not drop this: a
    // failed link reports no further event. Recovery rounds and the window
    // end wait for that check themselves.
    if (_ending || isClosed || _engine == null) return;
    if (rejoin) _recoveryRejoin = true;
    if (_recovering) return;
    _recovering = true;
    _ownReconnecting = true;
    _syncReconnecting(emit);
    _recoveryWindowTimer = Timer(_tokenRecoveryWindow, () {
      _recoveryWindowTimer = null;
      _dispatch(const ActiveCallTokenRecoveryExpired());
    });
    _dispatch(const ActiveCallTokenRecoveryDue());
  }

  void _stopTokenRecovery() {
    _recovering = false;
    _recoveryRejoin = false;
    _recoveryToken = null;
    _recoveryTokenExpires = null;
    _recoveryWindowTimer?.cancel();
    _recoveryWindowTimer = null;
    _recoveryRoundTimer?.cancel();
    _recoveryRoundTimer = null;
  }

  void _scheduleRecoveryRound(Duration after) {
    _recoveryRoundTimer?.cancel();
    _recoveryRoundTimer = Timer(after, () {
      _recoveryRoundTimer = null;
      _dispatch(const ActiveCallTokenRecoveryDue());
    });
  }

  Future<void> _onTokenRecoveryDue(
    ActiveCallTokenRecoveryDue event,
    Emitter<ActiveCallState> emit,
  ) async {
    if (!_recovering || _recoveryBusy) return;
    final call = _call;
    final engine = _engine;
    if (call == null || engine == null || _ending || isClosed) {
      _stopTokenRecovery();
      return;
    }
    bool stillCurrent() =>
        _recovering &&
        !isClosed &&
        !_ending &&
        _engine == engine &&
        _call?.id == call.id;
    _recoveryBusy = true;
    try {
      CallRecord? latest;
      try {
        latest = await _getCall(call.id);
        _serverAnswered(emit);
      } on Object {
        // Unreachable server: the token request below tells more.
      }
      if (!stillCurrent()) return;
      if (latest != null && latest.status.isTerminal) {
        _stopTokenRecovery();
        _call = latest;
        await _finish(emit, reason: _endReason(latest), notifyServer: false);
        return;
      }
      // Joining or reconnecting: never leave the channel under it.
      if (_linkSettling) {
        _scheduleRecoveryRound(_recoveryVerifyWait);
        return;
      }
      final expires = _recoveryTokenExpires;
      final reuse =
          _recoveryToken != null &&
          expires != null &&
          expires.isAfter(clock().add(const Duration(seconds: 10)));
      final String token;
      if (reuse) {
        token = _recoveryToken!;
      } else {
        final RtcCredentials rtc;
        try {
          rtc = await _renewCallToken(call.id);
        } catch (error) {
          if (!stillCurrent()) return;
          final status = error is Failure ? error.statusCode : null;
          if (status == 404 || status == 409 || status == 403) {
            if (_concluding) {
              // Another conclusion is checking the server: look again soon.
              _scheduleRecoveryRound(_recoveryConcludeGap);
            } else {
              _stopTokenRecovery();
              await _concludeFromServer(emit);
            }
          } else {
            _scheduleRecoveryRound(_recoveryRetryGap);
          }
          return;
        }
        if (!stillCurrent()) return;
        token = rtc.token;
        _recoveryToken = rtc.token;
        _recoveryTokenExpires = rtc.expiresAt;
        _tokenExpiresAt = rtc.expiresAt;
      }
      if (!stillCurrent()) return;
      // The engine may have started joining during the requests above.
      if (_linkSettling) {
        _scheduleRecoveryRound(_recoveryVerifyWait);
        return;
      }
      try {
        if (_recoveryRejoin) {
          await engine.rejoin(token);
        } else {
          await engine.renewToken(token);
        }
      } catch (error) {
        debugPrint('Agora token recovery failed: $error');
        if (!stillCurrent()) return;
        _recoveryRejoin = true;
        _scheduleRecoveryRound(_recoveryRetryGap);
        return;
      }
      if (!stillCurrent()) return;
      // Still down after this wait: the next round rejoins.
      _recoveryRejoin = true;
      _scheduleRecoveryRound(_recoveryVerifyWait);
    } finally {
      _recoveryBusy = false;
    }
  }

  Future<void> _onTokenRecoveryExpired(
    ActiveCallTokenRecoveryExpired event,
    Emitter<ActiveCallState> emit,
  ) async {
    if (!_recovering || _ending || isClosed) return;
    if (_concluding) {
      // Another check of the server is running: ask again once it is done.
      _recoveryWindowTimer?.cancel();
      _recoveryWindowTimer = Timer(_recoveryConcludeGap, () {
        _recoveryWindowTimer = null;
        _dispatch(const ActiveCallTokenRecoveryExpired());
      });
      return;
    }
    _stopTokenRecovery();
    await _concludeFromServer(emit);
  }

  Future<void> _onTokenRenewalDue(
    ActiveCallTokenRenewalDue event,
    Emitter<ActiveCallState> emit,
  ) => _renewToken(emit, event.attempt);

  /// Fetches a fresh token and hands it to the engine. Network and 5xx
  /// failures are retried with a backoff; a call the server no longer knows
  /// or allows (404/409/403) is concluded through the server check.
  Future<void> _renewToken(
    Emitter<ActiveCallState> emit, [
    int attempt = 0,
  ]) async {
    if (attempt == 0) {
      if (_renewActive) return;
      _renewActive = true;
    }
    final call = _call;
    final engine = _engine;
    if (call == null || engine == null || _ending || isClosed) {
      _renewActive = false;
      return;
    }
    bool stillCurrent() =>
        !isClosed && !_ending && _engine == engine && _call?.id == call.id;
    try {
      final rtc = await _renewCallToken(call.id);
      if (stillCurrent()) {
        await engine.renewToken(rtc.token);
        if (stillCurrent()) _tokenExpiresAt = rtc.expiresAt;
      }
      _renewActive = false;
      return;
    } catch (error) {
      if (!stillCurrent()) {
        _renewActive = false;
        return;
      }
      final status = error is Failure ? error.statusCode : null;
      if (status == 404 || status == 409 || status == 403) {
        _renewActive = false;
        await _concludeFromServer(emit);
        return;
      }
      final retryable =
          error is! Failure || status == null || status >= 500 || status == 429;
      if (!retryable || attempt >= _renewBackoff.length) {
        // A later onTokenPrivilegeWillExpire / onRequestToken, or the next
        // heartbeat check, tries again.
        _renewActive = false;
        _fundedRenewalFor = null;
        return;
      }
      _renewRetryTimer = Timer(_renewBackoff[attempt], () {
        _renewRetryTimer = null;
        _dispatch(ActiveCallTokenRenewalDue(attempt + 1));
      });
    }
  }

  // ---- Controls ----

  /// Raises a control failure for the screen to show once.
  void _raiseControlIssue(
    CallControlIssue issue,
    Emitter<ActiveCallState> emit,
  ) {
    _controlIssue = issue;
    _controlSeq++;
    _emitCurrent(emit);
  }

  /// A refused turn-on of the microphone or camera may mean the access was
  /// taken away since the call started: ask again (answered at once when it
  /// is granted) and report the permission instead of a generic failure.
  Future<CallControlIssue> _issueFor(
    CallControlIssue generic, {
    required bool camera,
  }) async {
    try {
      final result = await _requestPermissions(video: camera);
      if (result != CallPermissionResult.granted) {
        return camera
            ? CallControlIssue.cameraPermission
            : CallControlIssue.microphonePermission;
      }
    } on Object {
      // Fall through to the generic failure.
    }
    return generic;
  }

  Future<void> _onMuteToggled(
    ActiveCallMuteToggled event,
    Emitter<ActiveCallState> emit,
  ) async {
    if (!_active || _ending) return;
    final muted = !_muted;
    _muted = muted;
    _emitCurrent(emit);
    try {
      await _engine?.setMuted(muted);
    } on Object catch (error) {
      debugPrint('Setting the microphone failed: $error');
      if (isClosed || _muted != muted) return;
      _muted = !muted;
      _raiseControlIssue(
        muted
            ? CallControlIssue.microphone
            : await _issueFor(CallControlIssue.microphone, camera: false),
        emit,
      );
    }
  }

  Future<void> _onSpeakerToggled(
    ActiveCallSpeakerToggled event,
    Emitter<ActiveCallState> emit,
  ) async {
    if (!_active || _ending) return;
    final on = !_speakerOn;
    _speakerOn = on;
    _restartRingback();
    _emitCurrent(emit);
    try {
      await _engine?.setSpeakerphone(on);
    } on Object catch (error) {
      debugPrint('Setting the speaker failed: $error');
      if (isClosed || _speakerOn != on) return;
      _speakerOn = !on;
      _raiseControlIssue(CallControlIssue.speaker, emit);
    }
  }

  Future<void> _onCameraToggled(
    ActiveCallCameraToggled event,
    Emitter<ActiveCallState> emit,
  ) async {
    if (!_active || _ending || !_video) return;
    final off = !_cameraOff;
    _cameraOff = off;
    _emitCurrent(emit);
    try {
      await _engine?.setCameraOff(off);
    } on Object catch (error) {
      debugPrint('Setting the camera failed: $error');
      if (isClosed || _cameraOff != off) return;
      _cameraOff = !off;
      _raiseControlIssue(
        off
            ? CallControlIssue.camera
            : await _issueFor(CallControlIssue.camera, camera: true),
        emit,
      );
    }
  }

  Future<void> _onCameraSwitched(
    ActiveCallCameraSwitched event,
    Emitter<ActiveCallState> emit,
  ) async {
    final engine = _engine;
    // Nothing to flip without a running camera.
    if (engine == null || !_active || _ending || !_video || _cameraOff) return;
    try {
      await engine.switchCamera();
    } on Object catch (error) {
      debugPrint('Switching the camera failed: $error');
      if (isClosed || _ending) return;
      _raiseControlIssue(CallControlIssue.flip, emit);
    }
  }

  Future<void> _onHangUp(
    ActiveCallHangUpRequested event,
    Emitter<ActiveCallState> emit,
  ) async {
    if (!_active || _ending) return;
    await _finish(emit, notifyServer: true);
  }

  Future<void> _onOpenSettings(
    ActiveCallPermissionSettingsRequested event,
    Emitter<ActiveCallState> emit,
  ) async {
    try {
      await _openPermissionSettings();
    } on Object catch (error) {
      debugPrint('Opening the app settings failed: $error');
    }
  }

  void _onReset(ActiveCallReset event, Emitter<ActiveCallState> emit) {
    if (_phase == _Phase.ended || state is ActiveCallStartFailed) {
      _phase = _Phase.idle;
      emit(const ActiveCallIdle());
    }
  }

  /// Sign-out / forced session end: end the call (the server settles it by
  /// itself when the request cannot be sent), then go back to idle without a
  /// summary.
  Future<void> _onSessionEnded(
    ActiveCallSessionEnded event,
    Emitter<ActiveCallState> emit,
  ) async {
    if (_active) {
      _sessionEnded = true;
      // An end already under way honors the flag when it finishes.
      if (!_ending) await _finish(emit, notifyServer: true);
      return;
    }
    if (isClosed) return;
    if (_phase == _Phase.ended || state is ActiveCallStartFailed) {
      _phase = _Phase.idle;
      emit(const ActiveCallIdle());
    }
  }

  // ---- End ----

  /// Cancels or ends the call on the server (when [notifyServer]), then tears
  /// everything down. [serverReason] is sent with an end.
  Future<void> _finish(
    Emitter<ActiveCallState> emit, {
    CallEndReason? reason,
    required bool notifyServer,
    String serverReason = 'hangup',
    bool preferServerReason = false,
  }) async {
    if (_ending || isClosed || _phase == _Phase.ended) return;
    _ending = true;
    final call = _call;
    final phaseBefore = _phase;
    _phase = _Phase.ending;
    emit(_live());
    _stopRingback();
    _cancelTimers();
    _ownReconnecting = _peerReconnecting = false;
    _serverUnreachable = false;
    _heartbeatMisses = 0;
    _droppedPeerUid = null;
    try {
      if (notifyServer && call != null) {
        // `end` also cancels a ringing call (caller) and is safe when the
        // call was answered a moment ago, where a cancel would be refused.
        // The server also ends calls by itself (timeout / stale heartbeat).
        await _quietly(() async {
          try {
            final ended = await _endCall(call.id, reason: serverReason);
            // Keep the server's final call for the ended screen.
            if (_call?.id == ended.id) _call = ended;
            // The server ended the call on its own just before this request
            // (coins ran out, the other side hung up): show its reason.
            // Only for an answered call: ending a ringing call makes the
            // server cancel it, which is this request's own doing.
            if (preferServerReason &&
                phaseBefore == _Phase.ongoing &&
                ended.status.isTerminal &&
                ended.endReason != null &&
                ended.endReason != serverReason) {
              reason = _endReason(ended);
            }
            return ended;
          } on Failure {
            if (phaseBefore == _Phase.ringing && !call.isIncoming) {
              return _cancelCall(call.id);
            }
            rethrow;
          }
        });
      }
      await _releaseEngine();
    } finally {
      // Whatever went wrong above, the call screen must never stay stuck in
      // "ending".
      if (!isClosed) {
        _reportActivity(const CallFinished());
        _ending = false;
        if (_sessionEnded) {
          // The session is gone: nothing is left to show a summary to.
          _sessionEnded = false;
          _phase = _Phase.idle;
          emit(const ActiveCallIdle());
        } else {
          _phase = _Phase.ended;
          emit(ActiveCallEnded(call: _call, reason: reason));
        }
      }
    }
  }

  /// How long the server gets to answer a cancel or an end before the call
  /// is torn down anyway; it settles the call by itself (stale heartbeat).
  static const _serverEndTimeout = Duration(seconds: 6);

  /// How long the media engine gets to leave and to release.
  static const _engineTeardownTimeout = Duration(seconds: 3);

  Future<void> _quietly(Future<Object?> Function() request) async {
    try {
      await request().timeout(_serverEndTimeout);
    } on Object catch (error) {
      // Nothing to show: the server settles the call on its own.
      debugPrint('Telling the server the call ended failed: $error');
    }
  }

  /// Takes back a call that was created or accepted after the member had
  /// already hung up. Tries the right endpoint, then the other one (a call
  /// answered meanwhile cannot be cancelled, only ended), and once more
  /// after a pause.
  Future<void> _withdraw(int id) async {
    Future<Object?> first() => _endCall(id);
    Future<Object?> second() => _cancelCall(id);
    for (var attempt = 0; attempt < 2; attempt++) {
      for (final request in [first, second]) {
        try {
          await request().timeout(_serverEndTimeout);
          return;
        } on Object catch (error) {
          debugPrint('Withdrawing the call failed: $error');
        }
      }
      if (isClosed) return;
      await Future<void>.delayed(const Duration(seconds: 1));
    }
  }

  Future<void> _releaseEngine() async {
    unawaited(_engineEvents?.cancel());
    _engineEvents = null;
    final engine = _engine;
    _engine = null;
    try {
      if (engine != null) {
        // A hung SDK call must not keep the call "ending".
        try {
          await engine.leave().timeout(_engineTeardownTimeout);
        } on Object catch (error) {
          debugPrint('Leaving the channel failed: $error');
        }
        try {
          await engine.release().timeout(_engineTeardownTimeout);
        } on Object catch (error) {
          debugPrint('Releasing the engine failed: $error');
        }
      }
    } finally {
      _stopBackground();
    }
  }

  Future<void> _startBackground({required bool video}) async {
    try {
      await _background.start(video: video);
      // Only a service that started counts as running, so a failed start is
      // tried again at the join.
      _backgroundRunning = true;
    } catch (error) {
      debugPrint('Call background service failed to start: $error');
    }
  }

  /// Stops the service even when a stop already ran while its start was
  /// still in flight.
  Future<void> _stopBackgroundNow() async {
    _backgroundRunning = false;
    try {
      await _background.stop();
    } catch (error) {
      debugPrint('Call background service failed to stop: $error');
    }
  }

  /// Plays the ringback while this caller waits for an answer; once per call.
  void _startRingback() {
    if (_ringbackOn) return;
    _ringbackOn = true;
    unawaited(
      Future<void>.sync(() => _ringback.start(speaker: _speakerOn)).catchError((
        Object error,
      ) {
        debugPrint('The ringback failed to start: $error');
      }),
    );
  }

  /// The route moved while the tone rings: replay it on the matching stream.
  void _restartRingback() {
    if (!_ringbackOn) return;
    unawaited(
      Future<void>.sync(
        () => _ringback.restart(speaker: _speakerOn),
      ).catchError((Object error) {
        debugPrint('The ringback failed to restart: $error');
      }),
    );
  }

  void _stopRingback() {
    if (!_ringbackOn) return;
    _ringbackOn = false;
    unawaited(
      Future<void>.sync(_ringback.stop).catchError((Object error) {
        debugPrint('The ringback failed to stop: $error');
      }),
    );
  }

  void _stopBackground() {
    if (!_backgroundRunning) return;
    _backgroundRunning = false;
    unawaited(
      Future<void>.sync(_background.stop).catchError((Object error) {
        debugPrint('Call background service failed to stop: $error');
      }),
    );
  }

  // ---- State ----

  void _resetCall({required bool video}) {
    _call = null;
    _rtc = null;
    _tokenExpiresAt = null;
    _fundedRenewalFor = null;
    _video = video;
    _muted = false;
    _cameraOff = false;
    _speakerOn = video;
    _remoteUid = null;
    _remoteCameraOff = false;
    _remoteMuted = false;
    _controlIssue = CallControlIssue.none;
    _controlSeq = 0;
    _reconnecting = false;
    _elapsed = 0;
    _ongoingSince = null;
    _anchorMs = null;
    _clockOffsetMs = null;
    _preciseClock = false;
    _lowBalance = false;
    _secondsRemaining = null;
    _balance = null;
    _talk = null;
    _warning = CallTimeWarning.none;
    _alertedStage = CallTimeWarning.none;
    _alertSeq = 0;
    _engineRevision = 0;
    _previewTask = null;
    _previewAppId = null;
    _resetGifts();
    _ownReconnecting = false;
    _peerReconnecting = false;
    _serverUnreachable = false;
    _heartbeatMisses = 0;
    _droppedPeerUid = null;
  }

  void _emitCurrent(Emitter<ActiveCallState> emit) {
    switch (_phase) {
      case _Phase.starting:
        emit(_starting());
      case _Phase.ringing || _Phase.ongoing || _Phase.ending:
        emit(_live());
      case _Phase.idle || _Phase.ended:
        break;
    }
  }

  ActiveCallStarting _starting() => ActiveCallStarting(
    video: _video,
    speakerOn: _speakerOn,
    muted: _muted,
    cameraOff: _cameraOff,
  );

  ActiveCallLive _live() {
    final call = _call;
    if (_phase == _Phase.ringing && call != null) {
      return ActiveCallRinging(
        call: call,
        rtc: _rtc,
        muted: _muted,
        cameraOff: _cameraOff,
        speakerOn: _speakerOn,
        remoteUid: _remoteUid,
        remoteCameraOff: _remoteCameraOff,
        remoteMuted: _remoteMuted,
        controlIssue: _controlIssue,
        controlSeq: _controlSeq,
        reconnecting: _reconnecting,
        elapsedSeconds: _elapsed,
        lowBalance: _lowBalance,
        secondsRemaining: _secondsRemaining,
        balance: _balance,
        engineRevision: _engineRevision,
        talkSecondsRemaining: _talk,
        timeWarning: _warning,
        timeWarningAlert: _alertSeq,
        gift: _panel(call),
      );
    }
    if (_phase == _Phase.ongoing && call != null) {
      return ActiveCallOngoing(
        call: call,
        rtc: _rtc,
        muted: _muted,
        cameraOff: _cameraOff,
        speakerOn: _speakerOn,
        remoteUid: _remoteUid,
        remoteCameraOff: _remoteCameraOff,
        remoteMuted: _remoteMuted,
        controlIssue: _controlIssue,
        controlSeq: _controlSeq,
        reconnecting: _reconnecting,
        elapsedSeconds: _elapsed,
        lowBalance: _lowBalance,
        secondsRemaining: _secondsRemaining,
        balance: _balance,
        engineRevision: _engineRevision,
        talkSecondsRemaining: _talk,
        timeWarning: _warning,
        timeWarningAlert: _alertSeq,
        gift: _panel(call),
      );
    }
    return ActiveCallEnding(
      call: call,
      rtc: _rtc,
      muted: _muted,
      cameraOff: _cameraOff,
      speakerOn: _speakerOn,
      remoteUid: _remoteUid,
      remoteCameraOff: _remoteCameraOff,
      remoteMuted: _remoteMuted,
      controlIssue: _controlIssue,
      controlSeq: _controlSeq,
      reconnecting: _reconnecting,
      elapsedSeconds: _elapsed,
      lowBalance: _lowBalance,
      secondsRemaining: _secondsRemaining,
      balance: _balance,
      engineRevision: _engineRevision,
      talkSecondsRemaining: _talk,
      timeWarning: _warning,
      timeWarningAlert: _alertSeq,
      gift: _panel(call),
    );
  }

  void _reportBalance(int? balance) {
    if (balance != null) _reportActivity(CallBalanceReported(balance));
  }

  /// Maps the server's `end_reason` (see the backend's CallService and
  /// CallBillingService). `timeout` is only written for a ring that ran out
  /// (status `missed`); a connected call lost for silence or a dead link is
  /// `connection_lost`; `hangup` is the other side leaving on purpose.
  @visibleForTesting
  static CallEndReason endReasonOf(CallRecord call) => _endReason(call);

  static CallEndReason _endReason(CallRecord call) {
    final answered = call.answeredAt != null;
    return switch (call.endReason) {
      // Support ended it, whether it was ringing or running.
      'admin_ended' => CallEndReason.adminEnded,
      'insufficient_balance' =>
        call.isIncoming ? CallEndReason.callEnded : CallEndReason.balanceRanOut,
      'connection_lost' => CallEndReason.connectionLost,
      // A call that was answered did not "time out" with nobody picking up.
      'timeout' =>
        answered ? CallEndReason.connectionLost : CallEndReason.noAnswer,
      'rejected' => CallEndReason.declined,
      'cancelled' => CallEndReason.cancelled,
      'hangup' when answered => CallEndReason.peerEnded,
      // The callee went offline while this caller's ring was out.
      'ineligible' when !answered && !call.isIncoming =>
        CallEndReason.peerUnavailable,
      'blocked' || 'ineligible' =>
        answered ? CallEndReason.callEnded : CallEndReason.notConnected,
      _ => switch (call.status) {
        CallStatus.missed => CallEndReason.noAnswer,
        CallStatus.rejected => CallEndReason.declined,
        CallStatus.cancelled => CallEndReason.cancelled,
        CallStatus.failed => CallEndReason.failed,
        _ => CallEndReason.generic,
      },
    };
  }

  void _cancelTimers() {
    _stopTokenRecovery();
    _ringTimer?.cancel();
    _heartbeatTimer?.cancel();
    _tickTimer?.cancel();
    _peerGraceTimer?.cancel();
    _renewRetryTimer?.cancel();
    _exhaustionCooldown?.cancel();
    _exhaustionTimer?.cancel();
    _refreshTimer?.cancel();
    _refreshTimer = null;
    _giftExpiryTimer?.cancel();
    _giftExpiryTimer = null;
    _cooldownTimer?.cancel();
    _cooldownTimer = null;
    _armedRequestId = null;
    _ringTimer = _heartbeatTimer = _tickTimer = null;
    _peerGraceTimer = _renewRetryTimer = _exhaustionCooldown = null;
    _exhaustionTimer = null;
    _renewActive = false;
  }

  @override
  Future<void> close() async {
    // Torn down at once, as the old controller's dispose did; nothing here
    // waits on the media engine or the platform.
    _stopRingback();
    _cancelTimers();
    unawaited(_engineEvents?.cancel());
    _engineEvents = null;
    unawaited(_serverChanges?.cancel());
    _serverChanges = null;
    unawaited(_pipChanges?.cancel());
    _pipChanges = null;
    unawaited(_controlActions?.cancel());
    _controlActions = null;
    final engine = _engine;
    _engine = null;
    if (engine != null) unawaited(engine.release());
    _stopBackground();
    _pushSystemSnapshot(OngoingCallSnapshot.none);
    return super.close();
  }
}
