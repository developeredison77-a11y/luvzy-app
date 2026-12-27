import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/services/call_device_services.dart';
import 'call_dock_event.dart';
import 'call_dock_state.dart';

/// App-scoped. Tells the floating call window whether the full-screen call
/// page is on screen, so the same video view is never mounted twice, and
/// tells the native side so the call only shows over the lock screen with its
/// full screen up.
class CallDockBloc extends Bloc<CallDockEvent, CallDockState> {
  CallDockBloc({
    required CallKeyguard keyguard,
    bool Function()? appBlockDeferred,
  }) : _keyguard = keyguard,
       _appBlockDeferred = appBlockDeferred,
       super(const CallDockScreenHidden()) {
    on<CallDockScreenLeaving>((event, emit) => _leaving = true);
    on<CallDockScreenAttached>((event, emit) {
      _leaving = false;
      _screens++;
      if (_screens == 1) _covered = false;
      _report();
      emit(const CallDockScreenShown());
    });
    on<CallDockScreenDetached>((event, emit) {
      if (_screens > 0) _screens--;
      if (_screens == 0) {
        _leaving = false;
        _covered = false;
        _report();
        emit(const CallDockScreenHidden());
      }
    });
    on<CallDockScreenCovered>((event, emit) {
      _covered = event.covered;
      _report();
    });
    on<CallDockMinimizeRequested>(_onMinimize);
  }

  final CallKeyguard _keyguard;
  final bool Function()? _appBlockDeferred;
  int _screens = 0;
  bool _leaving = false;
  bool _covered = false;
  bool? _reported;

  /// The call page is closing but has not detached yet.
  bool get leaving => _leaving;

  /// A maintenance or forced-update block waits for this call to end: the
  /// rest of the app answers 503/426, so the call must not be minimized.
  bool get minimizeBlockedByAppStatus => _appBlockDeferred?.call() ?? false;

  /// The native side hears only changes: the call page counts as visible while
  /// it is mounted and no other page covers it.
  void _report() {
    final visible = _screens > 0 && !_covered;
    if (_reported == visible) return;
    _reported = visible;
    _keyguard.setCallScreenVisible(visible).catchError((Object error) {
      debugPrint('Call screen visibility failed: $error');
    });
  }

  /// Minimizing never falls through to the app behind a lock screen: the
  /// phone is unlocked first, and a cancelled unlock keeps the call screen.
  Future<void> _onMinimize(
    CallDockMinimizeRequested event,
    Emitter<CallDockState> emit,
  ) async {
    var allowed = false;
    try {
      allowed = !await _keyguard.isLocked() || await _keyguard.requestDismiss();
    } on Object catch (error) {
      debugPrint('Keyguard check failed: $error');
    }
    event.onAnswer(allowed);
  }
}
