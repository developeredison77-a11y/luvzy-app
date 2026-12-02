import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/call_activity.dart';
import '../../../domain/usecases/get_incoming_call.dart';
import '../../../domain/usecases/reject_call.dart';
import '../../../domain/usecases/report_call_activity.dart';
import '../../../domain/usecases/watch_call_changes.dart';
import 'incoming_call_event.dart';
import 'incoming_call_state.dart';

/// Polls for calls ringing for this member (app-scoped). Listens only while
/// a member who can receive calls is signed in, the app is in the
/// foreground and no call is running; a realtime `calls` change polls at
/// once.
class IncomingCallBloc extends Bloc<IncomingCallEvent, IncomingCallState> {
  IncomingCallBloc({
    required GetIncomingCall getIncomingCall,
    required RejectCall rejectCall,
    required WatchCallChanges watchChanges,
    required ReportCallActivity reportActivity,
    this.pollInterval = const Duration(seconds: 3),
  }) : _getIncomingCall = getIncomingCall,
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
    on<IncomingCallPollDue>(_onPollDue);
    on<IncomingCallServerChanged>(_onPollDue);
  }

  final GetIncomingCall _getIncomingCall;
  final RejectCall _rejectCall;
  final WatchCallChanges _watchChanges;
  final ReportCallActivity _reportActivity;

  /// How often a listening member asks for ringing calls.
  final Duration pollInterval;

  bool _canReceive = false;
  bool _foreground = true;
  bool _inCall = false;
  Timer? _timer;
  StreamSubscription<void>? _changes;

  /// Calls answered or declined here; they must not ring again.
  final Set<int> _handled = {};
  bool _polling = false;

  // Bumped whenever listening restarts or stops, so a poll that was in flight
  // then (for example at sign-out) cannot publish its result afterwards.
  int _generation = 0;

  bool get _listening => _canReceive && _foreground && !_inCall;

  void _dispatch(IncomingCallEvent event) {
    if (!isClosed) add(event);
  }

  void _onStarted(IncomingCallStarted event, Emitter<IncomingCallState> emit) {
    _changes ??= _watchChanges().listen(
      (_) => _dispatch(const IncomingCallServerChanged()),
    );
  }

  void _onSessionStarted(
    IncomingCallSessionStarted event,
    Emitter<IncomingCallState> emit,
  ) {
    _canReceive = event.canReceive;
    _restart(emit);
  }

  void _onSessionEnded(
    IncomingCallSessionEnded event,
    Emitter<IncomingCallState> emit,
  ) {
    _canReceive = false;
    _restart(emit);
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
    _restart(emit);
  }

  /// Drops any ring and in-flight poll, then listens again when allowed.
  void _restart(Emitter<IncomingCallState> emit) {
    _generation++;
    _polling = false;
    _timer?.cancel();
    _timer = null;
    if (state is! IncomingCallIdle) emit(const IncomingCallIdle());
    if (!_listening) return;
    // Coming (back) to listening: her online status may have changed while
    // polling was paused (the server sets a host offline after unanswered
    // calls).
    _reportActivity(const IncomingListeningResumed());
    _timer = Timer.periodic(
      pollInterval,
      (_) => _dispatch(const IncomingCallPollDue()),
    );
    _dispatch(const IncomingCallPollDue());
  }

  Future<void> _onPollDue(
    IncomingCallEvent event,
    Emitter<IncomingCallState> emit,
  ) async {
    if (!_listening || _polling) return;
    _polling = true;
    final generation = _generation;
    try {
      final call = await _getIncomingCall();
      if (isClosed || generation != _generation) return;
      final ringing = state is IncomingCallRinging
          ? (state as IncomingCallRinging).call
          : null;
      if (call == null || _handled.contains(call.id)) {
        if (call == null && ringing != null) {
          emit(const IncomingCallIdle());
          // It rang out or the caller hung up.
          _reportActivity(const IncomingRingEnded());
        }
      } else if (ringing?.id != call.id) {
        emit(IncomingCallRinging(call));
      }
    } on Failure {
      // Keep polling; a 401 is handled by the auth module.
    } finally {
      if (generation == _generation) _polling = false;
    }
  }

  void _onAnswered(
    IncomingCallAnswered event,
    Emitter<IncomingCallState> emit,
  ) {
    _handled.add(event.callId);
    if (state is IncomingCallRinging) emit(const IncomingCallIdle());
  }

  void _onReleased(
    IncomingCallReleased event,
    Emitter<IncomingCallState> emit,
  ) => _handled.remove(event.callId);

  Future<void> _onDeclined(
    IncomingCallDeclined event,
    Emitter<IncomingCallState> emit,
  ) async {
    final current = state;
    if (current is! IncomingCallRinging) return;
    final call = current.call;
    _handled.add(call.id);
    emit(const IncomingCallIdle());
    try {
      await _rejectCall(call.id);
    } on Failure {
      // The call expires on its own if the rejection could not be recorded.
    }
  }

  @override
  Future<void> close() async {
    _timer?.cancel();
    _timer = null;
    unawaited(_changes?.cancel());
    _changes = null;
    return super.close();
  }
}
