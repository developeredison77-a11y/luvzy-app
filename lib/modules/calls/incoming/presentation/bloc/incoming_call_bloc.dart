import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/call_activity.dart';
import '../../../domain/entities/call_record.dart';
import '../../../domain/entities/incoming_call_system_action.dart';
import '../../../domain/services/call_device_services.dart';
import '../../../domain/usecases/get_call.dart';
import '../../../domain/usecases/get_incoming_call.dart';
import '../../../domain/usecases/reject_call.dart';
import '../../../domain/usecases/report_call_activity.dart';
import '../../../domain/usecases/watch_call_changes.dart';
import 'incoming_call_event.dart';
import 'incoming_call_state.dart';

/// Polls for calls ringing for this member (app-scoped). Listens only while
/// a member who can receive calls is signed in, the app is in the
/// foreground and no call is running; a realtime `calls` change polls at
/// once. "Foreground" includes the `inactive` lifecycle state (notification
/// shade, app switcher, split screen without focus); `hidden`, `paused` and
/// `detached` are background.
///
/// The Android call notification talks to it through [IncomingCallSystemUi]:
/// Answer (also from a cold start) waits for a member who can receive calls,
/// reads the call and, when it still rings, emits [IncomingCallAnswering];
/// show and hint poll at once; Decline marks the call handled.
class IncomingCallBloc extends Bloc<IncomingCallEvent, IncomingCallState> {
  IncomingCallBloc({
    required GetIncomingCall getIncomingCall,
    required RejectCall rejectCall,
    required WatchCallChanges watchChanges,
    required ReportCallActivity reportActivity,
    required GetCall getCall,
    required IncomingCallSystemUi systemUi,
    this.pollInterval = const Duration(seconds: 3),
    this.safetyPollInterval = const Duration(seconds: 30),
    this.pendingAnswerTimeout = const Duration(seconds: 45),
  }) : _getIncomingCall = getIncomingCall,
       _getCall = getCall,
       _systemUi = systemUi,
       _rejectCall = rejectCall,
       _watchChanges = watchChanges,
       _reportActivity = reportActivity,
       super(const IncomingCallIdle()) {
    on<IncomingCallStarted>(_onStarted);
    on<IncomingCallSessionStarted>(_onSessionStarted);
    on<IncomingCallSessionEnded>(_onSessionEnded);
    on<IncomingCallForegroundChanged>(_onForegroundChanged);
    on<IncomingCallActiveCallChanged>(_onActiveCallChanged);
    on<IncomingCallAnswered>(_onAnswered);
    on<IncomingCallReleased>(_onReleased);
    on<IncomingCallDeclined>(_onDeclined);
    on<IncomingCallSystemActionReceived>(_onSystemAction);
    on<IncomingCallAnswerExpired>(_onAnswerExpired);
    on<IncomingCallPollDue>(_onPollDue);
    on<IncomingCallServerChanged>(_onPollDue);
  }

  final GetIncomingCall _getIncomingCall;
  final RejectCall _rejectCall;
  final WatchCallChanges _watchChanges;
  final ReportCallActivity _reportActivity;
  final GetCall _getCall;
  final IncomingCallSystemUi _systemUi;

  /// How often a listening member asks for ringing calls while the realtime
  /// socket is down.
  final Duration pollInterval;

  /// How often it asks while the socket is live (a safety net: the realtime
  /// hint and the push ring at once, and every hint or resume polls
  /// immediately).
  final Duration safetyPollInterval;

  /// How long an answer from the notification may wait for the session
  /// (the ring itself lasts 45 s).
  final Duration pendingAnswerTimeout;

  bool _canReceive = false;
  bool _foreground = true;
  bool _inCall = false;
  Timer? _timer;
  StreamSubscription<void>? _changes;
  StreamSubscription<IncomingCallSystemAction>? _systemActions;

  // The call the member answered from the notification, until it is read.
  int? _pendingAnswer;
  Timer? _pendingTimer;
  bool _resolvingAnswer = false;

  /// Calls answered or declined here; they must not ring again.
  final Set<int> _handled = {};
  bool _polling = false;

  // A trigger that arrived while a poll was in flight: one more poll runs
  // when it ends, so a hint is never lost.
  bool _pollAgain = false;

  // Timer ticks skipped since the last poll started (socket live).
  int _quietTicks = 0;

  // Bumped whenever listening restarts or stops, so a poll that was in flight
  // then (for example at sign-out) cannot publish its result afterwards.
  int _generation = 0;

  bool get _listening => _canReceive && _foreground && !_inCall;

  void _dispatch(IncomingCallEvent event) {
    if (!isClosed) add(event);
  }

  Future<void> _onStarted(
    IncomingCallStarted event,
    Emitter<IncomingCallState> emit,
  ) async {
    _changes ??= _watchChanges().listen(
      (_) => _dispatch(const IncomingCallServerChanged()),
    );
    if (_systemActions != null) return;
    _systemActions = _systemUi.actions.listen(
      (action) => _dispatch(IncomingCallSystemActionReceived(action)),
    );
    // The app may have been launched by the notification.
    final launch = await _systemUi.takeLaunchAction();
    if (launch != null) _dispatch(IncomingCallSystemActionReceived(launch));
  }

  Future<void> _onSessionStarted(
    IncomingCallSessionStarted event,
    Emitter<IncomingCallState> emit,
  ) async {
    _canReceive = event.canReceive;
    _restart(emit);
    await _resolvePendingAnswer(emit);
  }

  void _onSessionEnded(
    IncomingCallSessionEnded event,
    Emitter<IncomingCallState> emit,
  ) {
    _canReceive = false;
    _dropPendingAnswer();
    _restart(emit);
  }

  Future<void> _onSystemAction(
    IncomingCallSystemActionReceived event,
    Emitter<IncomingCallState> emit,
  ) async {
    final action = event.action;
    switch (action.kind) {
      case IncomingCallSystemActionKind.answer:
        if (_handled.contains(action.callId) || _inCall) return;
        _clearPendingAnswer();
        _pendingAnswer = action.callId;
        _pendingTimer = Timer(
          pendingAnswerTimeout,
          () => _dispatch(IncomingCallAnswerExpired(action.callId)),
        );
        await _resolvePendingAnswer(emit);
      case IncomingCallSystemActionKind.show ||
          IncomingCallSystemActionKind.hint:
        _dispatch(const IncomingCallPollDue());
      case IncomingCallSystemActionKind.decline:
        // The native side already told the server.
        _handled.add(action.callId);
        if (_pendingAnswer == action.callId) _clearPendingAnswer();
        final current = state;
        if (current is IncomingCallRinging &&
            current.call.id == action.callId) {
          emit(const IncomingCallIdle());
        }
        // The decline can change her presence (missed-call streak): refresh her profile like any ring that ended.
        _reportActivity(const IncomingRingEnded());
    }
  }

  void _onAnswerExpired(
    IncomingCallAnswerExpired event,
    Emitter<IncomingCallState> emit,
  ) {
    if (_pendingAnswer == event.callId) _dropPendingAnswer();
  }

  /// Gives up a pending answer and clears its system ring.
  void _dropPendingAnswer() {
    final id = _pendingAnswer;
    _clearPendingAnswer();
    if (id != null) unawaited(_systemUi.dismiss(id));
  }

  void _clearPendingAnswer() {
    _pendingAnswer = null;
    _pendingTimer?.cancel();
    _pendingTimer = null;
  }

  /// Reads the call answered from the notification once a member who can
  /// receive calls is signed in: still ringing -> [IncomingCallAnswering],
  /// otherwise [IncomingCallAnswerUnavailable].
  Future<void> _resolvePendingAnswer(Emitter<IncomingCallState> emit) async {
    final id = _pendingAnswer;
    if (id == null || !_canReceive || _resolvingAnswer) return;
    _resolvingAnswer = true;
    CallRecord? call;
    try {
      call = await _getCall(id);
    } on Failure {
      call = null;
    } finally {
      _resolvingAnswer = false;
    }
    // Dropped meanwhile (ring deadline, session end, declined).
    if (isClosed || _pendingAnswer != id) return;
    _clearPendingAnswer();
    if (call != null && call.status == CallStatus.ringing && call.isIncoming) {
      emit(IncomingCallAnswering(call));
    } else {
      unawaited(_systemUi.dismiss(id));
      emit(const IncomingCallAnswerUnavailable());
      emit(const IncomingCallIdle());
    }
  }

  void _onForegroundChanged(
    IncomingCallForegroundChanged event,
    Emitter<IncomingCallState> emit,
  ) {
    if (event.foreground == _foreground) return;
    _foreground = event.foreground;
    _restart(emit);
  }

  void _onActiveCallChanged(
    IncomingCallActiveCallChanged event,
    Emitter<IncomingCallState> emit,
  ) {
    if (event.inCall == _inCall) return;
    _inCall = event.inCall;
    unawaited(_systemUi.setCallInProgress(_inCall));
    _restart(emit);
  }

  /// Drops any ring and in-flight poll, then listens again when allowed.
  void _restart(Emitter<IncomingCallState> emit) {
    _generation++;
    _polling = false;
    _pollAgain = false;
    _quietTicks = 0;
    _timer?.cancel();
    _timer = null;
    if (state is! IncomingCallIdle) emit(const IncomingCallIdle());
    if (!_listening) return;
    // Coming (back) to listening: her online status may have changed while
    // polling was paused (the server sets a host offline after unanswered
    // calls).
    _reportActivity(const IncomingListeningResumed());
    _timer = Timer.periodic(pollInterval, (_) => _onTick());
    _dispatch(const IncomingCallPollDue());
  }

  /// The periodic check: every [pollInterval] while the socket is down, only
  /// every [safetyPollInterval] while it is live. A tick never overlaps a
  /// poll in flight and is not queued behind it.
  void _onTick() {
    if (_polling) return;
    if (_watchChanges.isLive) {
      final every = pollInterval > Duration.zero
          ? (safetyPollInterval.inMicroseconds / pollInterval.inMicroseconds)
                .ceil()
          : 1;
      if (++_quietTicks < every) return;
    }
    _dispatch(const IncomingCallPollDue());
  }

  /// Polls once, then once more when a trigger came in meanwhile.
  Future<void> _onPollDue(
    IncomingCallEvent event,
    Emitter<IncomingCallState> emit,
  ) async {
    if (!_listening) return;
    if (_polling) {
      _pollAgain = true;
      return;
    }
    _polling = true;
    final generation = _generation;
    try {
      do {
        _pollAgain = false;
        _quietTicks = 0;
        await _pollOnce(emit, generation);
      } while (_pollAgain &&
          _listening &&
          !isClosed &&
          generation == _generation);
    } finally {
      if (generation == _generation) {
        _polling = false;
        _pollAgain = false;
      }
    }
  }

  Future<void> _pollOnce(
    Emitter<IncomingCallState> emit,
    int generation,
  ) async {
    try {
      final call = await _getIncomingCall();
      if (isClosed || generation != _generation) return;
      final current = state;
      final ringing = current is IncomingCallRinging ? current.call : null;
      final answeringId = current is IncomingCallAnswering
          ? current.call.id
          : null;
      if (call == null || _handled.contains(call.id)) {
        if (call == null && ringing != null) {
          emit(const IncomingCallIdle());
          // It rang out or the caller hung up: no system ring either.
          unawaited(_systemUi.dismiss(ringing.id));
          _reportActivity(const IncomingRingEnded());
        }
      } else if (call.id != answeringId &&
          call.id != _pendingAnswer &&
          ringing?.id != call.id) {
        // (A call being answered from the notification never rings in-app.)
        emit(IncomingCallRinging(call));
      }
    } on Failure {
      // Keep polling; a 401 is handled by the auth module.
    }
  }

  void _onAnswered(
    IncomingCallAnswered event,
    Emitter<IncomingCallState> emit,
  ) {
    _handled.add(event.callId);
    unawaited(_systemUi.dismiss(event.callId));
    if (state is IncomingCallRinging || state is IncomingCallAnswering) {
      emit(const IncomingCallIdle());
    }
  }

  void _onReleased(
    IncomingCallReleased event,
    Emitter<IncomingCallState> emit,
  ) => _handled.remove(event.callId);

  Future<void> _onDeclined(
    IncomingCallDeclined event,
    Emitter<IncomingCallState> emit,
  ) async {
    // Also a call answered from the notification that is not accepted yet
    // (the app forbids calls): it is rejected, never accepted.
    final current = state;
    final CallRecord call;
    if (current is IncomingCallRinging) {
      call = current.call;
    } else if (current is IncomingCallAnswering) {
      call = current.call;
    } else {
      return;
    }
    _handled.add(call.id);
    emit(const IncomingCallIdle());
    unawaited(_systemUi.dismiss(call.id));
    try {
      await _rejectCall(call.id);
    } on Failure {
      // The call expires on its own if the rejection could not be recorded.
    } finally {
      // A decline can change her presence (missed-call streak): refresh her profile.
      _reportActivity(const IncomingRingEnded());
    }
  }

  /// The audible ring follows the incoming screen: it starts when a call
  /// starts ringing here and stops whenever that screen goes away (answered,
  /// declined, cancelled, expired, session or app state changed). The native
  /// side starts it once per call id, so a push that already rang it is not
  /// doubled.
  @override
  void onChange(Change<IncomingCallState> change) {
    super.onChange(change);
    final before = change.currentState;
    final after = change.nextState;
    final wasRinging = before is IncomingCallRinging ? before.call.id : null;
    final nowRinging = after is IncomingCallRinging ? after.call.id : null;
    if (wasRinging != null && wasRinging != nowRinging) {
      unawaited(_systemUi.stopRing(wasRinging));
    }
    if (nowRinging != null && nowRinging != wasRinging) {
      unawaited(_systemUi.startRing(nowRinging));
    }
  }

  @override
  Future<void> close() async {
    _timer?.cancel();
    _timer = null;
    _pendingTimer?.cancel();
    unawaited(_systemActions?.cancel());
    _systemActions = null;
    unawaited(_changes?.cancel());
    _changes = null;
    return super.close();
  }
}
