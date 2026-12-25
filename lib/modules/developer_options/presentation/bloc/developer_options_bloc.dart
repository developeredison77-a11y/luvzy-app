import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/lifecycle/call_block.dart';
import '../../domain/usecases/close_app.dart';
import '../../domain/usecases/get_developer_options_enabled.dart';
import '../../domain/usecases/open_developer_options_settings.dart';
import '../../domain/usecases/watch_developer_options.dart';
import 'developer_options_event.dart';
import 'developer_options_state.dart';

/// Blocks the app while Developer Options are on. App-scoped (one instance,
/// provided above the router).
///
/// - Only when [enforced] (release builds); otherwise it stays allowed and
///   never asks the platform.
/// - Checks on start, on every return to the foreground and on every
///   transition into `resumed` (Picture-in-Picture and split screen stay
///   "foreground"), and follows the platform's change events, so the switch
///   turning on or off is noticed without a restart.
/// - Keeps [CallBlock] in step with the state, so the calls module refuses
///   to accept a call while blocked.
/// - A failed check never locks anyone out: it keeps the last state, and a
///   failure before the first answer counts as allowed.
/// - Entering the blocked state, and a call starting while blocked, ends any
///   call in progress through [endCalls].
class DeveloperOptionsBloc
    extends Bloc<DeveloperOptionsEvent, DeveloperOptionsState> {
  DeveloperOptionsBloc({
    required GetDeveloperOptionsEnabled getEnabled,
    required OpenDeveloperOptionsSettings openSettings,
    required CloseApp closeApp,
    required WatchDeveloperOptions watchChanges,
    required CallBlock callBlock,
    required Stream<bool> foreground,
    required Stream<void> resumes,
    required bool enforced,
    required bool Function() callInProgress,
    required Stream<bool> callActivity,
    required void Function() endCalls,
  }) : _getEnabled = getEnabled,
       _openSettings = openSettings,
       _closeApp = closeApp,
       _watchChanges = watchChanges,
       _callBlock = callBlock,
       _foreground = foreground,
       _resumes = resumes,
       _enforced = enforced,
       _callInProgress = callInProgress,
       _callActivity = callActivity,
       _endCalls = endCalls,
       super(
         enforced
             ? const DeveloperOptionsChecking()
             : const DeveloperOptionsAllowed(),
       ) {
    on<DeveloperOptionsStarted>(_onStarted);
    on<DeveloperOptionsResumed>((event, emit) => _check(emit));
    on<DeveloperOptionsSwitchChanged>(
      (event, emit) => _apply(event.enabled, emit),
    );
    on<DeveloperOptionsCallActivityChanged>(_onCallActivity);
    on<DeveloperOptionsOpenSettingsTapped>(
      (event, emit) => _openSettings().then((_) {}, onError: (Object _) {}),
    );
    on<DeveloperOptionsCloseAppTapped>(
      (event, emit) => _closeApp().then((_) {}, onError: (Object _) {}),
    );
  }

  final GetDeveloperOptionsEnabled _getEnabled;
  final OpenDeveloperOptionsSettings _openSettings;
  final CloseApp _closeApp;
  final WatchDeveloperOptions _watchChanges;
  final CallBlock _callBlock;
  final Stream<bool> _foreground;
  final Stream<void> _resumes;
  final bool _enforced;
  final bool Function() _callInProgress;
  final Stream<bool> _callActivity;
  final void Function() _endCalls;

  final List<StreamSubscription<Object?>> _subscriptions = [];
  bool _started = false;

  Future<void> _onStarted(
    DeveloperOptionsStarted event,
    Emitter<DeveloperOptionsState> emit,
  ) async {
    if (!_enforced || _started) return;
    _started = true;
    _subscriptions
      ..add(
        _foreground.listen((foreground) {
          if (foreground) add(const DeveloperOptionsResumed());
        }),
      )
      ..add(_resumes.listen((_) => add(const DeveloperOptionsResumed())))
      ..add(
        _watchChanges().listen(
          (enabled) => add(DeveloperOptionsSwitchChanged(enabled)),
        ),
      )
      ..add(
        _callActivity.listen(
          (inProgress) => add(DeveloperOptionsCallActivityChanged(inProgress)),
        ),
      );
    await _check(emit);
  }

  void _onCallActivity(
    DeveloperOptionsCallActivityChanged event,
    Emitter<DeveloperOptionsState> emit,
  ) {
    if (event.inProgress && state.blocked && _callInProgress()) _endCalls();
  }

  Future<void> _check(Emitter<DeveloperOptionsState> emit) async {
    if (!_enforced) return;
    final bool enabled;
    try {
      enabled = await _getEnabled();
    } catch (_) {
      if (state is DeveloperOptionsChecking) {
        emit(const DeveloperOptionsAllowed());
      }
      return;
    }
    if (isClosed) return;
    _apply(enabled, emit);
  }

  void _apply(bool enabled, Emitter<DeveloperOptionsState> emit) {
    if (!_enforced) return;
    if (!enabled) {
      emit(const DeveloperOptionsAllowed());
      return;
    }
    final entering = !state.blocked;
    emit(const DeveloperOptionsBlocked());
    if (entering && _callInProgress()) _endCalls();
  }

  @override
  void onChange(Change<DeveloperOptionsState> change) {
    super.onChange(change);
    _callBlock.set(change.nextState.blocked);
  }

  @override
  Future<void> close() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    return super.close();
  }
}
