import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../auth/domain/usecases/get_current_account.dart';
import '../../../domain/entities/interaction.dart';
import '../../../domain/entities/member_profile.dart';
import '../../../domain/usecases/get_member_detail.dart';
import '../../../domain/usecases/set_interaction.dart';
import '../../../domain/usecases/watch_discovery_changes.dart';
import 'member_profile_event.dart';
import 'member_profile_state.dart';

/// One member's profile: like / interest / follow, and the facts the page
/// needs for messaging and calling. Blocking and reporting go through the
/// safety sheets on the page.
class MemberProfileBloc extends Bloc<MemberProfileEvent, MemberProfileState> {
  MemberProfileBloc({
    required this.memberId,
    required GetMemberDetail getMemberDetail,
    required SetInteraction setInteraction,
    required GetCurrentAccount getCurrentAccount,
    required WatchDiscoveryChanges watchChanges,
    MemberProfile? seed,
  }) : _seed = seed,
       _getMemberDetail = getMemberDetail,
       _setInteraction = setInteraction,
       _getCurrentAccount = getCurrentAccount,
       _watchChanges = watchChanges,
       super(const MemberProfileInitial()) {
    on<MemberProfileStarted>(_onStarted);
    on<MemberProfileRetried>((event, emit) => _load(emit, showLoading: true));
    on<MemberProfileRefreshRequested>(_onRefresh);
    on<MemberProfileLikeToggled>(
      (event, emit) => _toggle(emit, InteractionType.like),
    );
    on<MemberProfileInterestToggled>(
      (event, emit) => _toggle(emit, InteractionType.interest),
    );
    on<MemberProfileFollowToggled>(
      (event, emit) => _toggle(emit, InteractionType.follow),
    );
  }

  final int memberId;
  final MemberProfile? _seed;
  final GetMemberDetail _getMemberDetail;
  final SetInteraction _setInteraction;
  final GetCurrentAccount _getCurrentAccount;
  final WatchDiscoveryChanges _watchChanges;

  StreamSubscription<void>? _changes;
  bool _started = false;
  bool _viewerIsGirl = false;
  bool _following = false;
  int _followRevision = 0;
  int _generation = 0;

  MemberProfileLoaded _loaded(
    MemberProfile member, {
    required bool liked,
    required bool interested,
    Set<InteractionType> pending = const {},
  }) => MemberProfileLoaded(
    member: member,
    liked: liked,
    interested: interested,
    following: _following,
    viewerIsGirl: _viewerIsGirl,
    pending: pending,
  );

  Future<void> _onStarted(
    MemberProfileStarted event,
    Emitter<MemberProfileState> emit,
  ) async {
    if (_started) return;
    _started = true;
    _changes = _watchChanges().listen(
      (_) => add(const MemberProfileRefreshRequested()),
    );
    try {
      _viewerIsGirl = (await _getCurrentAccount()).isGirl;
    } on Failure {
      // Boys' actions are the default.
    }
    final seed = _seed;
    if (seed != null) {
      // Show what the list knew while the detail loads.
      emit(
        _loaded(
          seed,
          liked: seed.liked ?? false,
          interested: seed.interestSent ?? false,
        ),
      );
    }
    await _load(emit, showLoading: seed == null);
  }

  Future<void> _onRefresh(
    MemberProfileRefreshRequested event,
    Emitter<MemberProfileState> emit,
  ) async {
    try {
      if (_started) {
        await _load(emit, showLoading: state is! MemberProfileLoaded);
      }
    } finally {
      final done = event.done;
      if (done != null && !done.isCompleted) done.complete();
    }
  }

  Future<void> _load(
    Emitter<MemberProfileState> emit, {
    required bool showLoading,
  }) async {
    final generation = ++_generation;
    final followRevision = _followRevision;
    if (showLoading) emit(const MemberProfileLoading());
    try {
      final detail = await _getMemberDetail(memberId);
      if (generation != _generation) return;
      final current = state;
      if (followRevision == _followRevision &&
          !(current is MemberProfileLoaded &&
              current.pending.contains(InteractionType.follow))) {
        _following = detail.following ?? _following;
      }
      emit(
        _loaded(
          detail.profile.withCallInfoFrom(
            current is MemberProfileLoaded ? current.member : _seed,
          ),
          liked: detail.liked,
          interested: detail.interestSent,
          pending: current is MemberProfileLoaded ? current.pending : const {},
        ),
      );
    } on Failure catch (failure) {
      if (generation != _generation) return;
      // A gone or blocked member has no page; other failures keep what is
      // on screen.
      if (state is! MemberProfileLoaded ||
          failure.kind == FailureKind.notFound) {
        emit(MemberProfileFailure(failure));
      }
    }
  }

  Future<void> _toggle(
    Emitter<MemberProfileState> emit,
    InteractionType type,
  ) async {
    final start = state;
    if (start is! MemberProfileLoaded || start.pending.contains(type)) return;
    final before = switch (type) {
      InteractionType.like => start.liked,
      InteractionType.interest => start.interested,
      _ => start.following,
    };
    final active = !before;
    if (type == InteractionType.follow) {
      _followRevision++;
      _following = active;
    }
    emit(
      _loaded(
        start.member,
        liked: type == InteractionType.like ? active : start.liked,
        interested: type == InteractionType.interest
            ? active
            : start.interested,
        pending: {...start.pending, type},
      ),
    );
    try {
      await _setInteraction(start.member.id, type, active: active);
    } on Failure catch (failure) {
      if (type == InteractionType.follow) _following = before;
      final current = state;
      if (current is! MemberProfileLoaded) return;
      emit(
        MemberProfileActionFailed.of(
          _loaded(
            current.member,
            liked: type == InteractionType.like ? before : current.liked,
            interested: type == InteractionType.interest
                ? before
                : current.interested,
            pending: {
              for (final item in current.pending)
                if (item != type) item,
            },
          ),
          failure,
        ),
      );
      return;
    }
    final current = state;
    if (current is! MemberProfileLoaded) return;
    emit(
      MemberProfileNotice.of(
        _loaded(
          current.member,
          liked: current.liked,
          interested: current.interested,
          pending: {
            for (final item in current.pending)
              if (item != type) item,
          },
        ),
        switch (type) {
          InteractionType.like =>
            active
                ? MemberProfileNoticeKind.liked
                : MemberProfileNoticeKind.unliked,
          InteractionType.interest =>
            active
                ? MemberProfileNoticeKind.interestSent
                : MemberProfileNoticeKind.interestWithdrawn,
          _ =>
            active
                ? MemberProfileNoticeKind.followed
                : MemberProfileNoticeKind.unfollowed,
        },
      ),
    );
  }

  @override
  Future<void> close() async {
    await _changes?.cancel();
    return super.close();
  }
}
