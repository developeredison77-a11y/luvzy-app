import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../calls/domain/entities/call_activity.dart';
import '../../../../calls/domain/usecases/watch_call_activity.dart';
import '../../../../discovery/domain/entities/active_profile.dart';
import '../../../../discovery/domain/usecases/get_active_profiles.dart';
import '../../../../discovery/domain/usecases/set_active_profile_interest.dart';
import '../../../../discovery/domain/usecases/watch_discovery_changes.dart';
import '../../../../profile/domain/entities/my_profile.dart';
import '../../../../profile/domain/usecases/get_my_profile.dart';
import '../../../../profile/domain/usecases/set_presence.dart';
import '../../../../profile/domain/usecases/watch_presence.dart';
import '../../../../profile/domain/usecases/watch_profile_changes.dart';
import '../../../../wallet/domain/usecases/get_wallet_summary.dart';
import '../../../../wallet/domain/usecases/watch_wallet_changes.dart';
import 'home_event.dart';
import 'home_state.dart';

/// The Home page: the member's profile, the members online now (a boy
/// connects, a girl sends interest), the girl's presence and the boy's coin
/// balance. Follows realtime changes. The members strip fails on its own
/// and keeps its last list when a background reload fails.
class HomeBloc extends Bloc<HomeEvent, HomeState> {
  HomeBloc({
    required GetMyProfile getMyProfile,
    required WatchProfileChanges watchProfileChanges,
    required SetPresence setPresence,
    required WatchPresence watchPresence,
    required GetActiveProfiles getActiveProfiles,
    required SetActiveProfileInterest setInterest,
    required WatchDiscoveryChanges watchDiscoveryChanges,
    required GetWalletSummary getWalletSummary,
    required WatchWalletChanges watchWalletChanges,
    required WatchCallActivity watchCallActivity,
  }) : _getMyProfile = getMyProfile,
       _watchProfileChanges = watchProfileChanges,
       _setPresence = setPresence,
       _watchPresence = watchPresence,
       _getActiveProfiles = getActiveProfiles,
       _setInterest = setInterest,
       _watchDiscoveryChanges = watchDiscoveryChanges,
       _getWalletSummary = getWalletSummary,
       _watchWalletChanges = watchWalletChanges,
       _watchCallActivity = watchCallActivity,
       super(const HomeInitial()) {
    on<HomeStarted>(_onStarted);
    on<HomeRefreshRequested>(_onRefresh);
    on<HomeActiveRetried>(_onActiveRetried);
    on<HomeActiveRefreshRequested>((event, emit) => _loadActive(emit));
    on<HomeProfileRefreshRequested>(_onProfileRefresh);
    on<HomeWalletRefreshRequested>((event, emit) => _loadWallet(emit));
    on<HomeBalanceReported>(_onBalanceReported);
    on<HomePresenceApplied>(_onPresenceApplied);
    on<HomeInterestToggled>(_onInterest);
    on<HomePresenceToggled>(_onPresenceToggled);
  }

  final GetMyProfile _getMyProfile;
  final WatchProfileChanges _watchProfileChanges;
  final SetPresence _setPresence;
  final WatchPresence _watchPresence;
  final GetActiveProfiles _getActiveProfiles;
  final SetActiveProfileInterest _setInterest;
  final WatchDiscoveryChanges _watchDiscoveryChanges;
  final GetWalletSummary _getWalletSummary;
  final WatchWalletChanges _watchWalletChanges;
  final WatchCallActivity _watchCallActivity;

  final List<StreamSubscription<Object?>> _subscriptions = [];
  bool _started = false;

  // The page model; every emit builds a new state from it.
  MyProfile? _profile;
  Failure? _profileFailure;
  bool _online = true;
  bool _presenceBusy = false;
  ActiveProfiles? _active;
  Failure? _activeFailure;
  int? _balance;
  Set<String> _pending = const {};
  int _profileGeneration = 0;
  int _activeGeneration = 0;
  int _walletGeneration = 0;

  bool get _isBoy {
    final profile = _profile;
    return profile != null && !profile.isGirl;
  }

  HomeLoaded _model() => HomeLoaded(
    profile: _profile!,
    online: _online,
    active: _active,
    activeFailure: _activeFailure,
    balance: _isBoy ? _balance : null,
    pendingInterest: _pending,
    presenceBusy: _presenceBusy,
  );

  /// Shows the model: the page once the profile is known, the failure when
  /// it could not be loaded, otherwise nothing changes (still loading).
  void _emitModel(Emitter<HomeState> emit) {
    if (isClosed) return;
    final failure = _profileFailure;
    if (_profile != null) {
      emit(_model());
    } else if (failure != null) {
      emit(HomeFailure(failure));
    }
  }

  Future<void> _onStarted(HomeStarted event, Emitter<HomeState> emit) async {
    if (_started) return;
    _started = true;
    _subscriptions
      ..add(
        _watchProfileChanges().listen(
          (_) => add(const HomeProfileRefreshRequested()),
        ),
      )
      ..add(
        _watchPresence().listen((online) => add(HomePresenceApplied(online))),
      )
      ..add(
        _watchDiscoveryChanges().listen(
          (_) => add(const HomeActiveRefreshRequested()),
        ),
      )
      ..add(
        _watchWalletChanges().listen(
          (_) => add(const HomeWalletRefreshRequested()),
        ),
      )
      ..add(_watchCallActivity().listen(_onCallActivity));
    emit(const HomeLoading());
    await _loadAll(emit);
  }

  void _onCallActivity(CallActivity activity) {
    if (isClosed) return;
    switch (activity) {
      case CallBalanceReported(:final balance):
        add(HomeBalanceReported(balance));
      case CallFinished():
        add(const HomeWalletRefreshRequested());
      case IncomingRingEnded() || IncomingListeningResumed():
        // The server sets a host offline after unanswered calls.
        add(const HomeProfileRefreshRequested());
    }
  }

  Future<void> _loadAll(Emitter<HomeState> emit) =>
      Future.wait([_loadProfileThenWallet(emit), _loadActive(emit)]);

  Future<void> _loadProfileThenWallet(Emitter<HomeState> emit) async {
    await _loadProfile(emit);
    await _loadWallet(emit);
  }

  Future<void> _onRefresh(
    HomeRefreshRequested event,
    Emitter<HomeState> emit,
  ) async {
    try {
      if (_profile == null) {
        _profileFailure = null;
        emit(const HomeLoading());
      }
      await _loadAll(emit);
    } finally {
      final done = event.done;
      if (done != null && !done.isCompleted) done.complete();
    }
  }

  Future<void> _onProfileRefresh(
    HomeProfileRefreshRequested event,
    Emitter<HomeState> emit,
  ) async {
    final hadProfile = _profile != null;
    await _loadProfile(emit);
    // A late first profile makes the role known: the balance can load now.
    if (!hadProfile) await _loadWallet(emit);
  }

  Future<void> _loadProfile(Emitter<HomeState> emit) async {
    final generation = ++_profileGeneration;
    try {
      final profile = await _getMyProfile();
      if (generation != _profileGeneration || isClosed) return;
      _profile = profile;
      _profileFailure = null;
      if (!_presenceBusy) _online = profile.online;
      _emitModel(emit);
    } on Failure catch (failure) {
      if (generation != _profileGeneration || isClosed) return;
      // A failed background reload keeps the page on screen.
      if (_profile == null) {
        _profileFailure = failure;
        _emitModel(emit);
      }
    }
  }

  Future<void> _onActiveRetried(
    HomeActiveRetried event,
    Emitter<HomeState> emit,
  ) async {
    _active = null;
    _activeFailure = null;
    _emitModel(emit);
    await _loadActive(emit);
  }

  Future<void> _loadActive(Emitter<HomeState> emit) async {
    final generation = ++_activeGeneration;
    try {
      final result = await _getActiveProfiles();
      if (generation != _activeGeneration || isClosed) return;
      _active = result;
      _activeFailure = null;
      _emitModel(emit);
    } on Failure catch (failure) {
      if (generation != _activeGeneration || isClosed) return;
      if (_active == null) {
        _activeFailure = failure;
        _emitModel(emit);
      }
    }
  }

  /// Only members who buy coins (boys) show, and so load, a balance.
  Future<void> _loadWallet(Emitter<HomeState> emit) async {
    if (!_isBoy) return;
    final generation = ++_walletGeneration;
    try {
      final summary = await _getWalletSummary();
      if (generation != _walletGeneration || isClosed) return;
      _balance = summary.balance;
      _emitModel(emit);
    } on Failure {
      // Keeps the last balance; an unknown one stays unknown.
    }
  }

  void _onBalanceReported(HomeBalanceReported event, Emitter<HomeState> emit) {
    if (!_isBoy) return;
    // The call's report is newer than any read still on its way.
    _walletGeneration++;
    _balance = event.balance;
    _emitModel(emit);
  }

  void _onPresenceApplied(HomePresenceApplied event, Emitter<HomeState> emit) {
    if (_profile == null || _presenceBusy) return;
    _online = event.online;
    _emitModel(emit);
  }

  Future<void> _onPresenceToggled(
    HomePresenceToggled event,
    Emitter<HomeState> emit,
  ) async {
    final profile = _profile;
    if (profile == null || !profile.isGirl || _presenceBusy) return;
    final before = _online;
    _online = event.online;
    _presenceBusy = true;
    _emitModel(emit);
    try {
      _online = await _setPresence(event.online);
      _presenceBusy = false;
      if (!isClosed) emit(HomePresenceSet(from: _model()));
    } on Failure catch (failure) {
      _online = before;
      _presenceBusy = false;
      if (!isClosed) {
        emit(
          HomeActionFailed(
            from: _model(),
            action: HomeAction.presence,
            failure: failure,
          ),
        );
      }
    }
  }

  Future<void> _onInterest(
    HomeInterestToggled event,
    Emitter<HomeState> emit,
  ) async {
    final person = event.profile;
    final key = person.profileKey;
    final list = _active;
    if (_profile == null || list == null || _pending.contains(key)) return;
    final interested = !person.interested;
    _pending = {..._pending, key};
    _active = _withInterest(list, key, interested);
    _emitModel(emit);
    try {
      await _setInterest(key, active: interested);
    } on Failure catch (failure) {
      _pending = _without(_pending, key);
      final current = _active;
      if (current != null) _active = _withInterest(current, key, !interested);
      if (!isClosed) {
        emit(
          HomeActionFailed(
            from: _model(),
            action: HomeAction.interest,
            failure: failure,
          ),
        );
      }
      return;
    }
    _pending = _without(_pending, key);
    if (!isClosed) {
      emit(
        HomeInterestSet(
          from: _model(),
          name: person.name,
          interested: interested,
        ),
      );
    }
  }

  static ActiveProfiles _withInterest(
    ActiveProfiles list,
    String key,
    bool interested,
  ) => ActiveProfiles(
    online: list.online,
    profiles: [
      for (final p in list.profiles)
        p.profileKey == key
            ? ActiveProfile(
                profileKey: p.profileKey,
                id: p.id,
                name: p.name,
                age: p.age,
                photoUrl: p.photoUrl,
                liked: p.liked,
                interested: interested,
                videoEnabled: p.videoEnabled,
                audioEnabled: p.audioEnabled,
                chatEnabled: p.chatEnabled,
                videoRate: p.videoRate,
                audioRate: p.audioRate,
                isPaidHost: p.isPaidHost,
              )
            : p,
    ],
  );

  static Set<String> _without(Set<String> keys, String key) => {
    for (final item in keys)
      if (item != key) item,
  };

  @override
  Future<void> close() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    return super.close();
  }
}
