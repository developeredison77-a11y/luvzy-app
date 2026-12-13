import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/entities/ongoing_call_ui.dart';
import '../../../domain/services/call_device_services.dart';
import 'call_pip_event.dart';
import 'call_pip_state.dart';

/// Tracks whether the app window is a Picture-in-Picture window and relays
/// the call screen's wishes (allow auto-enter, minimize). App-scoped: the
/// window outlives any one screen.
class CallPipBloc extends Bloc<CallPipEvent, CallPipState> {
  CallPipBloc({required CallPictureInPicture pictureInPicture})
    : _pip = pictureInPicture,
      super(const CallPipFullScreen()) {
    on<CallPipStarted>(_onStarted);
    on<CallPipChanged>(_onChanged);
    on<CallPipEligibilityChanged>(_onEligibility);
    on<CallPipMinimizeRequested>(_onMinimize);
  }

  final CallPictureInPicture _pip;
  StreamSubscription<CallPipChange>? _changes;
  bool _started = false;
  bool _canMinimize = false;
  bool? _allowed;

  Future<void> _onStarted(
    CallPipStarted event,
    Emitter<CallPipState> emit,
  ) async {
    if (_started) return;
    _started = true;
    _changes = _pip.changes.listen(
      (change) =>
          add(CallPipChanged(inPip: change.inPip, dismissed: change.dismissed)),
      onError: (Object _) {},
    );
    final status = await _pip.status();
    if (isClosed) return;
    _canMinimize = status.available;
    emit(
      status.inPip
          ? const CallPipShowing()
          : CallPipFullScreen(canMinimize: _canMinimize),
    );
  }

  void _onChanged(CallPipChanged event, Emitter<CallPipState> emit) {
    emit(
      event.inPip
          ? const CallPipShowing()
          : CallPipFullScreen(canMinimize: _canMinimize),
    );
  }

  Future<void> _onEligibility(
    CallPipEligibilityChanged event,
    Emitter<CallPipState> emit,
  ) async {
    if (_allowed == event.allowed) return;
    _allowed = event.allowed;
    await _pip.setAllowed(event.allowed);
  }

  Future<void> _onMinimize(
    CallPipMinimizeRequested event,
    Emitter<CallPipState> emit,
  ) async {
    // The window state arrives on the changes stream.
    await _pip.minimize();
  }

  @override
  Future<void> close() async {
    unawaited(_changes?.cancel());
    _changes = null;
    return super.close();
  }
}
