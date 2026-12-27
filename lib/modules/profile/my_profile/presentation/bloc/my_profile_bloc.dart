import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../../core/errors/call_lock_codes.dart';
import '../../../../auth/domain/usecases/sign_out.dart';
import '../../../../ratings/domain/entities/host_rating.dart';
import '../../../../ratings/domain/usecases/get_host_ratings.dart';
import '../../../../calls/domain/entities/call_activity.dart';
import '../../../../calls/domain/usecases/watch_call_activity.dart';
import '../../../domain/entities/profile_photo.dart';
import '../../../domain/usecases/get_my_profile.dart';
import '../../../domain/usecases/get_profile_photo_status.dart';
import '../../../domain/usecases/set_presence.dart';
import '../../../domain/usecases/watch_presence.dart';
import '../../../domain/usecases/watch_profile_changes.dart';
import 'my_profile_event.dart';
import 'my_profile_state.dart';

/// The member's own profile page: profile, photo review state, presence and
/// sign out. Reloads on realtime `profile`/`presence` changes and when a
/// host's incoming ring ended or listening resumed (the server may have set
/// her offline).
class MyProfileBloc extends Bloc<MyProfileEvent, MyProfileState> {
  MyProfileBloc({
    required GetMyProfile getMyProfile,
    required GetProfilePhotoStatus getPhotoStatus,
    required GetHostRatings getRatings,
    required SetPresence setPresence,
    required SignOut signOut,
    required WatchProfileChanges watchChanges,
    required WatchPresence watchPresence,
    required WatchCallActivity watchCallActivity,
    bool Function()? callInProgress,
    Stream<bool>? callInProgressChanges,
  }) : _getMyProfile = getMyProfile,
       _getPhotoStatus = getPhotoStatus,
       _getRatings = getRatings,
       _setPresence = setPresence,
       _signOut = signOut,
       _watchChanges = watchChanges,
       _watchPresence = watchPresence,
       _watchCallActivity = watchCallActivity,
       _callInProgress = callInProgress ?? _never,
       _callInProgressChanges = callInProgressChanges,
       super(const MyProfileInitial()) {
    on<MyProfileStarted>(_onStarted);
    on<MyProfileRetried>((event, emit) => _load(emit, showLoading: true));
    on<MyProfileRefreshRequested>(_onRefresh);
    on<MyProfilePresenceChanged>(_onPresence);
    on<MyProfilePresenceApplied>(_onPresenceApplied);
    on<MyProfileCallInProgressChanged>(_onCallInProgress);
    on<MyProfileSignOutRequested>(_onSignOut);
  }

  final GetMyProfile _getMyProfile;
  final GetProfilePhotoStatus _getPhotoStatus;
  final GetHostRatings _getRatings;
  final SetPresence _setPresence;
  final SignOut _signOut;
  final WatchProfileChanges _watchChanges;
  final WatchPresence _watchPresence;
  final WatchCallActivity _watchCallActivity;
  final bool Function() _callInProgress;
  final Stream<bool>? _callInProgressChanges;

  StreamSubscription<void>? _changes;
  StreamSubscription<bool>? _presence;
  StreamSubscription<CallActivity>? _callActivity;
  StreamSubscription<bool>? _callLock;
  bool _locked = false;

  static bool _never() => false;
  int _generation = 0;

  Future<void> _onStarted(
    MyProfileStarted event,
    Emitter<MyProfileState> emit,
  ) async {
    await _changes?.cancel();
    await _presence?.cancel();
    await _callActivity?.cancel();
    _changes = _watchChanges().listen(
      (_) => add(const MyProfileRefreshRequested()),
    );
    _presence = _watchPresence().listen(
      (online) => add(MyProfilePresenceApplied(online)),
    );
    _callActivity = _watchCallActivity().listen((activity) {
      if (activity is IncomingRingEnded ||
          activity is IncomingListeningResumed) {
        add(const MyProfileRefreshRequested());
      }
    });
    await _callLock?.cancel();
    _locked = _callInProgress();
    _callLock = _callInProgressChanges?.listen(
      (inProgress) => add(MyProfileCallInProgressChanged(inProgress)),
    );
    await _load(emit, showLoading: true);
  }

  Future<void> _onRefresh(
    MyProfileRefreshRequested event,
    Emitter<MyProfileState> emit,
  ) async {
    try {
      await _load(emit, showLoading: state is! MyProfileLoaded);
    } finally {
      final done = event.done;
      if (done != null && !done.isCompleted) done.complete();
    }
  }

  Future<void> _load(
    Emitter<MyProfileState> emit, {
    required bool showLoading,
  }) async {
    final generation = ++_generation;
    if (showLoading) emit(const MyProfileLoading());
    try {
      final profile = await _getMyProfile();
      var review = PhotoReview.none;
      try {
        review = (await _getPhotoStatus()).review;
      } on Failure {
        // The review state is a detail; the profile still shows.
        final current = state;
        if (current is MyProfileLoaded) review = current.photoReview;
      }
      // Hosts only: the totals the server counts for the ratings page.
      RatingsSummary? ratings;
      if (profile.isGirl) {
        try {
          ratings = (await _getRatings()).summary;
        } on Failure {
          // A detail like the review state; keep what is on screen.
          final current = state;
          if (current is MyProfileLoaded) ratings = current.ratings;
        }
      }
      if (generation != _generation) return;
      emit(
        MyProfileLoaded(
          profile: profile,
          photoReview: review,
          online: profile.online,
          ratings: ratings,
          presenceLocked: _locked,
        ),
      );
    } on Failure catch (failure) {
      if (generation != _generation) return;
      // A failed background refresh keeps the profile on screen.
      if (state is! MyProfileLoaded) emit(MyProfileFailure(failure));
    }
  }

  Future<void> _onPresence(
    MyProfilePresenceChanged event,
    Emitter<MyProfileState> emit,
  ) async {
    final start = state;
    if (start is! MyProfileLoaded || start.presenceBusy) return;
    if (_locked) {
      emit(
        MyProfilePresenceFailed(
          failure: const Failure(
            FailureKind.conflict,
            code: CallLockCodes.presenceLockedInCall,
          ),
          profile: start.profile,
          photoReview: start.photoReview,
          online: start.online,
          ratings: start.ratings,
          presenceLocked: true,
        ),
      );
      return;
    }
    emit(
      MyProfileLoaded(
        profile: start.profile,
        photoReview: start.photoReview,
        online: event.online,
        ratings: start.ratings,
        presenceLocked: _locked,
        presenceBusy: true,
      ),
    );
    try {
      final applied = await _setPresence(event.online);
      final current = state;
      if (current is! MyProfileLoaded) return;
      emit(
        MyProfilePresenceSaved(
          profile: current.profile,
          photoReview: current.photoReview,
          online: applied,
          ratings: current.ratings,
          presenceLocked: _locked,
        ),
      );
    } on Failure catch (failure) {
      final current = state;
      if (current is! MyProfileLoaded) return;
      emit(
        MyProfilePresenceFailed(
          failure: failure,
          profile: current.profile,
          photoReview: current.photoReview,
          online: start.online,
          ratings: current.ratings,
          presenceLocked: _locked,
        ),
      );
    }
  }

  void _onPresenceApplied(
    MyProfilePresenceApplied event,
    Emitter<MyProfileState> emit,
  ) {
    final current = state;
    // An in-flight toggle of this page applies its own server answer.
    if (current is! MyProfileLoaded || current.presenceBusy) return;
    if (current.online == event.online) return;
    emit(
      MyProfileLoaded(
        profile: current.profile,
        photoReview: current.photoReview,
        online: event.online,
        ratings: current.ratings,
        presenceLocked: _locked,
        signingOut: current.signingOut,
      ),
    );
  }

  void _onCallInProgress(
    MyProfileCallInProgressChanged event,
    Emitter<MyProfileState> emit,
  ) {
    _locked = event.inProgress;
    final current = state;
    if (current is! MyProfileLoaded) return;
    emit(
      MyProfileLoaded(
        profile: current.profile,
        photoReview: current.photoReview,
        online: current.online,
        ratings: current.ratings,
        presenceBusy: current.presenceBusy,
        signingOut: current.signingOut,
        presenceLocked: _locked,
      ),
    );
  }

  Future<void> _onSignOut(
    MyProfileSignOutRequested event,
    Emitter<MyProfileState> emit,
  ) async {
    final start = state;
    if (start is! MyProfileLoaded || start.signingOut) return;
    if (_callInProgress()) {
      // A repeated refusal must be a new state or the page shows no second
      // toast: the plain screen is emitted first.
      emit(
        MyProfileLoaded(
          profile: start.profile,
          photoReview: start.photoReview,
          online: start.online,
          ratings: start.ratings,
          presenceLocked: _locked,
        ),
      );
      emit(
        MyProfileSignOutRefused(
          profile: start.profile,
          photoReview: start.photoReview,
          online: start.online,
          ratings: start.ratings,
          presenceLocked: _locked,
        ),
      );
      return;
    }
    emit(
      MyProfileLoaded(
        profile: start.profile,
        photoReview: start.photoReview,
        online: start.online,
        ratings: start.ratings,
        presenceLocked: _locked,
        signingOut: true,
      ),
    );
    try {
      await _signOut();
    } on Failure {
      // The token is forgotten either way; the auth gate leaves the page.
    }
  }

  @override
  Future<void> close() async {
    await _changes?.cancel();
    await _presence?.cancel();
    await _callActivity?.cancel();
    await _callLock?.cancel();
    return super.close();
  }
}
