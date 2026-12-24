import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/lifecycle/app_lifecycle.dart';
import '../../../../auth/domain/usecases/sign_out.dart';
import '../../../domain/app_block_policy.dart';
import '../../../domain/entities/app_block.dart';
import '../../../domain/entities/app_status.dart';
import '../../../domain/usecases/get_app_status.dart';
import '../../../domain/usecases/get_installed_version.dart';
import '../../../domain/usecases/open_store.dart';
import '../../../domain/usecases/watch_app_status.dart';
import 'app_status_event.dart';
import 'app_status_state.dart';

/// The app's version gate, maintenance and migration status. App-scoped (one
/// instance, provided above the router).
///
/// - Fetches on start, on resume (at most every [resumeGap]), on realtime
///   and API hints, and every [pollInterval] while a block screen is shown
///   in the foreground.
/// - A failed fetch keeps the last known status (never blocks on its own).
/// - Never interrupts a call: while [callInProgress] a block is deferred and
///   an optional update is held back; both apply when the call ends.
class AppStatusBloc extends Bloc<AppStatusEvent, AppStatusState> {
  AppStatusBloc({
    required GetAppStatus getAppStatus,
    required GetInstalledVersion getInstalledVersion,
    required OpenStore openStore,
    required SignOut signOut,
    required WatchAppStatusRealtime watchRealtime,
    required WatchAppStatusHints watchHints,
    required AppLifecycle lifecycle,
    required bool Function() callInProgress,
    required Stream<bool> callActivity,
    this.resumeGap = const Duration(seconds: 30),
    this.pollInterval = const Duration(seconds: 60),
    DateTime Function()? now,
  }) : _getAppStatus = getAppStatus,
       _getInstalledVersion = getInstalledVersion,
       _openStore = openStore,
       _signOut = signOut,
       _watchRealtime = watchRealtime,
       _watchHints = watchHints,
       _lifecycle = lifecycle,
       _callInProgress = callInProgress,
       _callActivity = callActivity,
       _now = now ?? DateTime.now,
       super(const AppStatusInitial()) {
    on<AppStatusStarted>(_onStarted);
    on<AppStatusResumed>(_onResumed);
    on<AppStatusBackgrounded>(_onBackgrounded);
    on<AppStatusRealtimeChanged>((event, emit) => _refresh(emit));
    on<AppStatusHintReceived>(_onHint);
    on<AppStatusCallActivityChanged>((event, emit) => _apply(emit));
    on<AppStatusLaterTapped>(_onLater);
    on<AppStatusPollTick>(_onPollTick);
    on<AppStatusStoreOpenRequested>(_onStoreOpen);
    on<AppStatusLogoutRequested>(_onLogout);
  }

  /// Fetches on resume only when the last read is at least this old.
  final Duration resumeGap;

  /// Refetch period while a block screen is shown in the foreground.
  final Duration pollInterval;

  final GetAppStatus _getAppStatus;
  final GetInstalledVersion _getInstalledVersion;
  final OpenStore _openStore;
  final SignOut _signOut;
  final WatchAppStatusRealtime _watchRealtime;
  final WatchAppStatusHints _watchHints;
  final AppLifecycle _lifecycle;
  final bool Function() _callInProgress;
  final Stream<bool> _callActivity;
  final DateTime Function() _now;

  final List<StreamSubscription<Object?>> _subscriptions = [];
  Timer? _poll;
  bool _started = false;
  bool _closing = false;
  String? _installed;
  AppStatus? _status;
  DateTime? _lastFetch;
  bool _fetching = false;
  bool _fetchAgain = false;
  int _storeFailures = 0;

  /// Latest versions whose optional update the member postponed (this
  /// process only).
  final Set<String> _postponed = {};

  Future<void> _onStarted(
    AppStatusStarted event,
    Emitter<AppStatusState> emit,
  ) async {
    if (_started) return;
    _started = true;
    _subscriptions
      ..add(
        _watchRealtime().listen((_) => add(const AppStatusRealtimeChanged())),
      )
      ..add(_watchHints().listen((_) => add(const AppStatusHintReceived())))
      ..add(
        _callActivity.listen((_) => add(const AppStatusCallActivityChanged())),
      )
      ..add(
        _lifecycle.changes.listen(
          (foreground) => add(
            foreground
                ? const AppStatusResumed()
                : const AppStatusBackgrounded(),
          ),
        ),
      );
    _installed = await _getInstalledVersion();
    await _refresh(emit);
  }

  Future<void> _onResumed(
    AppStatusResumed event,
    Emitter<AppStatusState> emit,
  ) async {
    final last = _lastFetch;
    if (last != null && _now().difference(last) < resumeGap) {
      _syncPoll();
      return;
    }
    await _refresh(emit);
  }

  /// While a block screen is shown the poll already re-reads the status, and
  /// background requests keep answering 503/426 (each would hint), so hints
  /// are ignored then. A deferred block (a call is running) still follows
  /// them.
  Future<void> _onHint(
    AppStatusHintReceived event,
    Emitter<AppStatusState> emit,
  ) async {
    final current = state;
    if (current is AppStatusBlocked && !current.deferred) return;
    await _refresh(emit);
  }

  void _onBackgrounded(
    AppStatusBackgrounded event,
    Emitter<AppStatusState> emit,
  ) => _syncPoll();

  void _onLater(AppStatusLaterTapped event, Emitter<AppStatusState> emit) {
    final current = state;
    if (current is! AppStatusOptionalUpdate) return;
    _postponed.add(current.block.latestVersion);
    _apply(emit);
  }

  Future<void> _onPollTick(
    AppStatusPollTick event,
    Emitter<AppStatusState> emit,
  ) async {
    final current = state;
    if (current is AppStatusBlocked &&
        !current.deferred &&
        _lifecycle.isForeground) {
      await _refresh(emit);
    }
  }

  Future<void> _onStoreOpen(
    AppStatusStoreOpenRequested event,
    Emitter<AppStatusState> emit,
  ) async {
    final url = _storeUrl(state);
    if (url == null) return;
    if (await _openStore(url)) return;
    _storeFailures++;
    _apply(emit);
  }

  Future<void> _onLogout(
    AppStatusLogoutRequested event,
    Emitter<AppStatusState> emit,
  ) async {
    try {
      await _signOut();
    } on Object {
      // The token is forgotten even when the server call fails; the auth
      // gate reports the sign-out.
    }
  }

  static String? _storeUrl(AppStatusState state) => switch (state) {
    AppStatusOptionalUpdate(:final block) => block.storeUrl,
    AppStatusBlocked(:final block) => switch (block) {
      AppBlockForcedUpdate(:final storeUrl) => storeUrl,
      AppBlockMigration(:final storeUrl) => storeUrl,
      _ => null,
    },
    _ => null,
  };

  /// Reads the status; calls made while a read runs share it (one more read
  /// follows so a change made meanwhile is not missed).
  Future<void> _refresh(Emitter<AppStatusState> emit) async {
    if (_fetching) {
      _fetchAgain = true;
      return;
    }
    _fetching = true;
    try {
      do {
        _fetchAgain = false;
        try {
          _status = await _getAppStatus();
          _lastFetch = _now();
        } on Object {
          // Keep the last known status.
        }
        if (_closing || isClosed) return;
        _apply(emit);
      } while (_fetchAgain && !_closing && !isClosed);
    } finally {
      _fetching = false;
    }
  }

  void _apply(Emitter<AppStatusState> emit) {
    if (_closing || isClosed) return;
    final status = _status;
    if (status == null) {
      _syncPoll();
      return;
    }
    final inCall = _callInProgress();
    final block = decideAppBlock(status, _installed);
    final AppStatusState next;
    switch (block) {
      case AppBlockNone():
        next = const AppStatusClear();
      case AppBlockOptionalUpdate():
        next = inCall || _postponed.contains(block.latestVersion)
            ? const AppStatusClear()
            : AppStatusOptionalUpdate(
                block: block,
                storeFailures: _storeFailures,
              );
      case AppBlockForcedUpdate() ||
          AppBlockMigration() ||
          AppBlockMaintenance():
        next = AppStatusBlocked(
          block: block,
          deferred: inCall,
          storeFailures: _storeFailures,
        );
    }
    emit(next);
    _syncPoll(next);
  }

  /// The poll runs only while a block screen is shown (not deferred) in the
  /// foreground.
  void _syncPoll([AppStatusState? current]) {
    final target = current ?? state;
    final wanted =
        !_closing &&
        target is AppStatusBlocked &&
        !target.deferred &&
        _lifecycle.isForeground;
    if (!wanted) {
      _poll?.cancel();
      _poll = null;
    } else {
      _poll ??= Timer.periodic(
        pollInterval,
        (_) => add(const AppStatusPollTick()),
      );
    }
  }

  @override
  Future<void> close() async {
    _closing = true;
    _poll?.cancel();
    _poll = null;
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    return super.close();
  }
}
