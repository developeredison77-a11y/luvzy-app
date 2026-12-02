import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/call_activity.dart';
import '../../../domain/entities/call_record.dart';
import '../../../domain/entities/callable_profile.dart';
import '../../../domain/usecases/get_call_config.dart';
import '../../../domain/usecases/get_call_history.dart';
import '../../../domain/usecases/get_call_member_role.dart';
import '../../../domain/usecases/get_random_call_profiles.dart';
import '../../../domain/usecases/hide_call.dart';
import '../../../domain/usecases/watch_call_activity.dart';
import '../../../domain/usecases/watch_call_changes.dart';
import 'calls_event.dart';
import 'calls_state.dart';

/// The Calls page: calling availability, hosts online now (callers) and the
/// call log with swipe-to-remove.
class CallsBloc extends Bloc<CallsEvent, CallsState> {
  CallsBloc({
    required GetCallConfig getConfig,
    required GetRandomCallProfiles getRandomCallProfiles,
    required GetCallHistory getHistory,
    required HideCall hideCall,
    required GetCallMemberRole getMemberRole,
    required WatchCallChanges watchChanges,
    required WatchCallActivity watchActivity,
  }) : _getConfig = getConfig,
       _getProfiles = getRandomCallProfiles,
       _getHistory = getHistory,
       _hideCall = hideCall,
       _getMemberRole = getMemberRole,
       _watchChanges = watchChanges,
       _watchActivity = watchActivity,
       super(const CallsInitial()) {
    on<CallsStarted>(_onStarted);
    on<CallsRefreshRequested>(_onRefresh);
    on<CallableProfilesRetried>(_onProfilesRetried);
    on<CallHistoryRetried>(_onHistoryRetried);
    on<CallHideRequested>(_onHide);
    on<CallHistoryChanged>(_onHistoryChanged);
  }

  final GetCallConfig _getConfig;
  final GetRandomCallProfiles _getProfiles;
  final GetCallHistory _getHistory;
  final HideCall _hideCall;
  final GetCallMemberRole _getMemberRole;
  final WatchCallChanges _watchChanges;
  final WatchCallActivity _watchActivity;
  final List<StreamSubscription<Object?>> _subscriptions = [];
  int _hideFailures = 0;

  // The page model; every emit builds a new state from it.
  bool _receivesCalls = false;
  CallsAvailability _availability = CallsAvailability.checking;
  CallsSection<List<CallableProfile>> _profiles = const CallsSectionLoading();
  CallsSection<List<CallRecord>> _history = const CallsSectionLoading();
  Set<int> _hiding = const {};
  Map<int, int> _restores = const {};
  CallHideFailure? _hideFailure;

  void _emit(Emitter<CallsState> emit) => emit(
    CallsLoaded(
      receivesCalls: _receivesCalls,
      availability: _availability,
      profiles: _profiles,
      history: _history,
      hiding: _hiding,
      restores: _restores,
      hideFailure: _hideFailure,
    ),
  );

  Future<void> _onStarted(CallsStarted event, Emitter<CallsState> emit) async {
    if (_subscriptions.isEmpty) {
      _subscriptions
        ..add(
          _watchChanges().listen((_) {
            if (!isClosed) add(const CallHistoryChanged());
          }),
        )
        ..add(
          _watchActivity().listen((activity) {
            if (activity is CallFinished && !isClosed) {
              add(const CallHistoryChanged());
            }
          }),
        );
    }
    _receivesCalls = _getMemberRole() == 'girl';
    await _loadAll(emit);
  }

  Future<void> _onRefresh(
    CallsRefreshRequested event,
    Emitter<CallsState> emit,
  ) => _loadAll(emit);

  Future<void> _loadAll(Emitter<CallsState> emit) async {
    _availability = CallsAvailability.checking;
    _profiles = const CallsSectionLoading();
    _history = const CallsSectionLoading();
    _emit(emit);
    await Future.wait([
      _loadConfig(emit),
      if (!_receivesCalls) _loadProfiles(emit),
      _loadHistory(emit),
    ]);
  }

  /// Re-checked on every visit that calling is on; errors (including 503)
  /// read as unavailable.
  Future<void> _loadConfig(Emitter<CallsState> emit) async {
    try {
      final config = await _getConfig(refresh: true);
      _availability = config.enabled
          ? CallsAvailability.available
          : CallsAvailability.unavailable;
    } on Object {
      _availability = CallsAvailability.unavailable;
    }
    if (!isClosed) _emit(emit);
  }

  Future<void> _loadProfiles(Emitter<CallsState> emit) async {
    try {
      _profiles = CallsSectionReady(await _getProfiles());
    } on Failure catch (failure) {
      _profiles = CallsSectionFailed(failure);
    }
    if (!isClosed) _emit(emit);
  }

  Future<void> _loadHistory(Emitter<CallsState> emit) async {
    try {
      _history = CallsSectionReady((await _getHistory()).items);
    } on Failure catch (failure) {
      _history = CallsSectionFailed(failure);
    }
    if (!isClosed) _emit(emit);
  }

  Future<void> _onProfilesRetried(
    CallableProfilesRetried event,
    Emitter<CallsState> emit,
  ) async {
    _profiles = const CallsSectionLoading();
    _emit(emit);
    await _loadProfiles(emit);
  }

  Future<void> _onHistoryRetried(
    CallHistoryRetried event,
    Emitter<CallsState> emit,
  ) async {
    _history = const CallsSectionLoading();
    _emit(emit);
    await _loadHistory(emit);
  }

  /// Quietly reloads the log, keeping the rows on screen meanwhile.
  Future<void> _onHistoryChanged(
    CallHistoryChanged event,
    Emitter<CallsState> emit,
  ) => _loadHistory(emit);

  /// Removes the call from the log at once, then hides it on the server. A
  /// refusal or network failure brings the row back and reports why.
  Future<void> _onHide(
    CallHideRequested event,
    Emitter<CallsState> emit,
  ) async {
    final id = event.call.id;
    _hiding = {..._hiding, id};
    _emit(emit);
    try {
      await _hideCall(id);
    } on Failure catch (failure) {
      _hiding = {..._hiding}..remove(id);
      _restores = {..._restores, id: (_restores[id] ?? 0) + 1};
      _hideFailure = CallHideFailure(failure: failure, serial: ++_hideFailures);
      _emit(emit);
      return;
    }
    // Reload so the hidden call stays gone, keeping the row out meanwhile.
    await _loadHistory(emit);
    _hiding = {..._hiding}..remove(id);
    _emit(emit);
  }

  @override
  Future<void> close() async {
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _subscriptions.clear();
    return super.close();
  }
}
