import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../../core/lifecycle/app_lifecycle.dart';
import '../../../../../core/pagination/paginator.dart';
import '../../../domain/entities/call_activity.dart';
import '../../../domain/entities/call_record.dart';
import '../../../domain/usecases/clear_call_history.dart';
import '../../../domain/usecases/get_call_config.dart';
import '../../../domain/usecases/get_call_history.dart';
import '../../../domain/usecases/get_call_member_role.dart';
import '../../../domain/usecases/hide_call.dart';
import '../../../domain/usecases/watch_call_activity.dart';
import '../../../domain/usecases/watch_call_changes.dart';
import 'calls_event.dart';
import 'calls_state.dart';

/// The Calls page: calling availability and the call log (paged, newest
/// first) with swipe-to-remove.
class CallsBloc extends Bloc<CallsEvent, CallsState> {
  CallsBloc({
    required GetCallConfig getConfig,
    required GetCallHistory getHistory,
    required HideCall hideCall,
    required ClearCallHistory clearCallHistory,
    required GetCallMemberRole getMemberRole,
    required WatchCallChanges watchChanges,
    required WatchCallActivity watchActivity,
    AppLifecycle? lifecycle,
    bool Function()? reopenPending,
  }) : _lifecycle = lifecycle,
       _reopenPending = reopenPending,
       _getConfig = getConfig,
       _getHistory = getHistory,
       _hideCall = hideCall,
       _clearHistory = clearCallHistory,
       _getMemberRole = getMemberRole,
       _watchChanges = watchChanges,
       _watchActivity = watchActivity,
       super(const CallsInitial()) {
    on<CallsStarted>(_onStarted);
    on<CallsRefreshRequested>(_onRefresh);
    on<CallHistoryRetried>(_onHistoryRetried);
    on<CallHistoryMoreRequested>(_onMore);
    on<CallHistoryMoreRetried>(_onMoreRetried);
    on<CallHideRequested>(_onHide);
    on<CallHistoryClearRequested>(_onClear);
    on<CallHistoryChanged>(_onHistoryChanged);
  }

  final GetCallConfig _getConfig;
  final GetCallHistory _getHistory;
  final HideCall _hideCall;
  final ClearCallHistory _clearHistory;
  final GetCallMemberRole _getMemberRole;
  final WatchCallChanges _watchChanges;
  final WatchCallActivity _watchActivity;
  final AppLifecycle? _lifecycle;

  /// Whether the hub will announce a reconnect that reloads every watcher
  /// (it closed the socket in the background); null: never.
  final bool Function()? _reopenPending;
  final List<StreamSubscription<Object?>> _subscriptions = [];
  int _hideFailures = 0;
  int _hidden = 0;
  bool _stale = false;
  int _clearFailures = 0;
  int _cleared = 0;
  bool _clearing = false;

  /// The server's page size for `GET /calls` (its default).
  static const _perPage = 20;

  // The page model; every emit builds a new state from it.
  bool _receivesCalls = false;
  CallsAvailability _availability = CallsAvailability.checking;
  CallsSection<List<CallRecord>> _history = const CallsSectionLoading();
  final Paginator<CallRecord, int> _paginator = Paginator(
    keyOf: (call) => call.id,
    perPage: _perPage,
  );
  Set<int> _hiding = const {};
  Map<int, int> _restores = const {};
  CallHideFailure? _hideFailure;
  CallClearFailure? _clearFailure;

  void _emit(Emitter<CallsState> emit) => emit(
    CallsLoaded(
      receivesCalls: _receivesCalls,
      availability: _availability,
      history: _history,
      historyHasMore: _paginator.hasMore,
      historyLoadingMore: _paginator.loadingMore,
      historyMoreFailure: _moreFailure,
      hiding: _hiding,
      restores: _restores,
      hideFailure: _hideFailure,
      hiddenCount: _hidden,
      clearing: _clearing,
      clearedCount: _cleared,
      clearFailure: _clearFailure,
    ),
  );

  Failure? get _moreFailure {
    final failure = _paginator.failure;
    return _paginator.failureKind == PaginationFailureKind.nextPage &&
            failure is Failure
        ? failure
        : null;
  }

  Future<void> _onStarted(CallsStarted event, Emitter<CallsState> emit) async {
    if (_subscriptions.isEmpty) {
      _subscriptions
        ..add(_watchChanges().listen((_) => _onChange()))
        ..add(
          _watchActivity().listen((activity) {
            if (activity is CallFinished) _onChange();
          }),
        );
      // In the background a change only marks the log stale; coming back
      // reloads its head once.
      final lifecycle = _lifecycle;
      if (lifecycle != null) {
        _subscriptions.add(
          lifecycle.changes.listen((foreground) {
            if (foreground &&
                _stale &&
                !isClosed &&
                !(_reopenPending?.call() ?? false)) {
              _stale = false;
              add(const CallHistoryChanged());
            }
          }),
        );
      }
    }
    _receivesCalls = _getMemberRole() == 'girl';
    await _loadAll(emit);
  }

  void _onChange() {
    if (isClosed) return;
    if (_lifecycle?.isForeground ?? true) {
      _stale = false;
      add(const CallHistoryChanged());
    } else {
      _stale = true;
    }
  }

  Future<void> _onRefresh(
    CallsRefreshRequested event,
    Emitter<CallsState> emit,
  ) => _loadAll(emit);

  Future<void> _loadAll(Emitter<CallsState> emit) async {
    _availability = CallsAvailability.checking;
    _history = const CallsSectionLoading();
    final generation = _paginator.reset();
    _emit(emit);
    await Future.wait([_loadConfig(emit), _loadHistory(emit, generation)]);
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

  /// Loads page 1 for the [generation] a reset started; an older answer is
  /// dropped.
  Future<void> _loadHistory(Emitter<CallsState> emit, int generation) async {
    try {
      final page = await _getHistory();
      if (!_paginator.applyFirst(generation, page)) return;
      _history = CallsSectionReady(_paginator.items);
    } on Failure catch (failure) {
      if (generation != _paginator.generation) return;
      _history = CallsSectionFailed(failure);
    }
    if (!isClosed) _emit(emit);
  }

  Future<void> _onHistoryRetried(
    CallHistoryRetried event,
    Emitter<CallsState> emit,
  ) async {
    _history = const CallsSectionLoading();
    final generation = _paginator.reset();
    _emit(emit);
    await _loadHistory(emit, generation);
  }

  Future<void> _onMore(
    CallHistoryMoreRequested event,
    Emitter<CallsState> emit,
  ) => _loadMore(emit, retry: false);

  Future<void> _onMoreRetried(
    CallHistoryMoreRetried event,
    Emitter<CallsState> emit,
  ) => _loadMore(emit, retry: true);

  /// Appends the next page. One request at a time; a failure pauses loading
  /// until the member retries.
  Future<void> _loadMore(
    Emitter<CallsState> emit, {
    required bool retry,
  }) async {
    if (_history is! CallsSectionReady) return;
    final request = _paginator.beginNext(retry: retry);
    if (request == null) return;
    _emit(emit);
    try {
      final page = await _getHistory(page: request.page);
      if (!_paginator.completeNext(request, page)) return;
    } on Failure catch (failure) {
      if (!_paginator.failNext(request, failure)) return;
    }
    _history = CallsSectionReady(_paginator.items);
    if (!isClosed) _emit(emit);
  }

  /// Quietly merges the newest page into the loaded rows, keeping them on
  /// screen meanwhile.
  Future<void> _onHistoryChanged(
    CallHistoryChanged event,
    Emitter<CallsState> emit,
  ) async {
    switch (_history) {
      case CallsSectionLoading():
        return;
      case CallsSectionFailed():
        await _onHistoryRetried(const CallHistoryRetried(), emit);
        return;
      case CallsSectionReady():
        break;
    }
    final request = _paginator.beginHead();
    try {
      final page = await _getHistory();
      if (!_paginator.completeHead(request, page)) return;
    } on Failure {
      _paginator.failHead(request);
      return;
    }
    _history = CallsSectionReady(_paginator.items);
    if (!isClosed) _emit(emit);
  }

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
    // Gone on the server too: later pages shift up, so no reload is needed.
    _paginator.removeWhere((call) => call.id == id);
    if (_history is CallsSectionReady) {
      _history = CallsSectionReady(_paginator.items);
    }
    _hiding = {..._hiding}..remove(id);
    _hidden++;
    _emit(emit);
  }

  /// Asks the server to clear the finished calls up to the newest one
  /// loaded, then shows the log as the server now has it. A refusal or
  /// network failure leaves the list as it was and reports why.
  Future<void> _onClear(
    CallHistoryClearRequested event,
    Emitter<CallsState> emit,
  ) async {
    final history = _history;
    if (_clearing || history is! CallsSectionReady<List<CallRecord>>) return;
    final calls = history.value;
    if (calls.isEmpty) return;
    final upTo = calls.map((call) => call.id).reduce((a, b) => a > b ? a : b);
    _clearing = true;
    _emit(emit);
    final int through;
    try {
      through = await _clearHistory(upTo);
    } on Failure catch (failure) {
      _clearing = false;
      _clearFailure = CallClearFailure(
        failure: failure,
        serial: ++_clearFailures,
      );
      if (!isClosed) _emit(emit);
      return;
    }
    // Finished calls up to the server's mark are gone; calls still in
    // progress stay. Then the first page is read again to settle the rest.
    _clearing = false;
    _cleared++;
    if (isClosed) return;
    _paginator.removeWhere(
      (call) => call.id <= through && call.status.isTerminal,
    );
    _history = CallsSectionReady(_paginator.items);
    final generation = _paginator.reset();
    _emit(emit);
    await _loadHistory(emit, generation);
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
