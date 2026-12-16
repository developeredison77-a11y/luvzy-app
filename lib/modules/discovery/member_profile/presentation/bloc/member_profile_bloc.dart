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

/// One member's profile: like / interest, and the facts the page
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
  int _generation = 0;

  /// The actions whose state the seed did not know (a list that does not
  /// say whether the viewer liked the member). Their button shows busy until
  /// the detail answers, instead of showing "Like" and flipping to "Liked".
  Set<InteractionType> _unknown = const {};

  /// [pending] without the actions that were only waiting for the detail.
  Set<InteractionType> _settled(Set<InteractionType> pending) {
    final unknown = _unknown;
    _unknown = const {};
    return {
      for (final item in pending)
        if (!unknown.contains(item)) item,
    };
  }

  MemberProfileLoaded _loaded(
    MemberProfile member, {
    required bool liked,
    required bool interested,
    Set<InteractionType> pending = const {},
  }) => MemberProfileLoaded(
    member: member,
    liked: liked,
    interested: interested,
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
      // Show what the list knew while the detail loads. The one button is
      // active when a like or an interest exists: when neither is known to
      // exist and one is unknown, it stays busy until the detail says.
      final known = seed.liked == true || seed.interestSent == true;
      if (!known && (seed.liked == null || seed.interestSent == null)) {
        _unknown = const {InteractionType.like, InteractionType.interest};
      }
      emit(
        _loaded(
          seed,
          liked: seed.liked ?? false,
          interested: seed.interestSent ?? false,
          pending: _unknown,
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
    if (showLoading) emit(const MemberProfileLoading());
    try {
      final detail = await _getMemberDetail(memberId);
      if (generation != _generation) return;
      final current = state;
      emit(
        _loaded(
          detail.profile.withCallInfoFrom(
            current is MemberProfileLoaded ? current.member : _seed,
          ),
          liked: detail.liked,
          interested: detail.interestSent,
          pending: current is MemberProfileLoaded
              ? _settled(current.pending)
              : const {},
        ),
      );
    } on Failure catch (failure) {
      if (generation != _generation) return;
      final current = state;
      if (current is MemberProfileLoaded &&
          _unknown.isNotEmpty &&
          failure.kind != FailureKind.notFound) {
        // The seed's state stays; its buttons work again.
        emit(
          _loaded(
            current.member,
            liked: current.liked,
            interested: current.interested,
            pending: _settled(current.pending),
          ),
        );
      }
      // A gone or blocked member has no page; other failures keep what is
      // on screen.
      if (state is! MemberProfileLoaded ||
          failure.kind == FailureKind.notFound) {
        emit(MemberProfileFailure(failure));
      }
    }
  }

  /// One button per viewer (a girl's Send interest, a boy's Like), as on
  /// the website: it shows active when either a like or an interest exists
  /// (a girl's Home heart saves a like). Sending saves [type]; undoing
  /// withdraws whichever of the two exist.
  Future<void> _toggle(
    Emitter<MemberProfileState> emit,
    InteractionType type,
  ) async {
    final start = state;
    if (start is! MemberProfileLoaded || start.pending.contains(type)) return;
    final active = !(start.liked || start.interested);
    emit(
      _loaded(
        start.member,
        liked: active ? (type == InteractionType.like || start.liked) : false,
        interested: active
            ? (type == InteractionType.interest || start.interested)
            : false,
        pending: {...start.pending, type},
      ),
    );
    try {
      if (active) {
        await _setInteraction(start.member.id, type, active: true);
      } else {
        if (start.interested) {
          await _setInteraction(
            start.member.id,
            InteractionType.interest,
            active: false,
          );
        }
        if (start.liked) {
          await _setInteraction(
            start.member.id,
            InteractionType.like,
            active: false,
          );
        }
      }
    } on Failure catch (failure) {
      final current = state;
      if (current is! MemberProfileLoaded) return;
      emit(
        MemberProfileActionFailed.of(
          _loaded(
            current.member,
            liked: start.liked,
            interested: start.interested,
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
        type == InteractionType.like
            ? (active
                  ? MemberProfileNoticeKind.liked
                  : MemberProfileNoticeKind.unliked)
            : (active
                  ? MemberProfileNoticeKind.interestSent
                  : MemberProfileNoticeKind.interestWithdrawn),
      ),
    );
  }

  @override
  Future<void> close() async {
    await _changes?.cancel();
    return super.close();
  }
}
