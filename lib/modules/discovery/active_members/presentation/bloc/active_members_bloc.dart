import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/active_profile.dart';
import '../../../domain/usecases/get_active_profiles.dart';
import '../../../domain/usecases/set_active_profile_interest.dart';
import '../../../domain/usecases/watch_discovery_changes.dart';
import 'active_members_event.dart';
import 'active_members_state.dart';

/// The online-now members with the interest button, shown to girls on the
/// Calls page (members call her; she can show interest in who is online).
class ActiveMembersBloc extends Bloc<ActiveMembersEvent, ActiveMembersState> {
  ActiveMembersBloc({
    required GetActiveProfiles getActiveProfiles,
    required SetActiveProfileInterest setInterest,
    required WatchDiscoveryChanges watchChanges,
  }) : _getActiveProfiles = getActiveProfiles,
       _setInterest = setInterest,
       _watchChanges = watchChanges,
       super(const ActiveMembersInitial()) {
    on<ActiveMembersStarted>(_onStarted);
    on<ActiveMembersRetried>((event, emit) => _load(emit, showLoading: true));
    on<ActiveMembersRefreshRequested>(_onRefresh);
    on<ActiveMembersInterestToggled>(_onInterest);
  }

  final GetActiveProfiles _getActiveProfiles;
  final SetActiveProfileInterest _setInterest;
  final WatchDiscoveryChanges _watchChanges;

  StreamSubscription<void>? _changes;
  bool _started = false;
  int _generation = 0;

  Future<void> _onStarted(
    ActiveMembersStarted event,
    Emitter<ActiveMembersState> emit,
  ) async {
    if (_started) return;
    _started = true;
    _changes = _watchChanges().listen(
      (_) => add(const ActiveMembersRefreshRequested()),
    );
    await _load(emit, showLoading: true);
  }

  Future<void> _onRefresh(
    ActiveMembersRefreshRequested event,
    Emitter<ActiveMembersState> emit,
  ) async {
    try {
      if (_started) {
        await _load(emit, showLoading: state is! ActiveMembersLoaded);
      }
    } finally {
      final done = event.done;
      if (done != null && !done.isCompleted) done.complete();
    }
  }

  Future<void> _load(
    Emitter<ActiveMembersState> emit, {
    required bool showLoading,
  }) async {
    final generation = ++_generation;
    if (showLoading) emit(const ActiveMembersLoading());
    try {
      final result = await _getActiveProfiles();
      if (generation != _generation) return;
      final current = state;
      emit(
        ActiveMembersLoaded(
          profiles: result.profiles,
          online: result.online,
          pending: current is ActiveMembersLoaded ? current.pending : const {},
        ),
      );
    } on Failure catch (failure) {
      if (generation != _generation) return;
      // A failed background refresh keeps the list on screen.
      if (state is! ActiveMembersLoaded) emit(ActiveMembersFailure(failure));
    }
  }

  Future<void> _onInterest(
    ActiveMembersInterestToggled event,
    Emitter<ActiveMembersState> emit,
  ) async {
    final person = event.profile;
    final start = state;
    if (start is! ActiveMembersLoaded ||
        start.pending.contains(person.profileKey)) {
      return;
    }
    final active = !person.interested;
    emit(
      ActiveMembersLoaded(
        profiles: _with(start.profiles, person.profileKey, active),
        online: start.online,
        pending: {...start.pending, person.profileKey},
      ),
    );
    try {
      await _setInterest(person.profileKey, active: active);
    } on Failure catch (failure) {
      final current = state;
      if (current is! ActiveMembersLoaded) return;
      emit(
        ActiveMembersActionFailed(
          failure: failure,
          profiles: _with(current.profiles, person.profileKey, !active),
          online: current.online,
          pending: _without(current.pending, person.profileKey),
        ),
      );
      return;
    }
    final current = state;
    if (current is! ActiveMembersLoaded) return;
    emit(
      ActiveMembersInterestSet(
        name: person.name,
        interested: active,
        profiles: current.profiles,
        online: current.online,
        pending: _without(current.pending, person.profileKey),
      ),
    );
  }

  static List<ActiveProfile> _with(
    List<ActiveProfile> profiles,
    String key,
    bool interested,
  ) => [
    for (final p in profiles)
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
              verified: p.verified,
            )
          : p,
  ];

  static Set<String> _without(Set<String> keys, String key) => {
    for (final item in keys)
      if (item != key) item,
  };

  @override
  Future<void> close() async {
    await _changes?.cancel();
    return super.close();
  }
}
